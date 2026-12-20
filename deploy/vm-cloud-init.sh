#!/bin/bash
# Azure VM bootstrap for Ubuntu 24.04. Passed as --custom-data and run once by cloud-init.
# Installs Docker Engine + Compose plugin and Azure CLI, and prepares /opt/banking.
# Output: /var/log/cloud-init-output.log
set -euxo pipefail

export DEBIAN_FRONTEND=noninteractive
APP_USER=azureuser

apt-get update -y
apt-get install -y ca-certificates curl gnupg jq

# Docker Engine from Docker's apt repository
install -m 0755 -d /etc/apt/keyrings
curl -fsSL https://download.docker.com/linux/ubuntu/gpg -o /etc/apt/keyrings/docker.asc
chmod a+r /etc/apt/keyrings/docker.asc
echo "deb [arch=$(dpkg --print-architecture) signed-by=/etc/apt/keyrings/docker.asc] \
https://download.docker.com/linux/ubuntu $(. /etc/os-release && echo "$VERSION_CODENAME") stable" \
  > /etc/apt/sources.list.d/docker.list
apt-get update -y
apt-get install -y docker-ce docker-ce-cli containerd.io docker-buildx-plugin docker-compose-plugin
systemctl enable --now docker
usermod -aG docker "$APP_USER"

# Azure CLI (deploy.sh uses it to log in to the container registry
# with the VM's managed identity)
curl -fsSL https://aka.ms/InstallAzureCLIDeb | bash

# Application directory
mkdir -p /opt/banking
chown "$APP_USER:$APP_USER" /opt/banking

echo "bootstrap finished" > /var/log/banking-bootstrap.done
