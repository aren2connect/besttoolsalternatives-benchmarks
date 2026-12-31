# Opens the real dashboard in Chromium; time until the last data request has been answered (then 2 s silence). usage: dash.py <tool> <today|30d> <runs> [screenshot]
import sys,json,time
from playwright.sync_api import sync_playwright
tool,per,runs=sys.argv[1],sys.argv[2],int(sys.argv[3]); shot=sys.argv[4] if len(sys.argv)>4 else None
pw=open("/t/pw.txt").read().strip(); W=json.load(open("/t/ids.json")); o=dict(viewport={"width":1280,"height":1000},timezone_id="Europe/Amsterdam",locale="en-GB")
U=dict(plausible="http://localhost:8000/site.test?period="+("day" if per=="today" else "30d"),umami=f"http://localhost:3000/websites/{W['um']}?date="+("0day" if per=="today" else "30day"),
 matomo="http://localhost:8080/index.php?module=CoreHome&action=index&idSite=1&period="+{"today":"day&date=today","30d":"range&date=last30","month":"month&date=yesterday"}[per])[tool]
with sync_playwright() as p:
    b=p.chromium.launch(); 
    if tool=="plausible": st="/t/pl.json"
    else:
        c=b.new_context(**o); g=c.new_page()
        if tool=="umami": g.goto("http://localhost:3000/login"); g.fill("[name=username]","admin"); g.fill("[name=password]",pw); g.click("button[type=submit]"); g.wait_for_url("**/websites**|**/dashboard**|**/boards**") if False else g.wait_for_timeout(5000)
        else: g.goto("http://localhost:8080/"); g.locator("[name=form_login]").first.fill("admin"); g.locator("[name=form_password]").first.fill(pw); g.locator("[name=form_password]").first.press("Enter"); g.wait_for_timeout(5000)
        st=c.storage_state(); c.close()
    T=[]; bad=[]; txt=""
    for i in range(runs):
        c=b.new_context(storage_state=st,**o); g=c.new_page(); act=[0]; last=[time.time()]
        def e(d):
            def f(r):
                if r.resource_type in("eventsource","websocket"): return
                act[0]+=d; last[0]=time.time()
            return f
        g.on("request",e(1)); g.on("requestfinished",e(-1)); g.on("requestfailed",e(-1)); g.on("response",lambda r: bad.append([r.status,r.url[:120]]) if r.status>=400 else None)
        a=time.time(); g.goto(U,wait_until="commit",timeout=120000)
        while time.time()-a<180 and not(act[0]<=0 and time.time()-last[0]>2): g.wait_for_timeout(50)
        T.append(round(last[0]-a,2)); txt=g.inner_text("body")
        if shot and i==runs-1: g.screenshot(path=f"/t/{shot}-{tool}.png")
        c.close()
    print(json.dumps(dict(seconds=T,errors=bad[:4],chars=len(txt),url=g.url if False else U.split("?")[0])))
