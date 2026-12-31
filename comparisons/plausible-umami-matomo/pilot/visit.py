import asyncio,sys,json,collections
from playwright.async_api import async_playwright
N=int(sys.argv[1]); net=sys.argv[2]
UA=["Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/145.0.0.0 Safari/537.36","Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/145.0.0.0 Safari/537.36","Mozilla/5.0 (Linux; Android 10; K) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/145.0.0.0 Mobile Safari/537.36"]
REF=[None,"https://www.google.com/","https://news.ycombinator.com/","utm"]
cnt=collections.Counter(); hits=collections.Counter()
async def one(b,i,sem):
    async with sem:
        ip=f"{net}.{i//250}.{i%250+1}"; ctx=await b.new_context(user_agent=UA[i%3])
        async def add(rt): await rt.continue_(headers={**await rt.request.all_headers(),"x-forwarded-for":ip})
        import re
        await ctx.route(re.compile(r"/api/event|/api/send|matomo\.php"),add)
        pg=await ctx.new_page()
        def rs(r):
            u=r.url
            if r.request.method in("POST","GET"):
                for k,s in(("plausible",":8000/api/event"),("umami",":3000/api/send"),("matomo","matomo.php")):
                    if s in u: hits[f"{k} {r.request.method} {r.status}"+(" DROPPED" if r.headers.get("x-plausible-dropped") else "")]+=1
        pg.on("response",rs)
        ref=REF[i%4]
        for k in range(1+i%4):
            path=["/","/a","/b","/c"][k]; kw={}
            if k==0 and ref=="utm": path+="?utm_source=newsletter&utm_medium=email"
            elif k==0 and ref: kw["referer"]=ref
            elif k>0: kw["referer"]="http://site.test:9000/"
            await pg.goto("http://site.test:9000"+path,**kw); cnt["weergaven"]+=1; await pg.wait_for_timeout(900)
        if i%5==0:
            await pg.evaluate("()=>{plausible(\"Signup\");umami.track(\"Signup\");_paq.push([\"trackEvent\",\"Form\",\"Signup\"])}"); cnt["aanmeldingen"]+=1; await pg.wait_for_timeout(900)
        cnt["bezoekers"]+=1; cnt["bron "+str(ref)]+=1; cnt["ck "+",".join(sorted(c["name"].split(".")[0] for c in await ctx.cookies()))]+=1
        await ctx.close()
async def main():
    async with async_playwright() as p:
        b=await p.chromium.launch(args=["--host-resolver-rules=MAP site.test 127.0.0.1","--disable-blink-features=AutomationControlled"])
        sem=asyncio.Semaphore(8); await asyncio.gather(*[one(b,i,sem) for i in range(N)]); await b.close()
    print(json.dumps({"draaiboek":cnt,"antwoorden":hits},indent=1))
asyncio.run(main())
