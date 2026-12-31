import sys,json
from playwright.sync_api import sync_playwright
t=sys.argv[1]; port={"plausible":9001,"umami":9002,"matomo":9003}[t]
with sync_playwright() as p:
    b=p.chromium.launch(args=["--host-resolver-rules=MAP site.test 127.0.0.1","--disable-blink-features=AutomationControlled"])
    c=b.new_context(user_agent="Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/145.0.0.0 Safari/537.36"); g=c.new_page(); s=c.new_cdp_session(g); s.send("Network.enable"); q={}
    s.on("Network.responseReceived",lambda e:q.setdefault(e["requestId"],{}).update(url=e["response"]["url"].split("?")[0],status=e["response"]["status"],encoding=e["response"]["headers"].get("content-encoding",e["response"]["headers"].get("Content-Encoding","none"))))
    s.on("Network.loadingFinished",lambda e:q.setdefault(e["requestId"],{}).update(bytes=e["encodedDataLength"]))
    g.goto(f"http://site.test:{port}/"); g.wait_for_timeout(3000)
    r=[x for x in q.values() if "site.test" not in x.get("url","site.test")]
    for x in r: x["body_uncompressed"]=len(c.request.get(x["url"]).body()) if ".js" in x["url"] else None
    print(json.dumps(dict(tool=t,requests=r,cookies=[dict(name=x["name"].split(".")[0],days=round((x["expires"]-__import__("time").time())/86400,2)) for x in c.cookies()],local_storage=g.evaluate("Object.keys(localStorage)"))))
