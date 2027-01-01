// SPDX-License-Identifier: MIT
// Linux ABI for trace-sdk. Lengths are byte counts, paths are blank padded.
#define _GNU_SOURCE
#include <curl/curl.h>
#include <errno.h>
#include <fcntl.h>
#include <limits.h>
#include <signal.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/random.h>
#include <sys/stat.h>
#include <time.h>
#include <unistd.h>

static void from_field(char *out, const char *field, size_t length) {
    while (length && field[length-1]==' ') --length;
    memcpy(out, field, length);
    out[length]=0;
}
int OCENV(const char *field, char *out) {
    char key[65];
    from_field(key, field, 64);
    const char *v=getenv(key);
    size_t n=v ? strnlen(v,2049) : 0;
    memset(out,' ',2048);
    if (n>2048 || (n && v[n-1]==' ')) return -1;
    if (n) memcpy(out,v,n);
    return 0;
}
static int random_bytes(void *data, size_t n) {
    ssize_t rc;
    do { rc=getrandom(data,n,GRND_NONBLOCK); } while(rc<0 && errno==EINTR);
    return rc==(ssize_t)n ? 0 : -1;
}
int OCRANDOM(char *out) {
    unsigned char bytes[16];
    const char digits[]="0123456789abcdef";
    if (random_bytes(bytes,sizeof bytes)) return -1;
    for (unsigned i=0; i<16; i++) {
        out[i*2]=digits[bytes[i]>>4];
        out[i*2+1]=digits[bytes[i]&15];
    }
    return 0;
}
int OCTIME(const char *mode, char *out) {
    struct timespec ts;
    char buf[22];
    if (clock_gettime(*mode=='R'?CLOCK_REALTIME:CLOCK_MONOTONIC,&ts)
        || ts.tv_sec<0 || ts.tv_sec>9223372036LL) return -1;
    int n=snprintf(buf,sizeof buf,"%010lld%09ld",(long long)ts.tv_sec,ts.tv_nsec);
    if (n!=19 || strcmp(buf,"9223372036854775807")>0) return -1;
    memcpy(out,buf,19);
    return 0;
}
static int private_fd(const char *path,int mode) {
    struct stat st;
    if (*path!='/') return -1;
    int fd=open(path,mode|O_CLOEXEC|O_NOFOLLOW|O_NONBLOCK|O_NOCTTY);
    if (fd<0) return -1;
    if (fstat(fd,&st) || !S_ISREG(st.st_mode) ||
        st.st_uid!=geteuid() || (st.st_mode&07777)!=0600) {
        close(fd);
        return -1;
    }
    return fd;
}
int OCWRITE(const char *field, const char *data, const int *length) {
    char path[1025];
    from_field(path,field,1024);
    int fd=*path ? private_fd(path,O_WRONLY|O_APPEND) : STDERR_FILENO;
    if (fd<0) return -1;
    sigset_t mask, old, pending;
    sigemptyset(&mask);
    sigaddset(&mask,SIGPIPE);
    int failed=1;
    if (pthread_sigmask(SIG_BLOCK,&mask,&old)==0) {
        sigpending(&pending);
        ssize_t n;
        do { n=write(fd,data,*length); } while(n<0 && errno==EINTR);
        if (n<0 && errno==EPIPE && !sigismember(&pending,SIGPIPE)) {
            struct timespec zero={0};
            sigtimedwait(&mask,NULL,&zero);
        }
        pthread_sigmask(SIG_SETMASK,&old,NULL);
        failed=(n!=*length);
    }
    if (*path && close(fd)) failed=1;
    return failed;
}
int OCURL(const char *field) {
    char url[2049];
    from_field(url,field,2048);
    if (strpbrk(url,"@?#\\ \r\n\t")) return -1;
    if (strncmp(url,"https://",8) &&
       (strncmp(url,"http://127.0.0.1",16) || !strchr(":/",url[16]))) return -1;
    if (!(curl_version_info(CURLVERSION_NOW)->features & CURL_VERSION_ASYNCHDNS))
        return -1;
    CURLU *u=curl_url();
    if (!u) return -1;
    CURLUcode rc=curl_url_set(u,CURLUPART_URL,url,CURLU_DISALLOW_USER);
    curl_url_cleanup(u);
    return rc? -1:0;
}
struct sink {char *data; int used; CURL *handle;};
static size_t receive(char *ptr,size_t size,size_t count,void *opaque) {
    struct sink *s=opaque;
    long status=0;
    curl_easy_getinfo(s->handle,CURLINFO_RESPONSE_CODE,&status);
    if (status!=200) return 0;
    if (count && size>(16384u-s->used)/count) return 0;
    memcpy(s->data+s->used,ptr,size*count);
    s->used+=(int)(size*count);
    return size*count;
}
int OCPOST(const char *address,const char *secret,const char *data,
           const int *length,const int *timeout,char *response,int *used,int *delay) {
    char url[2049],path[1025],auth[100]="Authorization: Bearer ";
    char *token=auth+strlen(auth);
    from_field(url,address,2048);
    from_field(path,secret,1024);
    int result=-1;
    *delay=*used=0;
    CURL *c=curl_easy_init();
    struct sink sink={response,0,c};
    struct curl_slist *headers=curl_slist_append(NULL,"Content-Type: application/json");
    if (!c || !headers || *timeout<1) goto done;
    if (*path) {
        int fd=private_fd(path,O_RDONLY);
        if (fd<0) goto done;
        ssize_t n=read(fd,token,66);
        close(fd);
        if (n!=64 && !(n==65 && token[64]=='\n')) goto done;
        token[64]=0;
        if (strspn(token,"0123456789abcdef")!=64) goto done;
        struct curl_slist *list=curl_slist_append(headers,auth);
        if (!list) goto done;
        headers=list;
    }
#define OPT(k,v) if (curl_easy_setopt(c,CURLOPT_##k,v)!=CURLE_OK) goto done
    // Preserve the configured request target, including dot segments.
    OPT(PATH_AS_IS,1L);
    OPT(URL,url);
    OPT(PROXY,"");
    OPT(NOSIGNAL,1L);
    OPT(PROTOCOLS_STR,"https,http");
    OPT(FOLLOWLOCATION,0L);
    OPT(TIMEOUT_MS,(long)*timeout);
    OPT(HTTPHEADER,headers);
    OPT(POSTFIELDS,data);
    OPT(POSTFIELDSIZE,(long)*length);
    OPT(WRITEFUNCTION,receive);
    OPT(WRITEDATA,&sink);
    CURLcode rc=curl_easy_perform(c);
    long status=0;
    char *type=NULL;
    curl_off_t retry=0;
    curl_easy_getinfo(c,CURLINFO_RESPONSE_CODE,&status);
    curl_easy_getinfo(c,CURLINFO_CONTENT_TYPE,&type);
    curl_easy_getinfo(c,CURLINFO_RETRY_AFTER,&retry);
    if (retry>0) *delay=(int)(retry>10?11000:retry*1000);
    if (status && status!=200) result=(int)status;
    else if (rc==CURLE_OK && status==200 && type &&
             !strncasecmp(type,"application/json",16) &&
             (!type[16] || type[16]==';')) {
        result=200;
        *used=sink.used;
    } else if (rc==CURLE_COULDNT_CONNECT || rc==CURLE_GOT_NOTHING ||
               rc==CURLE_OPERATION_TIMEDOUT || rc==CURLE_RECV_ERROR ||
               rc==CURLE_SEND_ERROR || rc==CURLE_COULDNT_RESOLVE_HOST)
        result=0;
done:
    curl_easy_cleanup(c);
    if (headers && headers->next)
        explicit_bzero(headers->next->data,strlen(headers->next->data));
    curl_slist_free_all(headers);
    explicit_bzero(auth,sizeof auth);
    return result;
}
int OCSLEEP(const int *window,const int *minimum) {
    unsigned draw, range=(unsigned)*window+1;
    do {
        if (random_bytes(&draw,sizeof draw)) return -1;
    } while (draw<(0u-range)%range);
    int ms=(int)(draw%range);
    if (ms<*minimum) ms=*minimum;
    struct timespec t={ms/1000,(ms%1000)*1000000L};
    return nanosleep(&t,NULL);
}
