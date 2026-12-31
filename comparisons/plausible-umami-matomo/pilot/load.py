import http.client,json,sys,threading,time,collections,urllib.parse,statistics
tool,conc,secs=sys.argv[1],int(sys.argv[2]),float(sys.argv[3]); UAx=sys.argv[4] if len(sys.argv)>4 else None
W=json.load(open("/t/ids.json")); res=collections.Counter(); lat=[]; L=threading.Lock(); end=time.time()+secs; base=int(time.time())%200
UA="Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/145.0.0.0 Safari/537.36"
def w(t):
    port={"plausible":8000,"umami":3000,"matomo":8080}[tool]; c=http.client.HTTPConnection("127.0.0.1",port); n=0
    while time.time()<end and n<(5 if UAx else 10**9):
        v=n//3; h={"User-Agent":UAx or UA,"X-Forwarded-For":f"{85+t%4}.{base}.{t*8+v//250%8}.{v%250+1}","Content-Type":"application/json"}; u=f"http://site.test:9000/p{n%50}"
        if tool=="plausible": r=("POST","/api/event",json.dumps(dict(name="pageview",url=u,domain="site.test")))
        elif tool=="umami": r=("POST","/api/send",json.dumps(dict(type="event",payload=dict(website=W["um"],hostname="site.test",url=f"/p{n%50}",title="x",language="en",screen="1280x720",referrer=""))))
        else: r=("POST","/matomo.php?"+urllib.parse.urlencode(dict(idsite=1,rec=1,url=u,action_name="x",rand=n)),"")
        a=time.time()
        try: c.request(r[0],r[1],r[2],h); q=c.getresponse(); q.read(); k=str(q.status)+(" DROPPED" if q.getheader("x-plausible-dropped") else "")
        except Exception as e: k=type(e).__name__; c.close()
        with L: res[k]+=1; lat.append(time.time()-a)
        n+=1
s=time.time(); T=[threading.Thread(target=w,args=(i,)) for i in range(conc)]; [x.start() for x in T]; [x.join() for x in T]; d=time.time()-s; lat.sort()
print(tool,dict(res),f"{len(lat)/d:.0f}/s p50 {lat[len(lat)//2]*1000:.0f} ms p99 {lat[int(len(lat)*.99)]*1000:.0f} ms",flush=True)
