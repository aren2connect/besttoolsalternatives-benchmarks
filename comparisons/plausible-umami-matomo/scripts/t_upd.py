# Matomo's own update button: log in, look for updates, update automatically, upgrade the database. Every step is timed.
import sys,json,time,re
from playwright.sync_api import sync_playwright
pw=open("/t/pw.txt").read().strip(); B="http://localhost:8080/index.php"; S=[]
with sync_playwright() as p:
    b=p.chromium.launch(); g=b.new_page(viewport={"width":1280,"height":900}); g.set_default_timeout(240000)
    def step(n):
        S.append([n,round(time.time()-a,1),g.title()[:60]]); g.screenshot(path=f"/t/upd{sys.argv[1]}-{len(S)}.png")
    a=time.time(); g.goto(B); g.locator("[name=form_login]").first.fill("admin"); g.locator("[name=form_password]").first.fill(pw); g.locator("[name=form_password]").first.press("Enter"); g.wait_for_timeout(5000); step("login")
    try:
        g.goto(B+"?module=CoreUpdater&action=newVersionAvailable"); g.wait_for_timeout(1500); step("update page")
        q=g.locator("#oneclickupdate, input[type=submit], button[type=submit]").first; a=time.time(); q.click(); g.wait_for_load_state("load"); g.wait_for_timeout(2000); step("after update button")
        for i in range(4):
            q=g.locator("input[type=submit]:visible, button[type=submit]:visible, a.btn:visible").first
            if g.locator("[name=form_login]").count() or "CoreHome" in g.url or not q.count(): break
            q.click(); g.wait_for_load_state("load"); g.wait_for_timeout(1500); step("next")
        print(json.dumps(dict(steps=S,end=re.sub(r"\?.*","",g.url))))
    except Exception as e:
        step("error"); print(json.dumps(dict(steps=S,error=str(e)[:200],text=g.inner_text("body")[:300])))
