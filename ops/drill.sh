#!/bin/bash
set -euo pipefail
source ops/session.sh
tf(){ terraform -chdir=infra "$@"; }
tf apply -input=false -auto-approve -no-color
tf plan -detailed-exitcode -no-color
NODE=$(tf output -raw node)
BUCKET=$(tf output -raw bucket)
REGISTRY=$(tf output -raw registry)
SECRET_NAME=$(tf output -raw secret)
URL=$(tf output -raw url)
export NODE BUCKET REGISTRY SECRET_NAME
for i in {1..40}; do
 status=$(aws ssm describe-instance-information --filters "Key=InstanceIds,Values=$NODE" --query 'InstanceInformationList[0].PingStatus' --output text)
 [[ $status == Online ]] && break
 sleep 10
done
[[ $status == Online ]]
bash ops/publish.sh
bash ops/healthcheck.sh "$URL"
tag=$GITHUB_SHA
if [[ $GITHUB_REF == refs/tags/* ]]; then tag=$GITHUB_REF_NAME; fi
digest(){ aws ecr describe-images --repository-name "${REGISTRY#*/}" --image-ids "imageTag=$1" --query 'imageDetails[0].imageDigest' --output text; }
sha_digest=$(digest "$GITHUB_SHA")
[[ $sha_digest == sha256:* && $(digest "$tag") == "$sha_digest" ]]
printf 'Verified ECR %s %s %s\n' "$GITHUB_SHA" "$tag" "$sha_digest"
curl -fsS "$URL/info" | jq -e --arg sha "$GITHUB_SHA" '.git_sha == $sha and .db_engine == "postgresql" and .storage_backend == "s3"'

if nc -zw4 "${URL#http://}" 5432; then echo "Unexpected public SQL"; exit 1; fi
echo "SQL unavailable from external runner"
cmd="set -eu
export PATH=/usr/local/bin:/usr/bin:/bin
cd /opt/repairs/$GITHUB_SHA
curl -fsS -H 'Content-Type: application/json' -d '{\"title\":\"Broken lamp\",\"description\":\"Laundry room\"}' http://localhost/api/items
bash ops/verify.sh http://localhost
bash ops/backup.sh $BUCKET
VERIFY_RECOVERY=1 bash ops/restore.sh $BUCKET drill
kubectl -n dv-daulet-daurenuly-3812-repairs get pods"
id=$(aws ssm send-command --instance-ids "$NODE" --document-name AWS-RunShellScript --parameters "$(jq -n --arg c "$cmd" '{commands:[$c]}')" --query Command.CommandId --output text)
aws ssm wait command-executed --command-id "$id" --instance-id "$NODE" || true
aws ssm get-command-invocation --command-id "$id" --instance-id "$NODE" --query '[Status,StandardOutputContent]' --output text
test "$(aws ssm get-command-invocation --command-id "$id" --instance-id "$NODE" --query Status --output text)" = Success
cmd="set -eu
cd /opt/repairs/$GITHUB_SHA
bash ops/evidence.sh $SECRET_NAME $BUCKET $REGISTRY:$tag $GITHUB_SHA"
id=$(aws ssm send-command --instance-ids "$NODE" --document-name AWS-RunShellScript --parameters "$(jq -n --arg c "$cmd" '{commands:[$c]}')" --query Command.CommandId --output text)
for i in {1..45}; do
  sleep 15
  state=$(aws ssm get-command-invocation --command-id "$id" --instance-id "$NODE" --query Status --output text)
  case "$state" in Pending|InProgress|Delayed) continue;; *) break;; esac
done
aws ssm get-command-invocation --command-id "$id" --instance-id "$NODE" --query StandardOutputContent --output text
test "$state" = Success
