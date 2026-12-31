# Test website. The port decides which tracker is on the page: 9001 Plausible, 9002 Umami, 9003 Matomo, 9004 Matomo without cookies, 9005 none.
import http.server,json,threading
W=json.load(open("/t/ids.json"))
def ma(extra): return """<script>var _paq=window._paq=window._paq||[];"""+extra+"""_paq.push(["trackPageView"]);_paq.push(["enableLinkTracking"]);(function(){var u="//localhost:8080/";_paq.push(["setTrackerUrl",u+"matomo.php"]);_paq.push(["setSiteId","1"]);var d=document,g=d.createElement("script"),s=d.getElementsByTagName("script")[0];g.async=true;g.src=u+"matomo.js";s.parentNode.insertBefore(g,s);})();</script>"""
TAG={9001:'<script async src="http://localhost:8000/js/'+W["pl"]+'"></script><script>window.plausible=window.plausible||function(){(plausible.q=plausible.q||[]).push(arguments)},plausible.init=plausible.init||function(i){plausible.o=i||{}};plausible.init()</script>',
 9002:'<script defer src="http://localhost:3000/script.js" data-website-id="'+W["um"]+'"></script>',9003:ma(""),9004:ma('_paq.push(["disableCookies"]);'),9005:""}
class H(http.server.BaseHTTPRequestHandler):
    protocol_version="HTTP/1.1"
    def do_GET(s):
        p=s.path.split("?")[0]; ok=len(p)<=2; nw="<script>Object.defineProperty(Navigator.prototype,\"webdriver\",{get:()=>false})</script>" if "nowd" in s.path else ""; b=("<!doctype html><html><head><title>Page %s</title>%s%s</head><body><h1>%s</h1></body></html>"%(p,nw,TAG[s.server.server_port],p) if ok else "").encode()
        s.send_response(200 if ok else 404); s.send_header("Content-Type","text/html"); s.send_header("Content-Length",str(len(b))); s.end_headers(); s.wfile.write(b)
    def log_message(*a): pass
for q in TAG: threading.Thread(target=http.server.ThreadingHTTPServer(("",q),H).serve_forever).start()
