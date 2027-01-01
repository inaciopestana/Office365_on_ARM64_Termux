# the phone's side, written from what its library does: same messages, same order, same way of reading the answers
import re, socket, struct, sys, time, os
state = sys.argv[1]; mode = sys.argv[2] if len(sys.argv) > 2 else ""
srv = socket.socket(); srv.setsockopt(socket.SOL_SOCKET, socket.SO_REUSEADDR, 1); srv.bind(("192.168.77.5", 7236)); srv.listen(1); srv.settimeout(30)
c, a = srv.accept(); buf = b""; seq = 0
def send(s): c.sendall(s.encode())
def req(first, body="", extra=""):
    global seq; seq += 1
    send("%s\r\nDate: x\r\nServer: AllShareCast/Galaxy/3.2/NIBC\r\nCSeq: %d\r\n%s%s\r\n%s" % (first, seq, extra, "Content-Type: text/parameters\r\nContent-Length: %d\r\n" % len(body) if body else "", body)); return seq
def msg():
    global buf
    while True:
        h, s, r = buf.partition(b"\r\n\r\n"); n = re.search(rb"(?i)content-length: (\d+)", h); n = int(n[1]) if n else 0
        if s and len(r) >= n: buf = r[n:]; return h.decode(), r[:n].decode()
        d = c.recv(4096)
        if not d: open(state, "w").write(""); print("closed by PC"); sys.exit()
        buf += d
def need(ok, t): 
    if not ok: print("BAD:", t); c.close(); open(state, "w").write(""); sys.exit(1)
def reply(n):
    h, b = msg(); need(h.startswith("RTSP/1.0 200") and "CSeq: %d" % n in h, h); return b
def cs(h): return re.search(r"CSeq: (\d+)", h)[1]
reply(req("OPTIONS * RTSP/1.0", "", "Require: org.wfa.wfd1.0\r\n"))
h, b = msg(); need(h.startswith("OPTIONS * RTSP/1.0"), h); send("RTSP/1.0 200 OK\r\nCSeq: %s\r\nPublic: org.wfa.wfd1.0, SETUP, TEARDOWN, PLAY, PAUSE, GET_PARAMETER, SET_PARAMETER\r\n\r\n" % cs(h))
ask = "wfd_content_protection wfd_video_formats wfd_audio_codecs wfd_client_rtp_ports wfd_rename_capability wfd_sec_screensharing wfd_sec_portrait_display wfd_sec_rotation wfd_sec_hw_rotation wfd2_video_formats wfd2_audio_codecs wfd_sec_framerate wfd_sec_tcptransport".split()
b = reply(req("GET_PARAMETER rtsp://localhost/wfd1.0 RTSP/1.0", "".join(x + "\r\n" for x in ask)))
p = dict(x.split(": ", 1) for x in b.split("\r\n") if x); print("M3:", p)
v = p["wfd_video_formats"]; need(len(v) - 6 >= 58 and re.match(r"[0-9a-f]{2} [0-9a-f]{2} ", v), "video formats"); need(re.fullmatch(r"RTP/AVP/UDP;unicast (\d+) 0 mode=play", p["wfd_client_rtp_ports"]), "ports")
if mode == "refuse": need(False, "test: closes in the middle")
reply(req("SET_PARAMETER rtsp://localhost/wfd1.0 RTSP/1.0", "wfd_video_formats: 38 00 01 08 00000080 00000000 00000000 00 0000 0000 00 none none\r\nwfd_presentation_URL: rtsp://192.168.77.5/wfd1.0/streamid=0 none\r\nwfd_client_rtp_ports: %s\r\n" % p["wfd_client_rtp_ports"]))
reply(req("SET_PARAMETER rtsp://localhost/wfd1.0 RTSP/1.0", "wfd_trigger_method: SETUP\r\n"))
h, b = msg(); need(h.startswith("SETUP rtsp://192.168.77.5/wfd1.0/streamid=0 RTSP/1.0"), h); port = int(re.search(r"Transport: RTP/AVP/UDP;unicast;client_port=(\d+)-\d+", h)[1])
send("RTSP/1.0 200 OK\r\nCSeq: %s\r\nSession: 846930886;timeout=30\r\nTransport: RTP/AVP/UDP;unicast;client_port=%d-%d;server_port=15550-15551\r\n\r\n" % (cs(h), port, port + 1))
h, b = msg(); need(h.startswith("PLAY ") and "Session: 846930886" in h and ";timeout" not in h, h); send("RTSP/1.0 200 OK\r\nCSeq: %s\r\nSession: 846930886;timeout=30\r\nRange: npt=now-\r\n\r\n" % cs(h))
u = socket.socket(socket.AF_INET, socket.SOCK_DGRAM); u.connect(("192.168.77.5", port)); [u.send(b"\x80\x21" + b"x" * 1400) for _ in range(300)]; time.sleep(1); u.send(b"again"); open(state, "w").write("2")
reply(req("GET_PARAMETER rtsp://localhost/wfd1.0 RTSP/1.0", "", "Session: 846930886\r\n")); print("M16 answered")
if mode == "exit": time.sleep(2); reply(req("SET_PARAMETER rtsp://localhost/wfd1.0 RTSP/1.0", "wfd_trigger_method: TEARDOWN\r\n"))
h, b = msg(); print("end:", h.split("\r\n")[0]); send("RTSP/1.0 200 OK\r\nCSeq: %s\r\n\r\n" % cs(h)); open(state, "w").write(""); time.sleep(0.2); c.close()
