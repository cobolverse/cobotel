# SPDX-License-Identifier: MIT
"""Trace SDK black-box suite. No network beyond a loopback test server."""
import http.server
import json
from pathlib import Path
import subprocess
import tempfile
import threading
import time
from host import command as cmd, invoke, environment

init, start, end, flush, stop = [cmd(v) for v in "INIT START END FLUSH STOP".split()]
single = [init, start, end, stop]
parent = "00-" + "0"*31 + "f-" + "0"*15 + "1-03"
child = cmd("START", "child", parent)


def spans(line):
    resource, = json.loads(line)["resourceSpans"]
    scope, = resource["scopeSpans"]
    assert scope["scope"]["name"] == "cobotel"
    return scope["spans"]


def check(commands, codes, **opts):
    rows, output = invoke(commands, **opts)
    assert [r[0] for r in rows] == codes, (rows[-5:], codes[-5:])
    return rows, output


def sessions():
    # TC-SDK-001 TC-SDK-002 TC-SDK-003
    assert check([start, cmd("OTHER")], [3, 2])[0][-1][1:] == (0, 0, 0, "")
    for config in (dict(OTEL_TRACES_EXPORTER=""), dict(OTEL_SDK_DISABLED="tRUe",
                   OTEL_TRACES_EXPORTER="otlp", OTEL_EXPORTER_OTLP_ENDPOINT="bad")):
        rows, output = check([init, init, start, end, flush, stop], [1, 3, 1, 1, 1, 0], **config)
        assert not output and all(s[1:] == (0, 0, 0, "") for s in rows)
    check([init, init, stop, stop, init], [0, 3, 0, 0, 0])
    # TC-SDK-004
    rows, _ = check([init] + [start]*33 + [end]*33, [0]*33 + [5] + [0]*32 + [3])
    assert rows[32][1:] == rows[33][1:]
    assert [r[-1] for r in rows[:32]] == [r[-1] for r in rows[34:66][::-1]]
    # TC-SDK-005 TC-SDK-007 TC-SDK-014
    quiet = cmd("START", parent=parent[:-1]+"2", session=2)
    rows, output = check([init, child, cmd("INIT", session=2), quiet,
                          cmd("STOP", session=2), end, stop], [0, 0, 0, 0, 3, 0, 0],
                         OTEL_TRACES_SAMPLER="parentbased_always_off")
    assert rows[1][-1].endswith("01") and rows[3][-1].endswith("00")
    assert rows[1][-1][36:52] != rows[3][-1][36:52] and rows[4][3] == 0
    one, = spans(output)
    assert one["parentSpanId"] == parent[36:52] and one["traceId"] == parent[3:35]
    assert check([init, start, stop], [0, 0, 3])[0][-1][3] == 1
    # TC-SDK-006
    for label in ["", "a\x01", '"', "foo bar", " +"]:
        check([init, cmd("START", label)], [0, 4])
    for label in ["A", "AZaz09_-./:"+"x"*117]:
        _, output = check([init, cmd("START", label), end, stop], [0]*4)
        assert spans(output)[0]["name"] == label
    # TC-SDK-008
    for bad in ("", parent.upper(), parent.replace("f", "0"), parent.replace("1", "0"),
                parent.replace("00-", "01-", 1), parent.replace("-", "_"),
                parent[:35]+"+"+parent[36:], parent[:52]+"+"+parent[53:],
                parent[:-1]+"g", parent[:3]+"g"+parent[4:]):
        rows, output = check([init, cmd("START", parent=bad), end, stop], [0]*4)
        assert rows[1][-1][:35] != parent[:35] and "parentSpanId" not in spans(output)[0]
    # TC-SDK-009 TC-SDK-010 TC-SDK-016
    def fault(mode, codes, work=single):
        return check(work, codes, binary="build/faultdrive", SDK_FAULT=mode)

    fault("first", [0]*4)
    for mode in ["zero", "fail", "clock"]:
        fault(mode, [0, 6, 3, 0])
    fault("collision", [0, 6], [init, child])
    # A second draw recovers from one collision with a remote parent.
    _, out = fault("recover", [0]*4, [init, child, end, stop])
    span, = spans(out)
    assert span["parentSpanId"] == parent[36:52] != span["spanId"]
    # Realtime steps backwards between parent and child starts.
    # The monotonic clock advances 17 ns on each call regardless.
    _, out = fault("rollback", [0]*6, [init, start, child, end, end, stop])
    nested, root = spans(out)
    assert int(root["startTimeUnixNano"]) > int(nested["startTimeUnixNano"]) > 2**53
    assert int(root["endTimeUnixNano"]) - int(root["startTimeUnixNano"]) == 51
    assert int(nested["endTimeUnixNano"]) - int(nested["startTimeUnixNano"]) == 17
    for mode in ["max", "reverse", "end-clock"]:
        rows, out = fault(mode, [0, 0, 6, 0])
        assert not out and rows[-1][3] == 1
    rows, out = fault("short", [0, 0, 0, 9])
    assert not out.endswith("\n") and rows[-1][3] == 1
    # TC-SDK-011 TC-SDK-012 TC-SDK-013
    for result in range(3):
        _, output = check([init, start, cmd("END", result=3), cmd("END", result=result), stop],
                          [0, 0, 4, 0, 0])
        assert spans(output)[0]["status"] == {"code": result}
    rows, output = check([init, start, child, end, end, stop], [0, 0, 0, 0, 7, 0],
                         OTEL_BSP_MAX_QUEUE_SIZE="1")
    assert rows[-1][3] == 1 and spans(output)[0]["name"] == "child"
    rows, output = check([init, start, child, end, flush, flush, end, stop], [0]*8)
    assert rows[4][-1] == rows[5][-1] == rows[1][-1]
    assert [spans(line)[0]["name"] for line in output.splitlines()] == ["child", "JOB"]
    # TC-SDK-015 TC-SDK-018
    url = "http://127.0.0.1:4318"
    for field, values in {
        "TRACES_EXPORTER": ["zipkin", "CONSOLE"], "TRACES_SAMPLER": ["random"],
        "SERVICE_NAME": ["x"*129, "x"*2049, "job name"], "BSP_MAX_QUEUE_SIZE": ["0", "129"],
        "EXPORTER_OTLP_PROTOCOL": ["http/protobuf"], "EXPORTER_OTLP_TIMEOUT": ["0", "10001", "-1"],
        "EXPORTER_OTLP_ENDPOINT": ["", "http://example.org", url+"/?x", url+"#fragment",
                                   "https://name@example.com", url+"/"+"a"*2030],
    }.items():
        for value in values:
            env = dict(OTEL_TRACES_EXPORTER="otlp", OTEL_EXPORTER_OTLP_ENDPOINT=url)
            env["OTEL_"+field] = value
            check([init, start], [8, 3], **env)
    for bound in ("1", "10000"):
        check([init], [0], OTEL_TRACES_EXPORTER="otlp", OTEL_EXPORTER_OTLP_ENDPOINT=url,
              OTEL_EXPORTER_OTLP_TIMEOUT=bound)
    # TC-SDK-016
    with tempfile.TemporaryDirectory() as td:
        p = Path(td)/"sink"
        p.touch(0o600)
        config = dict(OTEL_TRACES_EXPORTER="file", COBOTEL_FILE=str(p))
        assert not check(single, [0]*4, **config)[1]
        assert p.read_bytes().endswith(b"\n") and len(spans(p.read_text())) == 1
        link = p.with_suffix(".link")
        link.symlink_to(p)
        check(single, [0, 0, 0, 9], **{**config, "COBOTEL_FILE": str(link)})
        p.chmod(0o644)
        assert not check(single, [0, 0, 0, 9], **config)[1]
    # TC-SDK-019
    _, out = check([init] + [cmd("START", "x"*128, parent), end]*128 + [stop],
                   [0]*258, OTEL_BSP_MAX_QUEUE_SIZE="128")
    assert len(spans(out)) == 128 and len(out) < 131072


class Receiver(http.server.BaseHTTPRequestHandler):
    def log_message(self, *args):
        pass

    def do_POST(self):
        payload = self.rfile.read(int(self.headers["Content-Length"]))
        requests.append((self.path, self.headers, payload))
        status, body, *headers = responses.pop(0)
        if status == 0:
            return
        self.send_response(status)
        for k, v in headers:
            self.send_header(k, v)
        if not any(k == "Content-Type" for k, v in headers):
            self.send_header("Content-Type", "application/json")
        self.end_headers()
        self.wfile.write(body)


requests, responses = [], []


def transport():
    server = http.server.HTTPServer(("127.0.0.1", 0), Receiver)
    thread = threading.Thread(target=lambda: server.serve_forever(.01), daemon=True)
    thread.start()
    url = f"http://127.0.0.1:{server.server_port}"
    endpoint = dict(OTEL_TRACES_EXPORTER="otlp", OTEL_EXPORTER_OTLP_ENDPOINT=url,
                    HTTP_PROXY="http://127.0.0.1:1", NO_PROXY="")

    def post(reply, code=0, dropped=0, **opts):
        requests.clear()
        responses[:] = reply
        batch = [init] + [start, end]*3 + [flush, stop]
        rows, out = check(batch, [0]*7 + [code, 0], **{**endpoint, **opts})
        assert rows[-1][3] == dropped and not out and not responses
        assert len(requests) == len(reply)
        return requests[-1] if requests else None

    # TC-SDK-017 TC-SDK-018
    ok = (200, b"{}")
    for suffix in ["/path", "/path/"]:
        path, headers, payload = post([ok], OTEL_EXPORTER_OTLP_ENDPOINT=url+suffix)
        assert path == "/path/v1/traces" and len(spans(payload)) == 3
        assert headers["Content-Type"] == "application/json"
    # A configured signal path must reach the receiver unchanged.
    exact = "/prefix/../v1/traces"
    path, _, _ = post([ok], OTEL_EXPORTER_OTLP_TRACES_ENDPOINT=url+exact)
    assert path == exact, path
    with tempfile.TemporaryDirectory() as td:
        p = Path(td)/"token"
        p.touch(0o600)
        p.write_text("a"*64+"\n")
        path, headers, _ = post([ok], COBOTEL_TOKEN_FILE=str(p), OTEL_EXPORTER_OTLP_PROTOCOL="bad",
                                OTEL_EXPORTER_OTLP_TRACES_ENDPOINT=url+"/exact",
                                OTEL_EXPORTER_OTLP_TRACES_PROTOCOL="http/json",
                                OTEL_EXPORTER_OTLP_TIMEOUT="bad", OTEL_EXPORTER_OTLP_TRACES_TIMEOUT="999")
        assert path == "/exact" and headers["Authorization"] == "Bearer "+"a"*64
        p.write_text("not valid")
        post([], 9, 3, COBOTEL_TOKEN_FILE=str(p))
    post([(302, b"", ("Location", url))], 9, 3)
    # TC-SDK-020 TC-SDK-021
    post([(200, b' {"partialSuccess": {}} \n')])
    post([(200, b'{"partialSuccess":{"errorMessage":"warn"}}')], 10)
    for n in ('"2"', '2'):
        body = '{"partialSuccess":{"rejectedSpans":'+n+',"errorMessage":"a\\n"}}'
        post([(200, body.encode())], 10, 2)
    # TC-SDK-020 TC-SDK-021. Malformed diagnostic text invalidates the
    # entire acknowledgement, even if we already read a rejection count.
    prefix = b'{"partialSuccess":{"rejectedSpans":"1","errorMessage":"'
    suffix = b'"}}'
    for message in (b"\xc2\x80\xdf\xbf", b"\xe0\xa0\x80\xed\x9f\xbf",
                    b"\xee\x80\x80\xef\xbf\xbf", b"\xf0\x90\x80\x80\xf4\x8f\xbf\xbf",
                    br"\uD7FF\ue000\uD800\udc00\udbFF\uDFFF", br"\\uD800"):
        post([(200, prefix + message + suffix)], 10, 1)
    for message in (b"\x80", b"\xc0\xaf", b"\xe0\x9f\xbf", b"\xed\xa0\x80",
                    b"\xf0\x8f\xbf\xbf", b"\xf4\x90\x80\x80", b"\xf5\x80\x80\x80",
                    b"\xc2", b"\xe2\x82", b"\xf0\x90\x80", b"\xff", b"\x01",
                    br"\ud800", br"\udfff", br"\uDC00\uD800", br"\ud800\u0061",
                    br"\uD800\uDBFF", br"\uD800\uDcg9", br"\uFFF"):
        post([(200, prefix + message + suffix)], 9, 3)
    for fragment in (b"\xc2", b"\xe2\x82", b"\xf0\x90\x80", br"\ud800\uDC0"):
        # Truncated exactly at the receive buffer boundary.
        post([(200, prefix.ljust(16384-len(fragment)) + fragment)], 9, 3)
    post([(200, b"{}"+b" "*16382)])
    for body in (b"", b"[]", b"{}x", b"{}"+b" "*16383, b'{"partialSuccess":{"rejectedSpans":4}}',
                 b'{"partialSuccess":{"errorMessage":"a","errorMessage":"b"}}',
                 b'{"partialSuccess":{"rejectedSpans":"1",}}'):
        post([(200, body)], 9, 3)
    post([(200, b"{}", ("Content-Type", "text/html"))], 9, 3)
    for status in [400, 401, 500]:
        post([(status, b"")], 9, 3)
    # TC-SDK-022
    for status in [0, 408, 429, 502, 503, 504]:
        post([(status, b"<html>"), ok])
        assert requests[0][2] == requests[1][2]
    post([(503, b"")]*3, 9, 3)
    before = time.monotonic()
    post([(429, b"", ("Retry-After", "20"))], 9, 3)
    assert time.monotonic() - before < 2
    server.shutdown()
    server.server_close()
    # TC-SDK-023 TC-SDK-025
    post([], 9, 3, OTEL_EXPORTER_OTLP_TIMEOUT="20")
    for args, config, rc in [([], dict(OTEL_TRACES_EXPORTER="none"), 0),
                             ([], {}, 0), (["bad"], {}, 2), ([], endpoint, 1)]:
        p = subprocess.run(["build/cobotel-example", *args], env=environment(**config),
                           capture_output=True, timeout=5)
        assert p.returncode == rc and not p.stdout
        if not config and not args:
            assert len(spans(p.stderr)) == 2
        else:
            assert not p.stderr


if __name__ == "__main__":
    sessions()
    transport()
