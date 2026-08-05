#!/bin/bash
# ============================================================
# Nagios Installer Script
# Ubuntu 20.04/22.04/24.04 LTS
# Author: Tariqul Hasan
# ============================================================

# Exit immediately if a command exits with a non-zero status
set -e

# Nagios and Plugins Versions
NAGIOS_VER="4.4.14"
PLUGINS_VER="2.4.6"
ADMIN_PASSWORD="admin" # Change this password after installation

echo "=== Starting Nagios Core Installation ==="

# 1. Install required dependencies
echo "[1/6] Installing build dependencies and Apache/PHP..."
sudo apt update
sudo apt install -y autoconf gcc make apache2 libapache2-mod-php libgd-dev \
    unzip libssl-dev bc gawk dc build-essential snmp libnet-snmp-perl gettext

# 2. Create Nagios User and Group
echo "[2/6] Creating nagios user and group..."
if ! id -u nagios >/dev/null 2>&1; then
    sudo useradd nagios
    sudo groupadd nagiosgroup
    sudo usermod -a -G nagiosgroup nagios
    sudo usermod -a -G nagiosgroup www-data
fi

# 3. Download, compile, and install Nagios Core
echo "[3/6] Downloading and compiling Nagios Core v${NAGIOS_VER}..."
cd /tmp
wget -O nagioscore.tar.gz "https://github.com/NagiosEnterprises/nagioscore/archive/nagios-${NAGIOS_VER}.tar.gz"
tar xzf nagioscore.tar.gz
cd "nagioscore-nagios-${NAGIOS_VER}"

sudo ./configure --with-httpd-conf=/etc/apache2/sites-enabled
sudo make all
sudo make install-groups-users
sudo make install
sudo make install-daemoninit
sudo make install-commandmode
sudo make install-config
sudo make install-webconf

# Enable Apache CGI and rewrite modules
sudo a2enmod cgi rewrite

# Create nagiosadmin web interface user
echo "[4/6] Creating web interface login (user: nagiosadmin)..."
sudo htpasswd -b -c /usr/local/nagios/etc/htpasswd.users nagiosadmin "${ADMIN_PASSWORD}"

# 4. Download, compile, and install Nagios Plugins
echo "[5/6] Downloading and compiling Nagios Plugins v${PLUGINS_VER}..."
cd /tmp
wget -O nagios-plugins.tar.gz "https://github.com/nagios-plugins/nagios-plugins/archive/release-${PLUGINS_VER}.tar.gz"
tar xzf nagios-plugins.tar.gz
cd "nagios-plugins-release-${PLUGINS_VER}"

sudo ./tools/setup
sudo ./configure
sudo make
sudo make install

# 5. Verify configuration and start services
echo "[6/6] Verifying Nagios configuration and starting services..."
sudo /usr/local/nagios/bin/nagios -v /usr/local/nagios/etc/nagios.cfg

sudo systemctl restart apache2
sudo systemctl start nagios
sudo systemctl enable nagios apache2

# Get primary IP address of the server
SERVER_IP=$(hostname -I | awk '{print $1}')

echo "=========================================================="
echo " Nagios Core installation completed successfully!"
echo " Web Interface: http://${SERVER_IP}/nagios"
echo " Username:      nagiosadmin"
echo " Password:      ${ADMIN_PASSWORD}"
echo "=========================================================="
echo " IMPORTANT: Change your default password using:"
echo " sudo htpasswd /usr/local/nagios/etc/htpasswd.users nagiosadmin"
echo "=========================================================="