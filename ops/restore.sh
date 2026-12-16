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
pg dropdb -U admin --if-exists drill
pg createdb -U admin drill
pg pg_restore --single-transaction -U admin -d drill < "$file"
pg psql -U admin -d drill -c 'SELECT count(*), max(id) FROM items'
