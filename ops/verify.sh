#!/bin/bash
set -euo pipefail
[[ $# == 1 ]] || { echo "Usage: $0 http://node" >&2; exit 2; }
bash "$(dirname "$0")/healthcheck.sh" "$1"
k(){ kubectl -n dv-daulet-daurenuly-3812-repairs "$@"; }
k get deploy,sts,pvc,hpa,svc,ingress
sql(){ k exec dv-daulet-daurenuly-3812-pg-0 -- psql -X -U admin -d campus -v ON_ERROR_STOP=1 -c "$1"; }
sql 'SET ROLE app_ro; SELECT count(*) FROM items;'
deny(){
 if out=$(sql "BEGIN; SET ROLE $1; $2; ROLLBACK;" 2>&1); then
  echo "unexpected permission for $1"; exit 1
 fi
 grep -E 'permission denied|must be owner' <<< "$out"
}
deny app_ro "INSERT INTO items(title,description,created_at) VALUES ('test','test',now())"
deny app_rw "DROP TABLE items"
curl -fsS -H 'X-Request-ID: dorm-demo-3812' "$1/info"
k logs -l app=repairs --tail=100 | grep dorm-demo-3812
