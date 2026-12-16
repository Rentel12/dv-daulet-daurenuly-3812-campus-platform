#!/bin/bash
set -euo pipefail
[[ $# == 1 && -n $1 ]] || { echo "Usage: $0 bucket" >&2; exit 2; }
export AWS_DEFAULT_REGION=us-east-1
file=$(mktemp)
trap 'rm -f "$file"' EXIT
kubectl -n dv-daulet-daurenuly-3812-repairs exec dv-daulet-daurenuly-3812-pg-0 -- pg_dump -U admin -d campus -Fc > "$file"
kubectl -n dv-daulet-daurenuly-3812-repairs exec -i dv-daulet-daurenuly-3812-pg-0 -- pg_restore -l < "$file" >/dev/null
aws s3 cp "$file" "s3://$1/backups/$(date -u +%FT%H%M%SZ).dump" --sse AES256
