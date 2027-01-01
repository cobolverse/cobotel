// SPDX-License-Identifier: MIT
// Test-only link wrapping. Never link this file in the distributed archive.
#include <stdlib.h>
#include <string.h>
#include <stdio.h>
extern int __real_OCTIME(char *,char *);
extern int __real_OCRANDOM(char *);
extern int __real_OCWRITE(char *,char *,int *);
static int is(const char *s) {
    const char *mode = getenv("SDK_FAULT");
    return mode && !strcmp(mode,s);
}
int __wrap_OCRANDOM(char *out) {
    static unsigned draws;
    if (is("fail")) return -1;
    if (is("zero") || (is("first") && !draws++)) {
        memset(out,'0',32);
        return 0;
    }
    if (is("collision") || (is("recover") && !draws++)) {
        memcpy(out,"00000000000000010000000000000001",32);
        return 0;
    }
    return __real_OCRANDOM(out);
}
int __wrap_OCTIME(char *mode, char *out) {
    static unsigned reads;
    if (is("clock")) return -1;
    if (is("rollback")) {
        static unsigned wall_reads;
        if (*mode=='R') {
            memcpy(out,wall_reads++?"1700000000000000011":"1700000001000000011",19);
        } else {
            char buf[20];
            snprintf(buf,sizeof buf,"%019u",1000 + 17*reads++);
            memcpy(out,buf,19);
        }
        return 0;
    }
    if (*mode=='M' && is("end-clock") && reads++) {
        memset(out,'?',19);
        return -1;
    }
    if (*mode=='R' && is("max")) {
        memcpy(out,"9223372036854775807",19);
        return 0;
    }
    if (*mode=='M' && is("reverse")) {
        memcpy(out,reads++?"0000000000000000001":"0000000000000000002",19);
        return 0;
    }
    return __real_OCTIME(mode,out);
}
int __wrap_OCWRITE(char *path, char *data, int *length) {
    if (is("short")) {
        int n=*length-1;
        __real_OCWRITE(path,data,&n);
        return -1;
    }
    return __real_OCWRITE(path,data,length);
}
