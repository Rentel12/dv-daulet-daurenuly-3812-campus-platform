#!/bin/bash
set -euo pipefail
[[ $# == 1 ]] || { echo "Usage: $0 http://host" >&2; exit 2; }
for endpoint in healthz readyz; do
 curl -fsS --max-time 8 "${1%/}/$endpoint"
 echo
done
