# usage: setup.py [matomo]  (only Matomo)
import json,re,sys,urllib.request
from playwright.sync_api import sync_playwright
pw=open("/t/pw.txt").read().strip(); ids={}
def api(path,body,tok=None):
    r=urllib.request.Request("http://localhost:3000/api"+path,json.dumps(body).encode(),{"Content-Type":"application/json",**({"Authorization":"Bearer "+tok} if tok else {})})
    return json.load(urllib.request.urlopen(r))
ONLY=sys.argv[1:]==["matomo"]
if not ONLY:
    tok=api("/auth/login",dict(username="admin",password="umami"))["token"]
    ids["um"]=api("/websites",dict(name="Testsite",domain="site.test"),tok)["id"]
    try: api("/me/password",dict(currentPassword="umami",newPassword=pw),tok); print("umami password changed")
    except Exception as e: print("umami password",e)
with sync_playwright() as p:
    b=p.chromium.launch()
    if not ONLY:
        c=b.new_context(viewport={"width":1280,"height":900}); g=c.new_page()
        g.goto("http://localhost:8000/register"); g.wait_for_selector(".phx-connected")
        for k,v in {"name":"Test","email":"test@example.com","password":pw,"password_confirmation":pw}.items(): g.fill(f'[name="user[{k}]"]',v); g.wait_for_timeout(300)
        g.click("text=Create my account"); g.wait_for_timeout(4000)
        g.goto("http://localhost:8000/sites/new"); g.wait_for_timeout(1500); g.fill('[name="site[domain]"]',"site.test"); g.select_option('select[name="site[timezone]"]',"Europe/Amsterdam"); g.click("text=Install Plausible >> nth=-1"); g.wait_for_timeout(5000)
        t=g.content()+" ".join(e.evaluate("e=>e.value||e.innerText") for e in g.query_selector_all("textarea,pre,code"))
        ids["pl"]=re.search(r"js/(pa-[\w-]+\.js)",t)[1]; c.storage_state(path="/t/pl.json")
        json.dump(ids,open("/t/ids.json","w")); print(ids)
    g=b.new_page(viewport={"width":1280,"height":1000}); g.goto("http://localhost:8080/")
    for step in range(14):
      try:
        g.wait_for_timeout(1500); g.wait_for_load_state("networkidle"); a=re.search(r"action=(\w+)",g.url); a=a[1] if a else "welcome"; print("matomo step",step,a)
        if a in("setupSuperUser","firstWebsiteSetup"):
            for k,v in {"login":"admin","password":pw,"password_bis":pw,"email":"test@example.com","siteName":"Testsite","url":"http://site.test"}.items():
                e=g.query_selector(f'input[name="{k}"]')
                if e: e.fill(v)
        for q,m in(("timezone","Europe/Amsterdam"),("schema","Mariadb")):
            e=g.query_selector(f"select[name={q}]")
            if e: print(q,e.evaluate("(e,m)=>{e.value=[...e.options].map(o=>o.value).find(v=>v.toLowerCase()==m.toLowerCase())||e.value;e.dispatchEvent(new Event('change',{bubbles:true}));return e.value}",m))
        for n in("subscribe_newsletter_piwikorg","subscribe_newsletter_professionalservices"):
            e=g.query_selector(f"input[name={n}]")
            if e and e.is_checked(): e.evaluate("e=>e.click()")
        n=g.query_selector('p.next-step a, .next-step a, a.btn:has-text("Next")') or g.query_selector("input[type=submit], button[type=submit]")
        if not n: break
        n.evaluate("e=>e.click()"); g.wait_for_timeout(4000)
        if "Login" in g.url or "CoreHome" in g.url or "action=" not in g.url: break
      except Exception as e: print("again",str(e)[:80]); g.wait_for_timeout(3000)
    print("matomo end",g.url,g.title())
