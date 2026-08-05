#!/usr/bin/env bash

# ============================================================
# Mikrotik Log Server Installer Script
# Ubuntu 20.04/22.04/24/04 LTS
# Author: Tariqul Hasan
# ============================================================

set -euo pipefail

# Ensure script is run as root
if [ "$EUID" -ne 0 ]; then
  echo "Please run as root or using sudo."
  exit 1
fi

echo "=== Updating System Packages ==="
apt-get update && apt-get install -y curl wget unzip apt-transport-https software-properties-common gpg rsyslog

# --- 1. INSTALL & CONFIGURE GRAFANA ---
echo "=== Installing Grafana ==="
mkdir -p /etc/apt/keyrings
wget -q -O - https://apt.grafana.com/gpg.key | gpg --dearmor -o /etc/apt/keyrings/grafana.gpg
echo "deb [signed-by=/etc/apt/keyrings/grafana.gpg] https://apt.grafana.com stable main" | tee /etc/apt/sources.list.d/grafana.list

apt-get update
apt-get install -y grafana

systemctl daemon-reload
systemctl enable --now grafana-server

# --- 2. INSTALL LOKI & PROMTAIL ---
echo "=== Fetching Latest Loki & Promtail Releases ==="
LOKI_VERSION=$(curl -s https://api.github.com/repos/grafana/loki/releases/latest | grep -Po '"tag_name": "v\K[^"]*')

mkdir -p /tmp/loki-install && cd /tmp/loki-install

wget -q "https://github.com/grafana/loki/releases/download/v${LOKI_VERSION}/loki-linux-amd64.zip"
wget -q "https://github.com/grafana/loki/releases/download/v${LOKI_VERSION}/promtail-linux-amd64.zip"

unzip -q "*.zip"
mv loki-linux-amd64 /usr/local/bin/loki
mv promtail-linux-amd64 /usr/local/bin/promtail
chmod +x /usr/local/bin/loki /usr/local/bin/promtail
cd / && rm -rf /tmp/loki-install

# Create system user and directories
useradd --system --no-create-home --shell /bin/false loki || true
mkdir -p /etc/loki /tmp/loki /etc/promtail /var/log/promtail
chown -R loki:loki /etc/loki /tmp/loki

# --- 3. CONFIGURE LOKI ---
echo "=== Configuring Loki ==="
cat <<'EOF' > /etc/loki/loki-config.yml
auth_enabled: false

server:
  http_listen_port: 3100
  grpc_listen_port: 9096

common:
  instance_addr: 127.0.0.1
  path_prefix: /tmp/loki
  storage:
    filesystem:
      chunks_directory: /tmp/loki/chunks
      rules_directory: /tmp/loki/rules
  replication_factor: 1
  ring:
    kvstore:
      store: inmemory

schema_config:
  configs:
    - from: 2024-01-01
      store: tsdb
      object_store: filesystem
      schema: v13
      index:
        prefix: index_
        period: 24h

ruler:
  alertmanager_url: http://localhost:9093
EOF

chown loki:loki /etc/loki/loki-config.yml

# Loki Systemd Service
cat <<'EOF' > /etc/systemd/system/loki.service
[Unit]
Description=Loki service
After=network.target

[Service]
Type=simple
User=loki
ExecStart=/usr/local/bin/loki -config.file=/etc/loki/loki-config.yml
Restart=on-failure

[Install]
WantedBy=multi-user.target
EOF

# --- 4. CONFIGURE RSYSLOG FOR LOCAL & MIKROTIK LOGS ---
echo "=== Configuring Rsyslog (Including MikroTik UDP 514) ==="

# MikroTik UDP Listener configuration
cat <<'EOF' > /etc/rsyslog.d/mikrotik.conf
# UDP 514 listener for remote logs (MikroTik)
module(load="imudp")
input(type="imudp" port="514")

# Store MikroTik logs in a separate file
if $fromhost-ip != "127.0.0.1" then /var/log/mikrotik.log
& stop
EOF

# Standard local syslog configuration
cat <<'EOF' > /etc/rsyslog.d/50-default.conf
*.*;auth,authpriv.none          -/var/log/syslog
auth,authpriv.*                 /var/log/auth.log
EOF

# Create file and grant read permissions for Promtail
touch /var/log/mikrotik.log
chmod 644 /var/log/mikrotik.log

systemctl restart rsyslog

# --- 5. CONFIGURE PROMTAIL (LOCAL + MIKROTIK LOGS) ---
echo "=== Configuring Promtail ==="
cat <<'EOF' > /etc/promtail/promtail-config.yml
server:
  http_listen_port: 9080
  grpc_listen_port: 0

positions:
  filename: /tmp/positions.yaml

clients:
  - url: http://localhost:3100/loki/api/v1/push

scrape_configs:
  - job_name: system
    static_configs:
      - targets:
          - localhost
        labels:
          job: varlogs
          __path__: /var/log/*log
          host: localhost

  - job_name: mikrotik
    static_configs:
      - targets:
          - localhost
        labels:
          job: mikrotik_logs
          host: mikrotik_router
          __path__: /var/log/mikrotik.log
EOF

# Promtail Systemd Service
cat <<'EOF' > /etc/systemd/system/promtail.service
[Unit]
Description=Promtail service
After=network.target

[Service]
Type=simple
User=root
ExecStart=/usr/local/bin/promtail -config.file=/etc/promtail/promtail-config.yml
Restart=on-failure

[Install]
WantedBy=multi-user.target
EOF

# --- 6. ENABLE AND START SERVICES ---
echo "=== Enabling and Starting All Services ==="
systemctl daemon-reload
systemctl enable --now loki
systemctl enable --now promtail

echo "=================================================================="
echo " Setup Complete!"
echo " Grafana UI: http://<SERVER-IP>:3000 (Default: admin / admin)"
echo " Loki API: http://localhost:3100"
echo " Promtail Status: http://localhost:9080"
echo " Rsyslog Listening on UDP Port 514 for MikroTik"
echo "=================================================================="
