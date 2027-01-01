# ntfy and the open ports of the pretend phone. argv: folder
import http.server, json, os, socket, sys, threading, time
B = sys.argv[1]
class H(http.server.BaseHTTPRequestHandler):
    def do_GET(self):
        t = self.path.split("/")[1]; f = B + "/topic-" + t
        if not os.path.exists(f): self.send_response(200); self.end_headers(); return
        self.send_response(200); self.end_headers()
        self.wfile.write((json.dumps({"event": "open"}) + "\n").encode())
        for n, x in enumerate(open(f).read().split("\n---\n")):
            title, _, text = x.partition("\n"); self.wfile.write((json.dumps({"id": str(n), "time": 1 + n, "event": "message", "title": title, "message": text}) + "\n").encode())
    def log_message(self, *a): open(B + "/ntfy.log", "a").write(a[1] + "\n")
threading.Thread(target=http.server.ThreadingHTTPServer(("192.168.77.5", 8099), H).serve_forever, daemon=True).start()
s = None; now = ""
while True:
    p = open(B + "/port").read().strip()
    if p != now:
        if s: s.close()
        now = p
        if p != "0": s = socket.socket(); s.setsockopt(socket.SOL_SOCKET, socket.SO_REUSEADDR, 1); s.bind(("192.168.77.5", int(p))); s.listen(50)
    time.sleep(0.1)
