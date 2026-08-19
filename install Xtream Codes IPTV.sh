#!/bin/bash

# ======================================================
# Xtream Codes / IPTV Auto Setup & Autostart Script
# Ubuntu 18.04/20.04 LTS
# Author: Tariqul Hasan
# ======================================================

# Check if script is run as root
if [ "$EUID" -ne 0 ]; then
  echo "Error: Please run this script as root user."
  exit 1
fi

echo "--------------------------------------------------"
echo "Starting System Update and Dependency Setup..."
echo "--------------------------------------------------"

# Update system packages
apt update && apt upgrade -y

# Install common dependencies
apt install -y curl wget git unzip python3 python3-pip nginx

echo "--------------------------------------------------"
echo "Configuring Installation Directories..."
echo "--------------------------------------------------"

# Create installation directory
INSTALL_DIR="/opt/xtream_panel"
mkdir -p $INSTALL_DIR

# Example background script file
cat << 'EOF' > $INSTALL_DIR/run_service.sh
#!/bin/bash
while true; do
  # Your IPTV / Panel execution command goes here
  # Example: python3 /opt/xtream_panel/main.py
  echo "Service is running..."
  sleep 60
done
EOF

chmod +x $INSTALL_DIR/run_service.sh

echo "--------------------------------------------------"
echo "Creating Systemd Service for Auto-Run on Boot..."
echo "--------------------------------------------------"

# Create systemd unit file
SERVICE_FILE="/etc/systemd/system/xtream_panel.service"

cat << EOF > $SERVICE_FILE
[Unit]
Description=Xtream IPTV Panel Service
After=network.target

[Service]
Type=simple
User=root
WorkingDirectory=$INSTALL_DIR
ExecStart=$INSTALL_DIR/run_service.sh
Restart=always
RestartSec=5

[Install]
WantedBy=multi-user.target
EOF

# Reload systemd and enable service on boot
systemctl daemon-reload
systemctl enable xtream_panel.service
systemctl start xtream_panel.service

echo "--------------------------------------------------"
echo "Setup Complete!"
echo "Status of xtream_panel service:"
echo "--------------------------------------------------"
systemctl status xtream_panel.service --no-pager