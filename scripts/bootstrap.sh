#!/bin/bash
set -e
cd "$(dirname "$0")/.."

echo "[+] Starting Homelab Infrastructure Bootstrap..."

# 1. Ansible
if ! command -v ansible &> /dev/null; then
    echo "[+] Installing Ansible..."
    sudo apt update && sudo apt install -y ansible
fi

# 2. Docker
if ! command -v docker &> /dev/null; then
    echo "[+] Installing Docker..."
    sudo apt update && sudo apt install -y docker.io docker-compose-v2
    sudo usermod -aG docker "$USER"
fi

# 3. Ansible collections
echo "[+] Installing Ansible collections..."
ansible-galaxy collection install -r requirements.yml

# 4. Run the playbook (needs passwordless sudo, see README)
echo "[+] Executing Ansible deployment playbook..."
ansible-playbook -i inventory.ini site.yml

echo "[+] Homelab bootstrap complete!"
