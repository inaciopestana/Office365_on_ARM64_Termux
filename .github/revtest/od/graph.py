"""A stand-in for Microsoft Graph with one personal OneDrive in memory, for tests. usage: graph.py CERT KEY CONTROL_PORT"""
import http.server, json, ssl, sys, threading, time, urllib.parse as up, datetime, re, os
KIDS={}; LIFE=int(os.environ.get("LIFE",3600)); PAGE=int(os.environ.get("PAGE",3)); L=threading.RLock(); items={}; log=[]; reqs=[]; n=[0]; parts={}; down=[0]; LAT=float(os.environ.get('LAT',0)); PLAT=float(os.environ.get('PLAT',0))
def now(): return datetime.datetime.now(datetime.timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ")
def new(name,parent,data=None,mt=None):
    n[0]+=1; i="0123456789ABCDEF!%d"%(100+n[0]); items[i]=dict(id=i,name=name,parent=parent,data=data,mt=mt or now(),v=1); KIDS.setdefault(parent,[]).append(i); log.append(i); return i
root=new("root",None)
def js(i):
    x=items[i]; r={"id":i,"name":x["name"],"size":len(x["data"] or b""),"eTag":"%s.%d"%(i,x["v"]),"cTag":"c%s.%d"%(i,x["v"]),"createdDateTime":x["mt"],"lastModifiedDateTime":x["mt"],"fileSystemInfo":{"createdDateTime":x["mt"],"lastModifiedDateTime":x["mt"]},
      "parentReference":{"driveId":"0123456789abcdef","driveType":"personal","id":x["parent"] or "","path":"/drives/0123456789abcdef/root:"+up.quote(path(x["parent"])) if x["parent"] else None}}
    if x["parent"] is None: r["root"]={}; r["folder"]={"childCount":1}; del r["parentReference"]["path"]
    elif x["data"] is None: r["folder"]={"childCount":len(kids(i))}
    else: r["file"]={"mimeType":"application/octet-stream","hashes":{"quickXorHash":qxh(x["data"])}}
    if x.get("remote"): y=items[x["remote"]]; r.pop("file",0); r["remoteItem"]={"id":y["id"],"name":y["name"],"folder":{"childCount":1},"parentReference":{"driveId":"fedcba9876543210","driveType":"personal","id":"FEDCBA9876543210!1"},"lastModifiedDateTime":y["mt"],"createdDateTime":y["mt"]}
    if x.get("note"): r["package"]={"type":"oneNote"}; r.pop("folder",0); r.pop("file",0)
    if x.get("gone"): r["deleted"]={"state":"deleted"}
    return r
import base64, functools
@functools.lru_cache(None)
def qxh(d):
    h=0; M=(1<<160)-1
    for k in range(min(160,len(d))):        # bytes with the same position modulo 160 share the shift
        x=0
        for b in d[k::160]: x^=b
        v=x<<((k*11)%160); h^=(v&M)|(v>>160)
    r=bytearray(h.to_bytes(20,"little"))
    for k,b in enumerate(len(d).to_bytes(8,"little")): r[12+k]^=b
    return base64.b64encode(bytes(r)).decode()
def kids(i): return [k for k in KIDS.get(i,()) if items[k]["parent"]==i and not items[k].get("gone")]
def path(i): return "" if items[i]["parent"] is None else path(items[i]["parent"])+"/"+items[i]["name"]
def child(i,name): return next((k for k in kids(i) if items[k]["name"].lower()==name.lower()),None)
def walk(i,p):
    for c in [c for c in p.split("/") if c]:
        i=child(i,c) if i else None
    return i
def gone(i):
    items[i]["gone"]=True; log.append(i)
    for k in list(KIDS.get(i,())):
        if items[k]["parent"]==i and not items[k].get("gone"): gone(k)
def touch(i): items[i]["v"]+=1; log.append(i)
class H(http.server.BaseHTTPRequestHandler):
    protocol_version="HTTP/1.1"
    def log_message(s,*a): pass
    def out(s,code,o=None,h={}):
        b=o if isinstance(o,bytes) else json.dumps(o).encode() if o is not None else b""
        s.send_response(code)
        for k,v in h.items(): s.send_header(k,v)
        s.send_header("Content-Type","application/json"); s.send_header("Content-Length",str(len(b))); s.end_headers(); s.wfile.write(b)
    def body(s): return s.rfile.read(int(s.headers.get("Content-Length") or 0))
    def go(s):
        u=up.urlparse(s.path); q=dict(up.parse_qsl(u.query)); p=up.unquote(u.path); b=s.body(); m=s.command
        if time.time()<down[0]: s.connection.close(); return
        time.sleep(LAT+(PLAT if p.endswith("/delta") and not (q.get("token","").isdigit() and int(q["token"])>=len(log)-50) else 0))
        with L:
            reqs.append("%s %s %s"%(m,p,s.headers.get("Range") or ""))
            if p.endswith("/oauth2/v2.0/authorize"): return s.out(302,None,{"Location":q["redirect_uri"]+"?"+up.urlencode({"code":"C0DE","state":q["state"]})})
            if p.endswith("/oauth2/v2.0/token"): return s.out(200,{"access_token":"tok.%d"%time.time(),"refresh_token":"ref","token_type":"Bearer","expires_in":LIFE})
            a=re.match(r"[Bb]earer tok\.(\d+)$",s.headers.get("Authorization") or "")
            if p.startswith("/v1.0/") and (not a or time.time()-int(a[1])>LIFE-6): reqs.append("401"); return s.out(401,{"error":{"code":"InvalidAuthenticationToken","message":"Lifetime validation failed, the token is expired."}})
            if p=="/v1.0/me/drive": return s.out(200,{"id":"0123456789ABCDEF","driveType":"personal","owner":{"user":{"id":"0123456789abcdef"}},"quota":{"used":5<<30,"total":1<<40,"remaining":1<<39}})
            if p=="/v1.0/me/drives": return s.out(403,{"error":{"code":"accessDenied","message":"no"}})
            if u.path.startswith("/up/"):
                if m!="PUT": return s.out(204)
                sub=up.unquote(u.path[4:]); d,_,leaf=sub.rpartition("/"); par=walk(q["i"],d); k=child(par,leaf); g=re.match(r"bytes (\d+)-(\d+)/(\d+)",s.headers.get("Content-Range") or ""); part=parts.setdefault(s.path,bytearray()); part+=b
                if g and int(g[2])+1<int(g[3]): return s.out(202,{"nextExpectedRanges":["%d-"%(int(g[2])+1)]})
                b=bytes(parts.pop(s.path))
                if k: items[k]["data"]=b; items[k]["mt"]=now(); touch(k)
                else: k=new(leaf,par,b)
                return s.out(201,js(k))
            r=re.match(r"/v1\.0/drives/[^/]+(.*)$",p); rest=r[1] if r else None
            if rest is None: return s.out(404,{"error":{"code":"itemNotFound","message":p}})
            if rest=="": return s.out(200,{"id":"0123456789ABCDEF","driveType":"personal","quota":{"used":5<<30,"total":1<<40,"remaining":1<<39,"deleted":0}})
            g=re.match(r"/(?:root|items/([^/]+))/delta$",rest)
            if g:          # like the documentation says: no paths, almost nothing about deleted items; here in pages of 3
                PG=min(int(q.get("$top",PAGE)),1000); t=q.get("token",""); base="https://graph.microsoft.com/v1.0/drives/x/root/delta?$top=%d&token="%PG
                ids=[] if t=="latest" else [i for i in dict.fromkeys(log[int(t.split("-")[0] or 0):]) if not items[i].get("other")]; k=int(t.split("-")[1]) if "-" in t else 0; v=[]
                if not t: ids=[i for i in ids if not items[i].get("gone")]
                if os.environ.get("REVERSE") and not t.split("-")[0].strip("0"): ids.reverse()
                for i in ids[k:k+PG]:
                    x=js(i); x.get("parentReference",{}).pop("path",None)
                    v.append({"id":i,"deleted":{"state":"deleted"}} if "deleted" in x else x)
                if k+PG<len(ids): return s.out(200,{"value":v,"@odata.nextLink":base+"%s-%d"%(t.split("-")[0] or 0,k+PG)})
                return s.out(200,{"value":v,"@odata.deltaLink":base+"%d"%len(log)})
            r=re.match(r"/(?:root|items/([^/:]+))(?::/(.*?):?)?(?:/(children|content|createUploadSession))?$",rest)
            if not r: return s.out(404,{"error":{"code":"itemNotFound","message":rest}})
            i=root if r[1] in (None,"root") else r[1]; sub,act=r[2],r[3]
            if i not in items or items[i].get("gone"): return s.out(404,{"error":{"code":"itemNotFound","message":"gone"}})
            if act=="content" and m=="PUT":
                d,_,leaf=(sub or "").rpartition("/"); par=walk(i,d) if sub else items[i]["parent"]; k=child(par,leaf) if sub else i
                if k: items[k]["data"]=b; items[k]["mt"]=now(); touch(k)
                else: k=new(leaf,par,b)
                return s.out(201,js(k))
            k=walk(i,sub) if sub else i
            if act=="createUploadSession": return s.out(200,{"uploadUrl":"https://graph.microsoft.com/up/"+up.quote(sub or "",safe="")+"?i="+i})
            if not k: return s.out(404,{"error":{"code":"itemNotFound","message":"The resource could not be found."}})
            if act=="children":
                if m=="POST":
                    o=json.loads(b); 
                    if child(k,o["name"]): return s.out(409,{"error":{"code":"nameAlreadyExists","message":"x"}})
                    return s.out(201,js(new(o["name"],k)))
                return s.out(200,{"value":[js(c) for c in kids(k)]})
            if act=="content":
                d=items[k]["data"]; g=re.match(r"bytes=(\d+)-(\d*)",s.headers.get("Range") or "")
                if g and int(g[1])<len(d): a=int(g[1]); e=min(int(g[2] or len(d)-1),len(d)-1); return s.out(206,d[a:e+1],{"Content-Range":"bytes %d-%d/%d"%(a,e,len(d))})
                return s.out(200,d)
            if m=="GET": return s.out(200,js(k))
            if m=="DELETE": gone(k); return s.out(204)
            if m=="PATCH":
                o=json.loads(b); x=items[k]
                if "name" in o: x["name"]=o["name"]
                if o.get("parentReference",{}).get("id"): x["parent"]=o["parentReference"]["id"]; KIDS.setdefault(x["parent"],[]).append(k)
                if "fileSystemInfo" in o: x["mt"]=o["fileSystemInfo"]["lastModifiedDateTime"][:19]+"Z"
                touch(k); return s.out(200,js(k))
            s.out(400,{"error":{"code":"bad","message":m}})
    do_GET=do_PUT=do_POST=do_PATCH=do_DELETE=go
class C(http.server.BaseHTTPRequestHandler):          # what "another computer" does in the cloud
    def log_message(s,*a): pass
    def do_POST(s):
        b=s.rfile.read(int(s.headers.get("Content-Length") or 0)); q=dict(up.parse_qsl(up.urlparse(s.path).query)); p=q.get("path",""); a=up.urlparse(s.path).path; o=b"ok"
        with L:
            if a=="/put":
                d,_,leaf=p.strip("/").rpartition("/"); par=root
                for c in [c for c in d.split("/") if c]: par=child(par,c) or new(c,par)
                k=child(par,leaf)
                if k: items[k]["data"]=b; items[k]["mt"]=now(); touch(k)
                else: new(leaf,par,b)
            elif a=="/share": k=new("de outra pessoa",None); items[k]["other"]=1; j=new("dentro.txt",k,b"xx"); items[j]["other"]=1; j=new(p.strip("/"),root,b""); items[j]["remote"]=k
            elif a=="/more": j=new(q["name"],items[walk(root,p)]["remote"],b"yy"); items[j]["other"]=1
            elif a=="/down": down[0]=time.time()+int(q["s"])
            elif a=="/note": j=new(p.strip("/"),root,b"n"); items[j]["note"]=1
            elif a=="/many":
                for x in range(int(q["n"])):
                    d=new("pasta %04d"%x,walk(root,p))
                    for y in range(10): new("arquivo %02d.txt"%y,d,b"z")
            elif a=="/mkdir": d,_,leaf=p.strip("/").rpartition("/"); new(leaf,walk(root,d))
            elif a=="/del": gone(walk(root,p))
            elif a=="/mv": k=walk(root,p); d,_,leaf=q["to"].strip("/").rpartition("/"); items[k]["parent"]=walk(root,d); KIDS.setdefault(items[k]["parent"],[]).append(k); items[k]["name"]=leaf; touch(k)
            elif a=="/get": k=walk(root,p); o=items[k]["data"] if k else b"<none>"
            elif a=="/ls": o="\n".join(sorted(path(k)+("" if items[k]["data"] is None else " %d"%len(items[k]["data"])) for k in items if k!=root and not items[k].get("gone") )).encode()
            elif a=="/reqs": o="\n".join(reqs).encode(); reqs.clear()
        s.send_response(200); s.send_header("Content-Length",str(len(o))); s.end_headers(); s.wfile.write(o)
if __name__=="__main__":
    threading.Thread(target=http.server.ThreadingHTTPServer(("127.0.0.1",int(sys.argv[3])),C).serve_forever,daemon=True).start()
    h=http.server.ThreadingHTTPServer(("127.0.0.1",443),H); c=ssl.SSLContext(ssl.PROTOCOL_TLS_SERVER); c.load_cert_chain(sys.argv[1],sys.argv[2]); h.socket=c.wrap_socket(h.socket,server_side=True); h.serve_forever()
