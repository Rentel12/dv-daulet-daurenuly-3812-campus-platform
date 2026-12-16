#!/bin/bash
set -euo pipefail
dnf install -y git jq cronie
systemctl enable --now amazon-ssm-agent crond
curl -fsSL https://get.k3s.io -o /root/install.sh
INSTALL_K3S_EXEC="server --secrets-encryption" sh /root/install.sh
curl -fsSL https://get.helm.sh/helm-v3.17.3-linux-amd64.tar.gz | tar -xz -C /tmp
install /tmp/linux-amd64/helm /usr/local/bin/
kubectl wait --for=condition=Ready node --all --timeout=180s
