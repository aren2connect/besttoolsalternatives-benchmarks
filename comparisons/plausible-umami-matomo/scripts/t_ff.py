import sys,time,json
from selenium import webdriver
t,m=sys.argv[1:]; port={"plausible":9001,"umami":9002,"matomo":9003}[t]
o=webdriver.FirefoxOptions(); o.add_argument("-headless"); o.set_preference("network.dns.localDomains","site.test"); o.set_preference("general.useragent.override","Mozilla/5.0 (Windows NT 10.0; Win64; x64; rv:140.0) Gecko/20100101 Firefox/140.0")
d=webdriver.Firefox(options=o); v=None
if m=="on": d.install_addon("/t/ubo.xpi",temporary=True); time.sleep(25)  # it downloads its default lists first
d.get(f"http://site.test:{port}/?nowd"); time.sleep(4)  # nowd: page hides the automation flag, which Plausible would ignore
r=d.execute_script("return performance.getEntriesByType('resource').map(e=>[e.name.split('?')[0],e.transferSize,e.responseStatus])")
d.set_script_timeout(30)  # controls: the hosted versions, which the default lists should block by domain name
g=d.execute_async_script("var c=arguments[0],u=['https://plausible.io/js/script.js','https://cloud.umami.is/script.js','https://cdn.matomo.cloud/matomo.js','https://example.com/'];Promise.all(u.map(x=>fetch(x,{mode:'no-cors'}).then(()=>[x,'loaded'],()=>[x,'blocked']))).then(c)")
print(json.dumps(dict(controls=g,firefox=d.capabilities["browserVersion"],webdriver=d.execute_script("return navigator.webdriver"),resources=r,defined=d.execute_script("return [typeof plausible,typeof umami,typeof Matomo]")))); d.quit()
