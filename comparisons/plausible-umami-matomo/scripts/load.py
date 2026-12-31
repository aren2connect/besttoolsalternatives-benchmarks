# Fixed-rate load, sent on schedule whether or not the tool keeps up. Response time counts from the planned moment.
# usage: load.py <tool> <views per second> <seconds> <run id> [file for confirmed view numbers]
import http.client,json,sys,threading,time,collections,urllib.parse,os
tool,rate,secs,run=sys.argv[1],float(sys.argv[2]),float(sys.argv[3]),int(sys.argv[4]); out=sys.argv[5] if len(sys.argv)>5 else None
W=json.load(open(os.path.expanduser("~/b/t/ids.json"))); N=int(rate*secs); GRACE=5; res=collections.Counter(); lat=[]; ok=[]; L=threading.Lock(); it=iter(range(N))
UA="Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/145.0.0.0 Safari/537.36"; PORT={"plausible":8000,"umami":3000,"matomo":8080}[tool]
s=time.time()+.5; end=s+secs+GRACE
def w():
    c=http.client.HTTPConnection("127.0.0.1",PORT,timeout=30); used=time.time()
    while True:
        with L: n=next(it,None)
        if n is None: return
        t=s+n/rate; d=t-time.time()
        if d>0: time.sleep(d)
        if time.time()>end:
            with L: res["not sent"]+=1
            continue
        v=n//3; p=f"/n/{run}-{n}" if out else f"/p{n%50}"; u="http://site.test"+p
        h={"User-Agent":UA,"X-Forwarded-For":f"{60+run%120}.{v//62500%250}.{v//250%250}.{v%250+1}","Content-Type":"application/json"}
        if tool=="plausible": r=("/api/event",json.dumps(dict(name="pageview",url=u,domain="site.test")))
        elif tool=="umami": r=("/api/send",json.dumps(dict(type="event",payload=dict(website=W["um"],hostname="site.test",url=p,title="x",language="en",screen="1280x720",referrer=""))))
        else: r=("/matomo.php?"+urllib.parse.urlencode(dict(idsite=1,rec=1,url=u,action_name="x",rand=n)),"")
        if time.time()-used>2: c.close()  # do not reuse a connection the server may be closing
        try: c.request("POST",r[0],r[1],h); q=c.getresponse(); q.read(); k=str(q.status) if not q.getheader("x-plausible-dropped") else "dropped"
        except Exception as e: k=type(e).__name__; c.close()
        used=time.time()
        with L:
            res[k]+=1
            if k[0]=="2": lat.append(time.time()-t); ok.append(n)
T=[threading.Thread(target=w) for _ in range(64)]; [x.start() for x in T]; [x.join() for x in T]; e=time.time()-s; lat.sort()
if out: json.dump(ok,open(out,"w"))
q=lambda f:round(lat[min(len(lat)-1,int(len(lat)*f))]*1000,1) if lat else None
print(json.dumps(dict(tool=tool,rate=rate,seconds=secs,planned=N,confirmed=len(ok),answers=res,per_second=round(len(ok)/max(e,secs),1),p50_ms=q(.5),p95_ms=q(.95),p99_ms=q(.99))))
