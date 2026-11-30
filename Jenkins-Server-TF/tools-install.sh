#!/bin/bash
set -euxo pipefail

###############################################################################
# LOGGING
###############################################################################

exec > >(tee /var/log/user-data.log | logger -t user-data -s 2>/dev/console) 2>&1

export DEBIAN_FRONTEND=noninteractive

echo "=================================================="
echo "Starting DevOps Server Bootstrap"
echo "=================================================="

###############################################################################
# SYSTEM UPDATE
###############################################################################

# Cleanup old Jenkins repo from previous bootstrap attempts
rm -f /etc/apt/sources.list.d/jenkins.list
rm -f /usr/share/keyrings/jenkins-keyring.gpg
rm -f /usr/share/keyrings/jenkins-keyring.asc

apt-get update -y

apt-get install -y \
    curl \
    wget \
    unzip \
    git \
    gnupg \
    ca-certificates \
    software-properties-common \
    apt-transport-https \
    lsb-release \
    openjdk-21-jre

###############################################################################
# SONARQUBE KERNEL TUNING
###############################################################################

echo "Configuring kernel parameters for SonarQube..."

cat > /etc/sysctl.d/99-sonarqube.conf <<EOF
vm.max_map_count=524288
fs.file-max=131072
EOF

sysctl --system

cat > /etc/security/limits.d/99-sonarqube.conf <<EOF
* soft nofile 131072
* hard nofile 131072
* soft nproc 8192
* hard nproc 8192
EOF

###############################################################################
# JENKINS
###############################################################################

echo "Installing Jenkins..."

mkdir -p /etc/apt/keyrings

wget -O /etc/apt/keyrings/jenkins-keyring.asc \
https://pkg.jenkins.io/debian-stable/jenkins.io-2026.key

echo "deb [signed-by=/etc/apt/keyrings/jenkins-keyring.asc] \
https://pkg.jenkins.io/debian-stable binary/" \
> /etc/apt/sources.list.d/jenkins.list

apt-get update -y

apt-get install -y fontconfig openjdk-21-jre

apt-get install -y jenkins

systemctl daemon-reload
systemctl enable jenkins
systemctl start jenkins

###############################################################################
# DOCKER
###############################################################################

echo "Installing Docker..."

apt-get install -y docker.io

systemctl daemon-reload
systemctl enable docker
systemctl start docker

usermod -aG docker ubuntu
usermod -aG docker jenkins

systemctl restart docker

###############################################################################
# RESTART JENKINS AFTER GROUP CHANGES
###############################################################################

systemctl restart jenkins

###############################################################################
# SONARQUBE
###############################################################################

echo "Deploying SonarQube..."

docker rm -f sonarqube || true

docker pull sonarqube:community

docker run -d \
  --name sonarqube \
  --restart always \
  -p 9000:9000 \
  sonarqube:community

###############################################################################
# TERRAFORM
###############################################################################

echo "Installing Terraform..."

wget -O- https://apt.releases.hashicorp.com/gpg \
| gpg --dearmor \
-o /usr/share/keyrings/hashicorp-archive-keyring.gpg

echo "deb [signed-by=/usr/share/keyrings/hashicorp-archive-keyring.gpg] \
https://apt.releases.hashicorp.com $(lsb_release -cs) main" \
> /etc/apt/sources.list.d/hashicorp.list

apt-get update -y

apt-get install -y terraform

###############################################################################
# KUBECTL
###############################################################################

echo "Installing kubectl..."

KUBECTL_VERSION=$(curl -L -s https://dl.k8s.io/release/stable.txt)

curl -LO "https://dl.k8s.io/release/${KUBECTL_VERSION}/bin/linux/amd64/kubectl"

curl -LO "https://dl.k8s.io/release/${KUBECTL_VERSION}/bin/linux/amd64/kubectl.sha256"

echo "$(cat kubectl.sha256) kubectl" | sha256sum --check

install -o root -g root -m 0755 kubectl /usr/local/bin/kubectl

rm -f kubectl kubectl.sha256

###############################################################################
# AWS CLI V2
###############################################################################

echo "Installing AWS CLI v2..."

curl -sSL \
"https://awscli.amazonaws.com/awscli-exe-linux-x86_64.zip" \
-o awscliv2.zip

unzip -q awscliv2.zip

./aws/install

rm -rf aws awscliv2.zip

###############################################################################
# TRIVY
###############################################################################

echo "Installing Trivy..."

wget -qO - https://aquasecurity.github.io/trivy-repo/deb/public.key \
| gpg --dearmor \
-o /usr/share/keyrings/trivy.gpg

echo "deb [signed-by=/usr/share/keyrings/trivy.gpg] \
https://aquasecurity.github.io/trivy-repo/deb generic main" \
> /etc/apt/sources.list.d/trivy.list

apt-get update -y

apt-get install -y trivy

###############################################################################
# CLEANUP
###############################################################################

apt-get autoremove -y
apt-get clean

###############################################################################
# VALIDATION
###############################################################################

echo
echo "=================================================="
echo "Installed Software Versions"
echo "=================================================="

java -version || true
docker --version || true
terraform version || true
kubectl version --client || true
aws --version || true
trivy --version || true

echo
echo "=================================================="
echo "Jenkins Status"
echo "=================================================="

systemctl status jenkins --no-pager || true

echo
echo "=================================================="
echo "Docker Status"
echo "=================================================="

systemctl status docker --no-pager || true

echo
echo "=================================================="
echo "Running Containers"
echo "=================================================="

docker ps || true

echo
echo "=================================================="
echo "Jenkins Initial Password"
echo "=================================================="

sleep 30

cat /var/lib/jenkins/secrets/initialAdminPassword || true

echo
echo "=================================================="
echo "Bootstrap Completed Successfully"
echo "=================================================="