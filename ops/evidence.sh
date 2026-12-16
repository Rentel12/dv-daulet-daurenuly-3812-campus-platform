#!/bin/bash
# Only for disposable verification stacks. Runs through SSM as root.
set -euo pipefail
[[ ${1:-} =~ ^dv-daulet-daurenuly-3812-[0-9]+-[0-9]+- ]] || exit 2
export AWS_DEFAULT_REGION=us-east-1 PATH=/usr/local/bin:/usr/bin:/bin
P=dv-daulet-daurenuly-3812
N=$P-repairs
k(){ kubectl -n "$N" "$@"; }
d=$(mktemp -d /run/check.XXXXXX)
trap 'k scale deployment "$P-exporter" --replicas=1 >/dev/null || true; rm -rf "$d"' EXIT
k get nodes
k get deploy,sts,hpa
# Observe HTTP throughout a configuration rollout and reversal.
(
 for i in {1..110}; do
   if curl -fsS --max-time 3 http://localhost/readyz >/dev/null; then echo OK; else echo FAIL; fi
   sleep .5
 done
) > "$d/requests" &
probe=$!
k set env deployment/"$N" APP_VERSION=rollout-test
k rollout status deployment/"$N" --timeout=120s
k rollout undo deployment/"$N"
k rollout status deployment/"$N" --timeout=120s
wait "$probe"
sort "$d/requests" | uniq -c
# Rotate rw only. Never print the password or the JSON payload.
aws secretsmanager get-secret-value --secret-id "$1" --query SecretString --output text > "$d/profile"
python3 - "$d/profile" <<'PY'
import json,sys,secrets
p=sys.argv[1]
with open(p) as f: config=json.load(f)
config['rw']='Aa7!'+secrets.token_hex(24)
with open(p,'w') as f: json.dump(config,f)
PY
aws secretsmanager put-secret-value --secret-id "$1" --secret-string "file://$d/profile" >/dev/null
bash ops/deploy.sh "$@"
curl -fsS --retry 5 -H 'X-Request-ID: dorm-demo-3812' http://localhost/info
echo
curl -fsS http://localhost/readyz
echo
# Use the in-cluster API proxy. No dashboard is exposed.
prom(){ k get --raw "/api/v1/namespaces/$N/services/http:prometheus-operated:9090/proxy/api/v1/$1"; }
prom alerts | jq -c '[.data.alerts[]|select(.labels.alertname=="PostgresUnavailable")|.state]' || echo "Prometheus proxy unavailable"
k scale deployment "$P-exporter" --replicas=0
# Bounded traffic on the local node. Avoid external load generators.
for i in 1 2 3; do
 timeout 105 bash -c 'while curl -fsS --max-time 2 http://localhost/info >/dev/null; do sleep .02; done' &
done
for i in {1..9}; do
 sleep 15
 k get hpa --no-headers
 prom alerts | jq -c '[.data.alerts[]|select(.labels.alertname=="PostgresUnavailable")|.state]' || true
done
k scale deployment "$P-exporter" --replicas=1
k rollout status deployment/"$P-exporter" --timeout=120s
query=$(jq -nr --arg q "{namespace=\"$N\",container=\"web\"} | json | request_id=\"dorm-demo-3812\"" '$q|@uri')
k get --raw "/api/v1/namespaces/$N/services/http:$P-loki:3100/proxy/loki/api/v1/query_range?since=20m&limit=2&query=$query" | jq -c '[.data.result[].values[][1]|fromjson|{request_id,method,status,duration_ms}]' || echo "Loki query unavailable"
k get pods --no-headers | awk '{print $3}' | sort | uniq -c
