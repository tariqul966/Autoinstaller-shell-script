#!/bin/bash

# ============================================================
# Cacti with Apache, MariaDB, PHP, and SNMP Installer Script
# Ubuntu 20.04/22.04/24.04 LTS
# Author: Tariqul Hasan
# ============================================================


# Exit on error
set -e

# Ensure running as root
if [ "$EUID" -ne 0 ]; then
  echo "Please run as root or with sudo."
  exit 1
fi

echo "=== Updating System Packages ==="
apt update && apt upgrade -y

echo "=== Installing LAMP Stack & Required Dependencies ==="
apt install -y apache2 mariadb-server php php-mysql php-snmp php-xml \
php-mbstring php-json php-gd php-gmp php-zip php-ldap php-intl \
php-curl rrdtool snmp snmpd cacti cacti-spine

echo "=== Securing MariaDB Setup ==="
# Adjusting MySQL/MariaDB settings recommended for Cacti
MYSQL_CONF="/etc/mysql/mariadb.conf.d/50-server.cnf"

if [ -f "$MYSQL_CONF" ]; then
    grep -q "collation-server" "$MYSQL_CONF" || cat <<EOF >> "$MYSQL_CONF"

[mysqld]
character-set-server = utf8mb4
collation-server = utf8mb4_unicode_ci
max_heap_table_size = 128M
tmp_table_size = 128M
join_buffer_size = 64M
innodb_file_per_table = ON
innodb_buffer_pool_size = 512M
innodb_doublewrite = OFF
innodb_lock_wait_timeout = 50
innodb_read_io_threads = 32
innodb_write_io_threads = 32
EOF
fi

systemctl restart mariadb

echo "=== Configuring PHP Settings ==="
PHP_INI=$(php -i | grep "Loaded Configuration File" | awk '{print $5}')

if [ -f "$PHP_INI" ]; then
    sed -i 's/^memory_limit = .*/memory_limit = 512M/' "$PHP_INI"
    sed -i 's/^max_execution_time = .*/max_execution_time = 300/' "$PHP_INI"
    sed -i 's/^;date.timezone =.*/date.timezone = UTC/' "$PHP_INI"
fi

systemctl restart apache2

echo "=== Enabling & Starting Services ==="
systemctl enable --now apache2 mariadb snmpd

echo "========================================================"
echo " Installation Complete!"
echo " Access Cacti via your browser at: http://$(hostname -I | awk '{print $1}').cacti"
echo " Or: http://$(hostname -I | awk '{print $1}')/cacti"
echo "========================================================"