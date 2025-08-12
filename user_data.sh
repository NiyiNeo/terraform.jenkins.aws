
#!/bin/bash
set -euxo pipefail

# Mirror all output to /var/log/user-data.log and the EC2 console log
exec > >(tee -a /var/log/user-data.log | logger -t user-data -s 2>/dev/console) 2>&1

export DEBIAN_FRONTEND=noninteractive

# Wait for network before apt/curl
for i in $(seq 1 20); do
  if ping -c1 -W1 8.8.8.8 >/dev/null 2>&1; then break; fi
  sleep 2
done

apt-get update
apt-get install -y apt-transport-https ca-certificates curl gnupg fontconfig openjdk-17-jre

install -m 0755 -d /etc/apt/keyrings
curl -fsSL https://pkg.jenkins.io/debian/jenkins.io-2023.key -o /etc/apt/keyrings/jenkins-keyring.asc
echo 'deb [signed-by=/etc/apt/keyrings/jenkins-keyring.asc] https://pkg.jenkins.io/debian binary/' > /etc/apt/sources.list.d/jenkins.list

apt-get update
apt-get install -y jenkins
systemctl enable --now jenkins

# Print the initial admin password 
for i in $(seq 1 60); do
  f=/var/lib/jenkins/secrets/initialAdminPassword
  if [ -s "$f" ]; then
    P=$(cat "$f")
    echo "JENKINS_ADMIN_PASSWORD=$P"
    logger -t jenkins-setup "JENKINS_ADMIN_PASSWORD=$P"
    break
  fi
  sleep 5
done

