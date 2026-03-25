#!/bin/bash

set -e

echo "🚀 Starting PrepperPi Setup..."

# Variables
SSID="PrepperPi"
PASSWORD="12345678"
IP="192.168.4.1"
USER_HOME="/home/$USER"
KIWIX_DIR="$USER_HOME/kiwix"

# Update system
echo "📦 Updating system..."
sudo apt update && sudo apt upgrade -y

# Install required packages
echo "📦 Installing packages..."
sudo apt install -y network-manager nginx kiwix-tools wget

# Enable NetworkManager
echo "🔧 Enabling NetworkManager..."
sudo systemctl enable NetworkManager
sudo systemctl start NetworkManager

# Create hotspot
echo "📡 Creating WiFi hotspot..."
nmcli dev wifi hotspot ifname wlan0 ssid $SSID password $PASSWORD || true

# Configure hotspot IP
echo "🌐 Configuring IP..."
nmcli connection modify Hotspot ipv4.addresses $IP/24
nmcli connection modify Hotspot ipv4.method shared
nmcli connection up Hotspot

# Create Kiwix directory
echo "📚 Setting up Kiwix..."
mkdir -p $KIWIX_DIR
cd $KIWIX_DIR

# Download small Wikipedia if not exists
if [ ! -f "wikipedia_en_simple_all_maxi.zim" ]; then
    echo "⬇️ Downloading Wikipedia (this may take time)..."
    wget https://download.kiwix.org/zim/wikipedia_en_simple_all_maxi.zim
fi

# Create Kiwix service
echo "⚙️ Creating Kiwix service..."
sudo bash -c "cat > /etc/systemd/system/kiwix.service" <<EOL
[Unit]
Description=Kiwix Offline Wikipedia
After=network.target

[Service]
User=$USER
ExecStart=/usr/bin/kiwix-serve --port=8080 $KIWIX_DIR/wikipedia_en_simple_all_maxi.zim
Restart=always

[Install]
WantedBy=multi-user.target
EOL

# Enable Kiwix service
sudo systemctl daemon-reexec
sudo systemctl daemon-reload
sudo systemctl enable kiwix
sudo systemctl restart kiwix

# Create dashboard
echo "🖥️ Creating dashboard..."
sudo bash -c "cat > /var/www/html/index.html" <<EOL
<!DOCTYPE html>
<html>
<head>
    <title>PrepperPi</title>
</head>
<body style="font-family: Arial; text-align: center; background: #111; color: white;">
    <h1>🚀 PrepperPi Offline Server</h1>
    <p>Connected to local offline system</p>

    <a href="http://192.168.4.1:8080" style="color: lightgreen; font-size: 20px;">
        📚 Open Wikipedia
    </a>
</body>
</html>
EOL

# Restart nginx
sudo systemctl restart nginx
sudo systemctl enable nginx

echo ""
echo "✅ Setup Complete!"
echo "📡 Connect to WiFi: $SSID"
echo "🌐 Open: http://$IP"
echo "📚 Wikipedia: http://$IP:8080"
echo ""