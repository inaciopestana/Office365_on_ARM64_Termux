# Do Microsoft's servers for the sign-in answer from this network? Only reads: looks up the names, connects and disconnects, for one minute.
# Called by install-report.sh --network, inside the Ubuntu folder and as its normal user. Nothing about the user is sent or shown.
import collections, os, random, socket, ssl, struct, sys, threading, time

HOSTS = ("officeclient.microsoft.com", "ecs.office.com", "odc.officeapps.live.com", "login.live.com")
ROUNDS, WAIT = int(os.environ.get("ROUNDS", "10")), 6
servers = [l.split()[1] for l in open("/etc/resolv.conf") if l.startswith("nameserver")][:3]


def name(b, i):
    """A name inside a DNS answer -> text, next position."""
    out, end = [], None
    while b[i]:
        if b[i] >= 192:
            end = end or i + 2
            i = struct.unpack(">H", b[i:i + 2])[0] & 0x3fff
            continue
        out.append(b[i + 1:i + 1 + b[i]].decode("latin1"))
        i += 1 + b[i]
    return ".".join(out), end or i + 1


def ask(server, host, kind):
    """One DNS question by hand -> milliseconds or None, addresses, last alias, seconds it may be kept."""
    q = struct.pack(">HHHHHH", random.randrange(65536), 0x100, 1, 0, 0, 0) + b"".join(bytes([len(p)]) + p.encode() for p in host.split(".")) + struct.pack(">BHH", 0, kind, 1)
    s = socket.socket(socket.AF_INET6 if ":" in server else socket.AF_INET, socket.SOCK_DGRAM)
    s.settimeout(3)
    t = time.time()
    try:
        s.sendto(q, (server, 53))
        b = s.recv(4096)
    except OSError:
        return None, [], "", 0
    finally:
        s.close()
    ms = (time.time() - t) * 1000
    i = name(b, 12)[1] + 4
    ips, alias, keep = [], "", 0
    for _ in range(struct.unpack(">H", b[6:8])[0]):
        i = name(b, i)[1]
        k, _c, ttl, n = struct.unpack(">HHIH", b[i:i + 10])
        i += 10
        if k == 5:
            alias = name(b, i)[0]
        if k == kind:
            ips.append(socket.inet_ntop(socket.AF_INET if kind == 1 else socket.AF_INET6, b[i:i + n]))
            keep = ttl
        i += n
    return ms, ips, alias, keep


def reach(ip, host):
    """Connects as Word does -> what happened, milliseconds to connect, milliseconds with encryption."""
    s = socket.socket(socket.AF_INET6 if ":" in ip else socket.AF_INET)
    s.settimeout(WAIT)
    t = time.time()
    try:
        s.connect((ip, 443))
    except OSError as e:
        s.close()
        return "NO ANSWER in %d s" % WAIT if isinstance(e, TimeoutError) else type(e).__name__ + " " + os.strerror(e.errno or 0), None, None
    a = (time.time() - t) * 1000
    try:
        with ssl.create_default_context().wrap_socket(s, server_hostname=host):
            return "ok", a, (time.time() - t) * 1000
    except OSError as e:
        return "connected, but encryption failed: " + type(e).__name__, a, None
    finally:
        s.close()


res = collections.defaultdict(lambda: collections.defaultdict(list))
given, dns = collections.defaultdict(collections.Counter), collections.defaultdict(list)
print("== name servers of this Ubuntu: %s; %d rounds; user %d" % (", ".join(servers), ROUNDS, os.getuid()))


def one(host, r):
    ips = set()
    for srv in servers:
        ms, a, alias, keep = ask(srv, host, 1)
        dns[srv].append(ms)
        given[host][(srv, " ".join(sorted(a)) or "nothing", alias, )] += 1
        ips.update(a)
        if r == 0:
            six = ask(srv, host, 28)[1]
            if six and srv == servers[0]:
                ips.add(sorted(six)[0])
    for ip in sorted(ips):
        x = reach(ip, host)
        res[host][ip].append(x)
        if x[0] != "ok":
            print("  %s  %s %s: %s" % (time.strftime("%H:%M:%S"), host, ip, x[0]), flush=True)


for r in range(ROUNDS):
    t = time.time()
    th = [threading.Thread(target=one, args=(h, r)) for h in HOSTS]
    [x.start() for x in th]
    [x.join() for x in th]
    if r < ROUNDS - 1:
        time.sleep(max(0, 5 - (time.time() - t)))
for s in servers:
    v = [x for x in dns[s] if x is not None]
    print("== name server %s: %d questions, %d without an answer, %s ms" % (s, len(dns[s]), len(dns[s]) - len(v), "%d to %d" % (min(v), max(v)) if v else "-"))
for h in HOSTS:
    print("== " + h)
    for (srv, ips, alias), n in sorted(given[h].items()):
        print("  %s said %d times: %s  (%s)" % (srv, n, ips, alias))
    for ip, l in sorted(res[h].items()):
        ok = [x for x in l if x[0] == "ok"]
        print("  %-40s %d of %d ok%s" % (ip, len(ok), len(l), ", connect %d to %d ms, encrypted %d to %d ms" % (
            min(x[1] for x in ok), max(x[1] for x in ok), min(x[2] for x in ok), max(x[2] for x in ok)) if ok else ""))
