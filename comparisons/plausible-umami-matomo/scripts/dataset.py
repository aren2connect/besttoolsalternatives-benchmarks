# Same 1,000,000 views for every tool: 28 days up to yesterday, 50 pages, 4 sources, 3 views per visit. usage: dataset.py <tool> [views]
import http.client,json,sys,threading,time,os,datetime as D,urllib.parse,collections
tool=sys.argv[1]; N=int(sys.argv[2]) if len(sys.argv)>2 else 1_000_000; DAYS=28; H=os.path.expanduser("~/b/t/"); W=json.load(open(H+"ids.json")); PORT={"plausible":8000,"umami":3000,"matomo":8080}[tool]
UA=["Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/145.0.0.0 Safari/537.36","Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/145.0.0.0 Safari/537.36","Mozilla/5.0 (Linux; Android 10; K) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/145.0.0.0 Mobile Safari/537.36"]
REF=["","https://www.google.com/","https://news.ycombinator.com/","https://duckduckgo.com/"]
visits=[(v,min(3,N-3*v)) for v in range((N+2)//3)]; mid=D.datetime.combine(D.date.today(),D.time()).astimezone()
def info(v):  # day, second of the day, address, browser, source
    d=v%DAYS+1; sec=(v//DAYS*7)%79200+3600; sec-=300 if sec%3600>3500 else 0
    return d,mid.timestamp()-d*86400+sec,f"{60+v//62500}.{v//250%250}.{v%250+1}.7",UA[v%3],REF[v//DAYS%4]
page=lambda v,k:f"/p{(v//DAYS*3+k*7+v%DAYS)%50}"
res=collections.Counter(); L=threading.Lock()
def run(jobs,send,conc):
    it=iter(jobs)
    def w():
        c=http.client.HTTPConnection("127.0.0.1",PORT,timeout=300)
        while True:
            with L: j=next(it,None)
            if j is None: return
            send(c,j)
    T=[threading.Thread(target=w) for _ in range(conc)]; [x.start() for x in T]; [x.join() for x in T]
def post(c,path,body,h,n,left=20):
    try: c.request("POST",path,body,{"Content-Type":"application/json",**h}); q=c.getresponse(); t=q.read(); k=q.status
    except Exception as e: k=type(e).__name__; t=b""; c.close()
    if tool=="matomo" and k==500 and b'"tracked":0,' in t and left:  # nothing stored from this batch: send it again
        with L: res["batches sent again"]+=1
        time.sleep(1); return post(c,path,body,h,n,left-1)
    with L:
        if res[k]==0: print("first",k,t[:200],flush=True)
        res[k]+=n
a=time.time(); chunks=lambda x,n:[x[i:i+n] for i in range(0,len(x),n)]
if tool=="umami":
    def s(c,j): post(c,"/api/batch",json.dumps([dict(type="event",payload=dict(website=W["um"],hostname="site.test",url=page(v,k),title="x",language="en",screen="1280x720",referrer=i[4] if k==0 else "",ip=i[2],userAgent=i[3],timestamp=int(i[1])+20*k)) for v,m in j for i in [info(v)] for k in range(m)]),{"User-Agent":UA[0]},sum(m for _,m in j))
    run(chunks(visits,20),s,8)
elif tool=="matomo":
    tok=open(H+"ma.token").read().strip()
    def s(c,j): post(c,"/matomo.php",json.dumps(dict(token_auth=tok,requests=["?"+urllib.parse.urlencode(dict(idsite=1,rec=1,url="http://site.test"+page(v,k),action_name="x",urlref=i[4] if k==0 else "",cip=i[2],ua=i[3],cdt=int(i[1])+20*k,rand=k)) for v,m in j for i in [info(v)] for k in range(m)])),{},sum(m for _,m in j))
    run(chunks(visits,50),s,6)
else:  # Plausible has no date field: send per day, note the time window, shift the rows afterwards
    def s(c,j):
        v,m=j; i=info(v)
        for k in range(m): post(c,"/api/event",json.dumps(dict(name="pageview",url="http://site.test"+page(v,k),domain="site.test",referrer=i[4] if k==0 else "")),{"User-Agent":i[3],"X-Forwarded-For":i[2]},1)
    win=[]
    for d in range(1,DAYS+1):
        b=time.time(); run([j for j in visits if j[0]%DAYS+1==d],s,16); time.sleep(2.5); win.append((d,int(b),int(time.time()))); time.sleep(1.5)
    json.dump(win,open(H+"windows.json","w"))
print(json.dumps(dict(tool=tool,answers=res,seconds=round(time.time()-a))))
