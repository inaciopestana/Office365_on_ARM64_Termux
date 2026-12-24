#!/usr/bin/env python3
"""Finds an address of Microsoft's list server that answers, for names.so to give to Office (docs/11).

  names.py [SECONDS]    looks for up to SECONDS (default 20) and writes the file OFFICE365_NAMES; exit code 0 if one was found
  names.py --show       only shows what each name server says and which addresses answer

The name sometimes leads to a server that answers nobody. Every address comes from the name servers and is only used if it proves, with
its certificate, that it is Microsoft's."""
import os, random, socket, ssl, struct, sys, threading, time

HOSTS = ("officeclient.microsoft.com",)
FILE = os.environ.get("OFFICE365_NAMES") or os.path.expanduser("~/.cache/office365/names")
os.environ.setdefault("RES_OPTIONS", "single-request-reopen timeout:1 attempts:4")   # begin.sh says why
LIMIT = 3.0     # a good server connects in 0.02 s and proves itself in 0.1 s; from far away, 0.8 s


def servers():
    try:
        with open("/etc/resolv.conf") as f:
            return [l.split()[1] for l in f if l.startswith("nameserver") and len(l.split()) > 1][:3]
    except OSError:
        return []


def name(b, i):
    """A name inside an answer -> its text and the next position."""
    out, end = [], None
    for _ in range(128):
        n = b[i]
        if n >= 192:
            end = end or i + 2
            i = struct.unpack(">H", b[i:i + 2])[0] & 0x3fff
        elif n:
            out.append(b[i + 1:i + 1 + n].decode("latin1"))
            i += 1 + n
        else:
            break
    return ".".join(out), end or i + 1


def ask(server, host):
    """What one name server says -> addresses and the names it went through."""
    number = random.randrange(65536)
    q = struct.pack(">HHHHHH", number, 0x100, 1, 0, 0, 0) + b"".join(bytes([len(p)]) + p.encode() for p in host.split(".")) + struct.pack(">BHH", 0, 1, 1)
    with socket.socket(socket.AF_INET6 if ":" in server else socket.AF_INET, socket.SOCK_DGRAM) as s:
        s.settimeout(1.5)
        try:
            s.connect((server, 53))
            s.send(q)
            b = s.recv(4096)
            if b[:2] != q[:2]:
                return [], []
            i, ips, way = name(b, 12)[1] + 4, [], []
            for _ in range(struct.unpack(">H", b[6:8])[0]):
                i = name(b, i)[1]
                kind, _c, _t, n = struct.unpack(">HHIH", b[i:i + 10])
                i += 10
                if kind == 5:
                    way.append(name(b, i)[0])
                elif kind == 1 and n == 4:
                    ips.append(socket.inet_ntoa(b[i:i + 4]))
                i += n
            return ips, way
        except (OSError, struct.error, IndexError):
            return [], []


def system(host):
    try:
        return [x[4][0] for x in socket.getaddrinfo(host, 443, socket.AF_INET, socket.SOCK_STREAM)]
    except OSError:
        return []


def answers(ip, host):
    """Connects and checks the certificate, without asking for anything -> seconds, or None."""
    t = time.time()
    try:
        with socket.create_connection((ip, 443), LIMIT) as s, ssl.create_default_context().wrap_socket(s, server_hostname=host):
            return time.time() - t
    except (OSError, ValueError):
        return None


def candidates(host):
    """Up to 2 addresses from the system and from each name server, asked at the same time."""
    found, jobs = {}, []
    for i, f in enumerate([lambda: system(host)] + [lambda s=s: ask(s, host)[0] for s in servers()]):
        jobs.append(threading.Thread(target=lambda i=i, f=f: found.__setitem__(i, f()[:2]), daemon=True))
        jobs[-1].start()
    for j in jobs:
        j.join(6)
    return list(dict.fromkeys(ip for i in sorted(found) for ip in found[i]))


def good(host, end):
    """The first address that answers. The name servers are asked again until the time is over; a bad address rests for 10 s."""
    tried = {}
    while True:
        new = [ip for ip in candidates(host) if time.time() - tried.get(ip, 0) > 10]
        tried.update((ip, time.time()) for ip in new)
        won, done = [], threading.Event()
        left = [len(new)]
        lock = threading.Lock()

        def attempt(ip):
            ok = answers(ip, host) is not None
            with lock:
                left[0] -= 1
                if ok:
                    won.append(ip)
                if ok or not left[0]:
                    done.set()
        for ip in new:
            threading.Thread(target=attempt, args=(ip,), daemon=True).start()
        if new:
            done.wait(LIMIT * 2 + 1)
        if won:
            return won[0]
        if time.time() > end:
            return None
        time.sleep(1.5)


def show():
    for host in HOSTS:
        print("== " + host)
        rows = [("this Ubuntu", system(host), [])] + [(s, *ask(s, host)) for s in servers()]
        for who, ips, way in rows:
            print("  %s: %s%s" % (who, " ".join(ips) or "no answer", "   through " + " > ".join(way) if way else ""))
        for ip in dict.fromkeys(ip for _, ips, _ in rows for ip in ips):
            t = answers(ip, host)
            print("  %-16s %s" % (ip, "answers (%.2f s)" % t if t is not None else "DOES NOT ANSWER"))


def main():
    if sys.argv[1:] == ["--show"]:
        return show()
    end = time.time() + float(sys.argv[1] if len(sys.argv) > 1 else 20)
    lines = ["%s %s" % (ip, h) for h in HOSTS for ip in [good(h, end)] if ip]
    if not lines:
        sys.exit(1)      # the file of the last time stays; names.so ignores it when it is old
    os.makedirs(os.path.dirname(FILE), exist_ok=True)
    new = "%s.%d" % (FILE, os.getpid())
    with open(new, "w") as f:
        f.write("\n".join(lines) + "\n")
    os.replace(new, FILE)


if __name__ == "__main__":
    main()
