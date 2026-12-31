from playwright.sync_api import sync_playwright
import re
pw=open("/t/pw.txt").read().strip()
with sync_playwright() as p:
    b=p.chromium.launch(); pg=b.new_page(viewport={"width":1280,"height":1000}); pg.goto("http://localhost:8080/index.php?action=firstWebsiteSetup")
    for step in range(12):
        pg.wait_for_timeout(1500); act=re.search(r"action=(\w+)",pg.url); act=act[1] if act else "welcome"
        pg.wait_for_load_state("networkidle")
        ins=[e.evaluate("e=>[e.type,e.name,e.name.includes(\"pass\")?\"(verborgen)\":e.value].join(\"|\")") for e in pg.query_selector_all("input:not([type=hidden]),select")]
        print("==",step,act,"|",pg.inner_text("h2").strip()[:60] if pg.query_selector("h2") else "", ins); pg.screenshot(path=f"/t/ma{step}.png",full_page=True)
        F={"login":"admin","password":pw,"password_bis":pw,"email":"test@example.com","siteName":"Testsite","url":"http://site.test:9000"}
        for k,v in F.items():
            e=pg.query_selector(f"input[name=\"{k}\"]")
            if e and act in("setupSuperUser","firstWebsiteSetup"): e.fill(v)
        tz=pg.query_selector("select[name=timezone]")
        if tz: tz.evaluate("e=>{e.value=\"Europe/Amsterdam\";e.dispatchEvent(new Event(\"change\",{bubbles:true}))}")
        for n in("subscribe_newsletter_piwikorg","subscribe_newsletter_professionalservices"):
            e=pg.query_selector(f"input[name={n}]")
            if e and e.is_checked(): e.evaluate("e=>e.click()")
        sc=pg.query_selector("select[name=schema]")
        if sc:
            print("schemas",sc.evaluate("e=>[...e.options].map(o=>o.value)")); sc.evaluate("e=>{e.value=[...e.options].map(o=>o.value).find(v=>/maria/i.test(v))||e.value;e.dispatchEvent(new Event(\"change\",{bubbles:true}))}")
        for c in pg.query_selector_all("code,pre"): print("CODE",c.inner_text()[:900])
        n=pg.query_selector("p.next-step a, .next-step a, a.btn:has-text(\"Next\")") or pg.query_selector("input[type=submit], button[type=submit]")
        if not n: print("klaar", pg.url); break
        n.evaluate("e=>e.click()"); pg.wait_for_timeout(5000)
        if "Login" in pg.url or "CoreHome" in pg.url: print("login",pg.url); break
