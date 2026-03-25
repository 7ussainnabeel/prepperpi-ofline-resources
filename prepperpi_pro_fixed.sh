#!/bin/bash

set -e

echo "🚀 PrepperPi PRO (FIXED) Setup Starting..."

SSID="PrepperPi"
PASSWORD="12345678"
IP="192.168.4.1"
KIWIX_DIR="$HOME/kiwix"
USER_NAME=$(whoami)

# =========================
# UPDATE SYSTEM
# =========================
echo "📦 Updating system..."
sudo apt update && sudo apt upgrade -y

# =========================
# INSTALL PACKAGES
# =========================
echo "📦 Installing packages..."
sudo apt install -y hostapd dnsmasq nginx kiwix-tools wget

# =========================
# STOP CONFLICTING SERVICES
# =========================
echo "🛑 Stopping conflicting services..."
sudo systemctl stop hostapd || true
sudo systemctl stop dnsmasq || true

# Disable NetworkManager control of wlan0
echo "🚫 Disabling NetworkManager control of wlan0..."
sudo nmcli dev set wlan0 managed no || true

# =========================
# CONFIGURE STATIC IP
# =========================
echo "🌐 Setting static IP..."

sudo bash -c "cat > /etc/dhcpcd.conf" <<EOL
interface wlan0
static ip_address=$IP/24
nohook wpa_supplicant
EOL

sudo systemctl restart dhcpcd || true

# =========================
# CONFIGURE DNSMASQ
# =========================
echo "📡 Configuring DHCP (dnsmasq)..."

sudo mv /etc/dnsmasq.conf /etc/dnsmasq.conf.bak 2>/dev/null || true

sudo bash -c "cat > /etc/dnsmasq.conf" <<EOL
interface=wlan0
dhcp-range=192.168.4.10,192.168.4.100,255.255.255.0,24h
EOL

# =========================
# CONFIGURE HOSTAPD
# =========================
echo "📡 Configuring hotspot (hostapd)..."

sudo bash -c "cat > /etc/hostapd/hostapd.conf" <<EOL
interface=wlan0
driver=nl80211
ssid=$SSID
hw_mode=g
channel=7
wmm_enabled=0
auth_algs=1
ignore_broadcast_ssid=0
wpa=2
wpa_passphrase=$PASSWORD
wpa_key_mgmt=WPA-PSK
rsn_pairwise=CCMP
EOL

sudo sed -i 's|#DAEMON_CONF=""|DAEMON_CONF="/etc/hostapd/hostapd.conf"|' /etc/default/hostapd

# =========================
# ENABLE SERVICES
# =========================
echo "🚀 Starting hotspot services..."

sudo systemctl unmask hostapd
sudo systemctl enable hostapd
sudo systemctl enable dnsmasq

sudo systemctl restart hostapd
sudo systemctl restart dnsmasq

# =========================
# INSTALL WEB SERVER
# =========================
echo "🌐 Setting up nginx..."
sudo systemctl enable nginx
sudo systemctl restart nginx

# =========================
# KIWIX SETUP
# =========================
echo "📚 Setting up Kiwix..."

mkdir -p $KIWIX_DIR
cd $KIWIX_DIR

if [ ! -f "wikipedia_en_simple_all_maxi.zim" ]; then
    echo "⬇️ Downloading Wikipedia..."
    wget https://download.kiwix.org/zim/wikipedia_en_simple_all_maxi.zim
fi

sudo bash -c "cat > /etc/systemd/system/kiwix.service" <<EOL
[Unit]
Description=Kiwix Offline Wikipedia
After=network.target

[Service]
User=$USER_NAME
ExecStart=/usr/bin/kiwix-serve --port=8080 $KIWIX_DIR/wikipedia_en_simple_all_maxi.zim
Restart=always

[Install]
WantedBy=multi-user.target
EOL

sudo systemctl daemon-reload
sudo systemctl enable kiwix
sudo systemctl restart kiwix

# =========================
# DASHBOARD
# =========================
echo "🖥️ Creating dashboard..."

sudo bash -c "cat > /var/www/html/index.html" <<EOL
<!DOCTYPE html>
<html>
<head>
<title>PrepperPi Pro</title>
<meta name="viewport" content="width=device-width, initial-scale=1">
<style>
body {background:#0f172a;color:white;font-family:Arial;text-align:center;padding-top:50px;}
a {display:block;margin:20px;padding:15px;background:#1e293b;color:#38bdf8;text-decoration:none;border-radius:10px;font-size:20px;}
</style>
</head>
<body>
<h1>🚀 PrepperPi Pro</h1>
<p>Offline Server Ready</p>
<a href="http://$IP:8080">📚 Wikipedia</a>
</body>
</html>
EOL

sudo systemctl restart nginx

# =========================
# FINAL
# =========================
echo ""
echo "🎉 SETUP COMPLETE!"
echo "📡 WiFi: $SSID"
echo "🔑 Password: $PASSWORD"
echo "🌐 Open: http://$IP"
echo "📚 Wikipedia: http://$IP:8080"
echo ""
echo "⚠️ Reboot required!"