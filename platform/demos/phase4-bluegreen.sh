#!/usr/bin/env bash
# Phase 4: switch live traffic blue -> green -> blue while requests keep flowing.
cd "$(dirname "$0")/.."
out=evidence/04-bluegreen; log=$out/requests.log; : > $log
switch() { kubectl -n store patch vs ui-live --type=json \
  -p="[{\"op\":\"replace\",\"path\":\"/spec/http/1/route/0/destination/subset\",\"value\":\"$1\"}]"
  echo "$(date +%T.%3N) --- live traffic now: $1 ---" >> $log; }
page() { curl -s -m 10 -H 'Accept: text/html' -w '\n%{http_code}' "$@" http://localhost:8080/catalog; }
line() { printf '%s %s' "$(tail -n1 <<<"$1")" "$(grep -om1 'theme-[a-z]*' <<<"$1")"; }
kubectl -n istio-ingress port-forward svc/istio-ingress 8080:80 >/dev/null 2>&1 & pf=$!; sleep 4
echo "preview with header x-preview: true -> $(line "$(page -H 'x-preview: true')")" | tee $out/preview.txt
echo "without the header               -> $(line "$(page)")" | tee -a $out/preview.txt
( while [ ! -e $out/.stop ]; do echo "$(date +%T.%3N) $(line "$(page)")" >> $log; sleep 0.2; done ) & loop=$!
sleep 10; switch green; sleep 15; switch blue; sleep 10
touch $out/.stop; wait $loop; rm $out/.stop; kill $pf
{ echo "requests by status and theme:"; grep -v -- --- $log | awk '{print $2, $3}' | sort | uniq -c; } | tee $out/summary.txt
