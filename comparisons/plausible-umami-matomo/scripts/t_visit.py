# Real Chromium visits: 200 visitors, 3-7 pages each (1,000 views), 50 sign-ups, 4 known sources. Usage: visit.py <tool> <net> [visitors]
import asyncio,sys,json,collections,re,time
from playwright.async_api import async_playwright,TimeoutError as PT
tool,net=sys.argv[1:3]; N=int(sys.argv[3]) if len(sys.argv)>3 else 200
port={"plausible":9001,"umami":9002,"matomo":9003,"matomo-nocookie":9004}[tool]
END=re.compile({"plausible":r":8000/api/event","umami":r":3000/api/send","matomo":r"matomo\.php"}[tool.split("-")[0]])
UA=["Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/145.0.0.0 Safari/537.36","Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/145.0.0.0 Safari/537.36","Mozilla/5.0 (Linux; Android 10; K) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/145.0.0.0 Mobile Safari/537.36"]
REF=[None,"https://www.google.com/","https://news.ycombinator.com/","utm"]; PG="/abcdef"
cnt=collections.Counter(); hits=collections.Counter(); src=collections.Counter(); pages=collections.Counter()
async def one(b,i,sem):
    async with sem:
        ip=f"{net}.{i//250}.{i%250+1}"; c=await b.new_context(user_agent=UA[i%3])
        async def add(r): await r.continue_(headers={**await r.request.all_headers(),"x-forwarded-for":ip})
        await c.route(END,add); g=await c.new_page()
        g.on("response",lambda r: hits.update([f"{r.status}"+(" dropped" if r.headers.get("x-plausible-dropped") else "")]) if END.search(r.url) else None)
        ref=REF[i%4]
        for k in range(3+i%5):
            path="/" if k==0 else "/"+PG[k]; kw={"referer":f"http://site.test:{port}/"} if k else ({"referer":ref} if ref and ref!="utm" else {})
            if k==0 and ref=="utm": path+="?utm_source=newsletter&utm_medium=email"
            try:
                async with g.expect_response(END,timeout=20000): await g.goto(f"http://site.test:{port}"+path,**kw)
            except PT: cnt["no answer within 20 s"]+=1
            cnt["views"]+=1; pages[path.split("?")[0]]+=1; await g.wait_for_timeout(250)
        if (i//4)%4==0:
            async with g.expect_response(END,timeout=20000): await g.evaluate({"plausible":'()=>{plausible("Signup")}',"umami":'()=>{umami.track("Signup")}',"matomo":'()=>{_paq.push(["trackEvent","Form","Signup"])}'}[tool.split("-")[0]])
            cnt["signups"]+=1; await g.wait_for_timeout(250)
        cnt["visitors"]+=1; src[ref or "direct"]+=1
        for x in await c.cookies(): cnt["cookie "+x["name"].split(".")[0]]+=1
        await c.close()
async def main():
    a=time.time()
    async with async_playwright() as p:
        b=await p.chromium.launch(args=["--host-resolver-rules=MAP site.test 127.0.0.1","--disable-blink-features=AutomationControlled"]); s=asyncio.Semaphore(8)
        await asyncio.gather(*[one(b,i,s) for i in range(N)]); await b.close()
    print(json.dumps(dict(script=cnt,sources=src,pages=pages,responses=hits,seconds=round(time.time()-a))))
asyncio.run(main())
