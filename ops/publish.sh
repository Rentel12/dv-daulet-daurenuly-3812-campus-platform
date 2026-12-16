#!/bin/bash
set -euo pipefail
: "${REGISTRY:?}" "${NODE:?}" "${BUCKET:?}" "${SECRET_NAME:?}" "${GITHUB_SHA:?}"
tag=$GITHUB_SHA
if [[ $GITHUB_REF == refs/tags/* ]]; then
 tag=$GITHUB_REF_NAME
 [[ $tag =~ ^v[0-9]+\.[0-9]+\.[0-9]+$ ]] || exit 2
fi
aws ecr get-login-password | docker login --username AWS --password-stdin "${REGISTRY%%/*}"
if ! aws ecr describe-images --repository-name "${REGISTRY#*/}" --image-ids imageTag="$GITHUB_SHA" >/dev/null 2>&1; then
 docker tag "repairs:$GITHUB_SHA" "$REGISTRY:$GITHUB_SHA"
 docker push "$REGISTRY:$GITHUB_SHA"
fi
if [[ $tag != "$GITHUB_SHA" ]]; then
 docker pull "$REGISTRY:$GITHUB_SHA"
 docker tag "$REGISTRY:$GITHUB_SHA" "$REGISTRY:$tag"
 docker push "$REGISTRY:$tag"
fi
git archive --format=tar.gz HEAD ops app/sql k8s monitoring > /tmp/platform.tgz
hash=$(sha256sum /tmp/platform.tgz | cut -d' ' -f1)
aws s3 cp /tmp/platform.tgz "s3://$BUCKET/deploy/$GITHUB_SHA.tgz"
cmd="set -eu
export PATH=/usr/local/bin:/usr/bin:/bin
cloud-init status --wait
mkdir -p /opt/repairs/$GITHUB_SHA
cd /opt/repairs/$GITHUB_SHA
aws s3 cp s3://$BUCKET/deploy/$GITHUB_SHA.tgz platform.tgz
echo '$hash  platform.tgz' | sha256sum -c -
tar -xzf platform.tgz
bash ops/deploy.sh $SECRET_NAME $BUCKET $REGISTRY:$tag $GITHUB_SHA
bash ops/monitor.sh"
id=$(aws ssm send-command --instance-ids "$NODE" --document-name AWS-RunShellScript --parameters "$(jq -n --arg c "$cmd" '{commands:[$c]}')" --query Command.CommandId --output text)
for i in {1..100}; do
 sleep 15
 state=$(aws ssm get-command-invocation --command-id "$id" --instance-id "$NODE" --query Status --output text)
 echo "$id $state"
 case "$state" in Success) exit 0;; Pending|InProgress|Delayed) continue;; *)
  aws ssm get-command-invocation --command-id "$id" --instance-id "$NODE" --query StandardErrorContent --output text | grep -Ei 'error|timeout|denied|not found|failed|unavailable' | grep -Eiv 'password|secret|token|credential|key' | tail -n 8
  exit 1;; esac
done
exit 1
