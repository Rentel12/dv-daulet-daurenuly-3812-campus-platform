#!/bin/bash
set -euo pipefail
[[ $# == 2 && $2 == drill ]] || { echo "Usage: $0 bucket drill (replaces only the drill database)" >&2; exit 2; }
export AWS_DEFAULT_REGION=us-east-1
key=$(aws s3api list-objects-v2 --bucket "$1" --prefix backups/ --query 'sort_by(Contents,&LastModified)[-1].Key' --output text)
file=$(mktemp)
trap 'rm -f "$file"' EXIT
aws s3 cp "s3://$1/$key" "$file"
pg(){ kubectl -n dv-daulet-daurenuly-3812-repairs exec -i dv-daulet-daurenuly-3812-pg-0 -- "$@"; }
pg pg_restore -l < "$file" >/dev/null
restore_copy(){
  pg dropdb -U admin --if-exists drill
  pg createdb -U admin drill
  pg pg_restore --single-transaction -U admin -d drill < "$file"
}
query(){ pg psql -XAt -v ON_ERROR_STOP=1 -U admin -d drill -c "$1"; }
snapshot(){ query 'COPY (SELECT * FROM items ORDER BY id) TO STDOUT' | sha256sum; }
restore_copy
query 'SELECT count(*), max(id) FROM items'
if [[ ${VERIFY_RECOVERY:-0} == 1 ]]; then
  rows=$(query 'SELECT count(*) FROM items')
  (( rows > 0 )) || { echo "Expected seeded items" >&2; exit 1; }
  before=$(snapshot)
  query 'TRUNCATE TABLE items'
  [[ $(query 'SELECT count(*) FROM items') == 0 ]]
  restore_copy
  [[ $(snapshot) == "$before" ]]
  echo "Verified drill database: $rows -> 0 -> $rows, identical ordered rows"
fi
