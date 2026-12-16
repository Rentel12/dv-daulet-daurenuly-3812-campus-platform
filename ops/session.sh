#!/bin/bash
set -euo pipefail
umask 077
export AWS_SHARED_CREDENTIALS_FILE="$RUNNER_TEMP/aws-session"
trap 'rm -f "$AWS_SHARED_CREDENTIALS_FILE"' EXIT
printf '%s\n' "$LAB_PROFILE" | tr -d '\r' > "$AWS_SHARED_CREDENTIALS_FILE"
unset LAB_PROFILE
grep -qi '^aws_session_token' "$AWS_SHARED_CREDENTIALS_FILE"
arn=$(aws sts get-caller-identity --query Arn --output text)
[[ $arn == *:assumed-role/voclabs/* || $arn == *:assumed-role/LabRole/* ]] || { echo "Unexpected role. Stopping."; exit 1; }
