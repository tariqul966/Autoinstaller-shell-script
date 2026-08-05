#!/bin/bash

# ============================================================
# SmokePing Installer Script
# Ubuntu 20.04/22.04/24.04 LTS
# Author: Tariqul Hasan
# ============================================================

# Exit immediately if a command exits with a non-zero status
set -e

echo "=== Starting SmokePing Installation and Configuration ==="

# 1. Update package list and install SmokePing + dependencies
echo "[1/5] Updating packages and installing SmokePing..."
sudo apt update
sudo apt install -y smokeping fcgiwrap apache2

# 2. Enable required Apache modules for CGI execution
echo "[2/5] Configuring Apache modules..."
sudo a2enmod cgi fcgi reload

# 3. Configure SmokePing Targets (Targets file)
echo "[3/5] Setting up SmokePing targets..."
cat << 'EOF' | sudo tee /etc/smokeping/config.d/Targets
*** Targets ***

probe = FPing

menu = Top
title = Network Latency Grapher
remark = Welcome to the SmokePing latency monitoring system.

+ Local Network
menu = Local Hosts
title = Local Network Monitoring

++ LocalMachine
menu = Localhost
title = Localhost (127.0.0.1)
host = 127.0.0.1

+ PublicDNS
menu = Public DNS
title = Public DNS Servers

++ GoogleDNS
menu = Google DNS
title = Google Primary DNS (8.8.8.8)
host = 8.8.8.8

++ CloudflareDNS
menu = Cloudflare DNS
title = Cloudflare Primary DNS (1.1.1.1)
host = 1.1.1.1
EOF

# 4. Set permissions and fix potential Apache/SmokePing path issues
echo "[4/5] Adjusting directory permissions..."
sudo chown -R smokeping:www-data /var/lib/smokeping
sudo chmod -R 775 /var/lib/smokeping

# 5. Restart services
echo "[5/5] Restarting SmokePing and Apache services..."
sudo systemctl restart smokeping
sudo systemctl restart apache2
sudo systemctl enable smokeping
sudo systemctl enable apache2

# Get primary IP address of the server
SERVER_IP=$(hostname -I | awk '{print $1}')

echo "=========================================================="
echo " SmokePing installation completed successfully!"
echo " Access the web interface at: http://${SERVER_IP}/cgi-bin/smokeping.cgi"
echo "=========================================================="