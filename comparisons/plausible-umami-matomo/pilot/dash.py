from playwright.sync_api import sync_playwright
pw=open("/t/pw.txt").read().strip()
with sync_playwright() as p:
    b=p.chromium.launch(); o=dict(viewport={"width":1280,"height":900},timezone_id="Europe/Amsterdam")
    c=b.new_context(storage_state="/t/pl.json",**o); g=c.new_page(); g.goto("http://localhost:8000/site.test?period=day"); g.wait_for_timeout(4000); g.screenshot(path="/t/d-pl.png")
    c=b.new_context(**o); g=c.new_page(); g.goto("http://localhost:3000/login"); g.fill("[name=username]","admin"); g.fill("[name=password]",pw); g.click("button[type=submit]"); g.wait_for_timeout(3000); g.goto("http://localhost:3000/websites/ddfedbcb-94a2-4b99-9f62-8d6f4143c82d"); g.wait_for_timeout(4000); g.screenshot(path="/t/d-um.png")
    c=b.new_context(**o); g=c.new_page(); g.goto("http://localhost:8080/"); g.locator("[name=form_login]").first.fill("admin"); g.locator("[name=form_password]").first.fill(pw); g.locator("[name=form_password]").first.press("Enter"); g.wait_for_timeout(5000); g.goto("http://localhost:8080/index.php?module=CoreHome&action=index&idSite=1&period=day&date=today"); g.wait_for_timeout(9000); g.screenshot(path="/t/d-ma.png")
