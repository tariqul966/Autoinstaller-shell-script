#!/bin/bash

# 1. Update and install dependencies
echo "[+] Updating system and installing Nginx & Tor..."
sudo apt update && sudo apt install -y tor nginx

# 2. Create web directory and set permissions
echo "[+] Setting up web directory at /var/www/my_website..."
sudo mkdir -p /var/www/my_website
sudo chown -R $USER:$USER /var/www/my_website
sudo chmod -R 755 /var/www/my_website

# (Optional) Create a simple index.html so the site isn't blank
echo "<h1>Hello from my Tor Hidden Service!</h1>" > /var/www/my_website/index.html

# 3. Configure Nginx
echo "[+] Creating Nginx server block configuration..."
sudo bash -c 'cat > /etc/nginx/sites-available/my_website <<EOF
server {
    listen 127.0.0.1:8080;
    server_name localhost;

    root /var/www/my_website;
    index index.html index.htm;

    location / {
        try_files \$uri \$uri/ =404;
    }
}
EOF'

# 4. Enable Nginx site and restart
echo "[+] Enabling site and restarting Nginx..."
sudo ln -sf /etc/nginx/sites-available/my_website /etc/nginx/sites-enabled/
sudo nginx -t
sudo systemctl restart nginx

# 5. Configure Tor Hidden Service
echo "[+] Configuring Tor Hidden Service in /etc/tor/torrc..."

# Check if HiddenServiceDir already exists in torrc to avoid duplicates
if ! grep -q "HiddenServiceDir /var/lib/tor/my_website/" /etc/tor/torrc; then
    sudo bash -c 'cat >> /etc/tor/torrc <<EOF

# My Custom Tor Website
HiddenServiceDir /var/lib/tor/my_website/
HiddenServicePort 80 127.0.0.1:8080
EOF'
fi

# 6. Restart Tor and get the .onion address
echo "[+] Restarting Tor service..."
sudo systemctl restart tor

# Wait a couple of seconds for Tor to generate keys
sleep 3

echo "=================================================="
echo " Setup Complete! Your .onion hostname is:"
sudo cat /var/lib/tor/my_website/hostname
echo "=================================================="