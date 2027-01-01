# plays the part of Wine: starts file-dialog, sends the description, shows what comes, answers "done"
import subprocess,sys,threading,time,os
desc=sys.argv[1]; script=sys.argv[2:]
env=dict(os.environ); env.setdefault("LANGUAGE","pt_BR")
t0=time.time()
p=subprocess.Popen([os.environ["FD"]],stdin=subprocess.PIPE,stdout=subprocess.PIPE,text=True,env=env)
def say(l): p.stdin.write(l+"\n"); p.stdin.flush()
ready=threading.Event()
def rd():
    for l in p.stdout:
        l=l.rstrip("\n"); print("%.2f < %s"%(time.time()-t0,l.replace("\t"," | ")),flush=True)
        k=l.split("\t")[0]
        if k=="ready": ready.set()
        if k in("type","folder","selection","clicked","toggled","selected","text","activating"): say("done")
        if k=="accept": say(os.environ.get("ONACCEPT","close").replace("\\t","\t"))
        if k=="answer": say("close")
        if k=="cancel": say("close")
    print("%.2f end %s"%(time.time()-t0,p.wait()),flush=True); ready.set()
threading.Thread(target=rd).start()
for l in open(desc).read().split("\n"):
    if l=="show": ready.wait(5)
    if l and not l.startswith("#"): 
        try: say(l.replace("|","\t"))
        except BrokenPipeError: break
time.sleep(1.5)
for c in script:
    if c.startswith("sleep"): time.sleep(float(c[5:]))
    elif c.startswith("say "): say(c[4:].replace("|","\t"))
    else: subprocess.run(c,shell=True)
    time.sleep(0.5)
