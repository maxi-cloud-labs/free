#!/bin/sh

. "$(dirname "$0")/../../modules-install-helper.sh"

cd /home/ai/build
WGET https://github.com/live-codes/livecodes/releases/download/v49/livecodes-v49.tar.gz
mkdir /usr/local/modules/livecodes
tar -xpf livecodes-v49.tar.gz -C /usr/local/modules/livecodes --strip-components=1

# The sandbox of the code (result and compiler iframes) on an origin of the cloud, not https://live-codes.github.io:
# livecodessandbox.<domain> (ServerAlias of the json, same vhost and folder). Still another origin for the code, but same site:
# the maxi cookie goes with its requests, and Chrome's Local Network Access doesn't block a public origin reaching the Pi.
# The two pages of live-codes/livecodes-sandbox dist/v9 (MIT), v9 for LiveCodes v49
S=/usr/local/modules/livecodes/sandbox/v9
mkdir -p $S
cat > $S/index.html << 'EOF'
<!doctype html>
<html>
  <head>
    <script id="message-script" data-env="development">
      window.addEventListener('message', function (event) {
        var html = event.data.result || event.data.html;
        if (html) {
          document.open();
          document.write(html);
          document.close();
        }
      });
    </script>
  </head>
  <body></body>
</html>
EOF
cat > $S/compiler.html << 'EOF'
<!doctype html>
<html lang="en">
  <head>
    <meta charset="UTF-8" />
    <meta name="viewport" content="width=device-width, initial-scale=1.0" />
    <title>LiveCodes Compiler Sandbox</title>
    <script id="message-script" data-env="development">
      window.addEventListener('message', function (event) {
        if (event.data.type === 'init' && event.data.scriptUrl) {
          var script = document.createElement('script');
          script.src = event.data.scriptUrl;
          script.onload = function () {
            initCompiler(event.data);
          };
          document.head.appendChild(script);
        }
      });
    </script>
  </head>
  <body></body>
</html>
EOF
# The sandbox URL of the app: livecodessandbox + the domain of the page (an IP: the page's origin, no other name there)
F=$(grep -l '"https://live-codes.github.io/livecodes-sandbox/dist"' /usr/local/modules/livecodes/livecodes/app.*.js)
sed -i 's|"https://live-codes.github.io/livecodes-sandbox/dist"|(/^[0-9.]+$/.test(location.hostname)?location.origin:location.protocol+"//livecodessandbox"+location.host.slice(location.host.indexOf(".")))+"/sandbox"|' $F
grep -q '"//livecodessandbox"' $F || exit 1
grep -q '"v9"' $F || exit 1
