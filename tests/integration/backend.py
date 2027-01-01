# SPDX-License-Identifier: MIT
"""TC-SDK-024 TC-SDK-028. Optional isolated Jaeger and real Python OpenTelemetry."""
import json
import subprocess
import time
import urllib.request
from pathlib import Path
from opentelemetry.sdk.trace import TracerProvider
from opentelemetry.trace.propagation.tracecontext import TraceContextTextMapPropagator
from host import invoke, command


def jaeger():
    url = "http://127.0.0.1:4318/v1/traces"
    rows, err = invoke([command(v, v.lower()) for v in ("INIT","START","START","END","END","FLUSH","STOP")],
                       OTEL_TRACES_EXPORTER="otlp", OTEL_EXPORTER_OTLP_TRACES_ENDPOINT=url)
    assert not err and all(row[0] == 0 for row in rows), rows
    trace = rows[1][-1][3:35]
    captures = json.loads(Path("site/sessions.json").read_text())
    for item in captures.values():
        if not item["raw"]:
            continue
        req = urllib.request.Request(url, item["raw"].encode(), {"Content-Type":"application/json"})
        with urllib.request.urlopen(req, timeout=3) as r:
            assert r.status == 200
    time.sleep(2)
    def lookup(t):
        with urllib.request.urlopen("http://127.0.0.1:16686/api/traces/"+t,timeout=3) as r:
            return {s["spanID"]:s for s in json.load(r)["data"][0]["spans"]}
    result = lookup(trace)
    assert result[rows[2][-1][36:52]]["references"][0]["spanID"] == rows[1][-1][36:52]
    for item in captures.values():
        if not item["raw"]:
            continue
        original = json.loads(item["raw"])["resourceSpans"][0]["scopeSpans"][0]["spans"]
        result = lookup(original[0]["traceId"])
        for s in original:
            span = result[s["spanId"]]
            assert span["operationName"] == s["name"]
            assert int(s["startTimeUnixNano"]) > 2**53
            assert abs(span["startTime"] - int(s["startTimeUnixNano"])//1000) <= 1
            if "parentSpanId" in s:
                assert span["references"][0]["spanID"] == s["parentSpanId"]
    print("TC-SDK-024 direct OTLP and all six sampled exports matched Jaeger")


def propagate():
    java = subprocess.check_output(["java","-cp","build","Parent"],text=True)
    tracer = TracerProvider().get_tracer("python")
    for bit in ("0", "1"):
        rows, output = invoke([command("INIT"),command("START",parent=java+"-0"+bit),
                               command("END"),command("STOP")])
        context = rows[1][-1]
        with tracer.start_as_current_span("notify", context=TraceContextTextMapPropagator().extract(
                {"traceparent": context})) as span:
            current = span.get_span_context()
            assert current.trace_id == int(java[3:35],16)
            assert current.span_id not in (int(java[36:52],16), int(context[36:52],16))
            if bit == "1":
                child = json.loads(output)["resourceSpans"][0]["scopeSpans"][0]["spans"][0]
                assert child["parentSpanId"] == java[36:52]
                assert span.parent.span_id == int(child["spanId"],16)
            else:
                assert not output and not span.is_recording()
    print("TC-SDK-028 Java parent, GnuCOBOL span, Python child sampled and unsampled")


if __name__ == "__main__":
    propagate()
    jaeger()
