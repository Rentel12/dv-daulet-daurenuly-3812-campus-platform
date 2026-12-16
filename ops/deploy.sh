#!/bin/bash
set -euo pipefail
[[ $# == 4 ]] || { echo "Usage: $0 secret-name bucket ECR-image:tag SHA" >&2; exit 2; }
cd "$(dirname "$0")/.."
export AWS_DEFAULT_REGION=us-east-1 KUBECONFIG=/etc/rancher/k3s/k3s.yaml
umask 077
d=$(mktemp -d /run/repairs.XXXXXX)
trap 'rm -rf "$d"' EXIT

aws secretsmanager describe-secret --secret-id "$1" > "$d/meta"
if ! jq -e '.VersionIdsToStages | length > 0' < "$d/meta" >/dev/null; then
 python3 -c 'import secrets,json;print(json.dumps({k:"Aa7!"+secrets.token_hex(24) for k in ["admin","rw","ro","key","grafana"]}))' > "$d/json"
 aws secretsmanager put-secret-value --secret-id "$1" --secret-string "file://$d/json" >/dev/null
fi
aws secretsmanager get-secret-value --secret-id "$1" --query SecretString --output text > "$d/json"
for key in rw ro admin key grafana; do
 jq -erj --arg k "$key" '.[$k]' "$d/json" > "$d/$key"
 v=$(cat "$d/$key")
 [[ $v =~ ^[A-Za-z0-9!_@.-]{15,}$ && $v =~ [A-Z] && $v =~ [a-z] && $v =~ [0-9] && $v =~ [!_@.-] ]] || exit 3
done
[[ $(wc -c < "$d/key") -ge 32 ]]
kubectl create ns dv-daulet-daurenuly-3812-repairs --dry-run=client -o yaml | kubectl apply -f -
k(){ kubectl -n dv-daulet-daurenuly-3812-repairs "$@"; }
sync_secret(){ k create secret generic "$@" --dry-run=client -o yaml | k apply -f -; }
sync_secret dv-daulet-daurenuly-3812-db-admin --from-file="$d/admin"
sync_secret dv-daulet-daurenuly-3812-app-keys --from-file="$d/rw" --from-file="$d/key"
sync_secret dv-daulet-daurenuly-3812-reporting --from-file="$d/ro"
printf admin > "$d/user"
sync_secret dv-daulet-daurenuly-3812-grafana-admin --from-file="$d/user" --from-file="$d/grafana"
k apply -f k8s/database.yaml
k rollout status sts/dv-daulet-daurenuly-3812-pg --timeout=300s
{
 printf "\\\\set rw %s\n\\\\set ro %s\n" "$(cat "$d/rw")" "$(cat "$d/ro")"
 cat app/sql/postgres_roles.sql
} | k exec -i dv-daulet-daurenuly-3812-pg-0 -- psql -Xq -v ON_ERROR_STOP=1 -U admin -d campus
aws ecr get-login-password > "$d/token"
k3s ctr images pull --user "AWS:$(cat "$d/token")" "$3" >/dev/null
sed -e "s|IMAGE_VALUE|$3|" -e "s/BUCKET_VALUE/$2/" -e "s/SHA_VALUE/$4/" k8s/app.yaml | k apply -f -
k rollout restart deployment/dv-daulet-daurenuly-3812-repairs
k rollout status deployment/dv-daulet-daurenuly-3812-repairs --timeout=300s
install -m 750 ops/backup.sh /usr/local/bin/repairs-backup
printf 'CRON_TZ=UTC\nPATH=/usr/local/bin:/usr/bin:/bin\n19 5 * * * root /usr/local/bin/repairs-backup %s >> /var/log/repairs-backup.log 2>&1\n' "$2" >/etc/cron.d/repairs
chmod 644 /etc/cron.d/repairs
