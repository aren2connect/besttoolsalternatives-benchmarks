import http.server,json,os
W=json.load(open("/t/ids.json"))
T="""<!doctype html><html><head><title>%s</title>
<script async src="http://localhost:8000/js/"""+W["pl"]+"""\"></script><script>window.plausible=window.plausible||function(){(plausible.q=plausible.q||[]).push(arguments)},plausible.init=plausible.init||function(i){plausible.o=i||{}};plausible.init()</script>
<script defer src="http://localhost:3000/script.js" data-website-id=\""""+W["um"]+"""\"></script>
<script>var _paq=window._paq=window._paq||[];_paq.push(["trackPageView"]);_paq.push(["enableLinkTracking"]);(function(){var u="//localhost:8080/";_paq.push(["setTrackerUrl",u+"matomo.php"]);_paq.push(["setSiteId","1"]);var d=document,g=d.createElement("script"),s=d.getElementsByTagName("script")[0];g.async=true;g.src=u+"matomo.js";s.parentNode.insertBefore(g,s);})();</script>
</head><body><h1>%s</h1></body></html>"""
class H(http.server.BaseHTTPRequestHandler):
    def do_GET(s):
        p=s.path.split("?")[0]; ok=p in("/","/a","/b","/c"); b=(T.replace("%s",p) if ok else "").encode()
        s.send_response(200 if ok else 404); s.send_header("Content-Type","text/html"); s.send_header("Content-Length",str(len(b))); s.end_headers(); s.wfile.write(b)
    def log_message(*a): pass
http.server.ThreadingHTTPServer(("",9000),H).serve_forever()
