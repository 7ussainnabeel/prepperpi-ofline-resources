#!/bin/bash

set -e

echo "🚀 PrepperPi PRO Setup Starting..."

SSID="PrepperPi"
PASSWORD="12345678"
IP="192.168.4.1"
KIWIX_DIR="$HOME/kiwix"
USER_NAME=$(whoami)

echo "📦 Updating system..."
sudo apt update && sudo apt upgrade -y

echo "📦 Installing required packages..."
sudo apt install -y network-manager nginx kiwix-tools wget

echo "🔍 Detecting environment..."
if systemctl is-active --quiet NetworkManager; then
    MODE="DESKTOP"
else
    MODE="SERVER"
fi

echo "🧠 Mode detected: $MODE"

# =========================
# WIFI FIX (IMPORTANT)
# =========================
echo "📡 Resetting WiFi interface..."

nmcli radio wifi off || true
sudo rfkill unblock wlan || true
sudo ip link set wlan0 down || true
sudo ip addr flush dev wlan0 || true
sudo ip link set wlan0 up || true
nmcli radio wifi on || true

sleep 3

echo "🧹 Cleaning old connections..."
nmcli connection delete Hotspot 2>/dev/null || true
nmcli connection delete $SSID 2>/dev/null || true

# =========================
# CREATE HOTSPOT
# =========================
echo "📡 Creating hotspot..."

nmcli connection add type wifi ifname wlan0 con-name $SSID autoconnect yes ssid $SSID

nmcli connection modify $SSID 802-11-wireless.mode ap
nmcli connection modify $SSID 802-11-wireless.band bg
nmcli connection modify $SSID ipv4.method shared
nmcli connection modify $SSID ipv4.addresses $IP/24
nmcli connection modify $SSID wifi-sec.key-mgmt wpa-psk
nmcli connection modify $SSID wifi-sec.psk "$PASSWORD"

echo "🚀 Starting hotspot..."
nmcli connection up $SSID || {
    echo "❌ Hotspot failed, retrying..."
    sleep 5
    nmcli connection up $SSID
}

# =========================
# INSTALL WEB SERVER
# =========================
echo "🌐 Installing nginx..."
sudo systemctl enable nginx
sudo systemctl start nginx

# =========================
# KIWIX SETUP
# =========================
echo "📚 Setting up Kiwix..."

mkdir -p $KIWIX_DIR
cd $KIWIX_DIR

if [ ! -f "wikipedia_en_simple_all_maxi.zim" ]; then
    echo "⬇️ Downloading Wikipedia (this may take time)..."
    wget https://download.kiwix.org/zim/wikipedia_en_simple_all_maxi.zim
fi

echo "⚙️ Creating Kiwix service..."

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

sudo systemctl daemon-reexec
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
body {
    background:#0f172a;
    color:white;
    font-family:Arial;
    text-align:center;
    padding-top:50px;
}
a {
    display:block;
    margin:20px;
    padding:15px;
    background:#1e293b;
    color:#38bdf8;
    text-decoration:none;
    border-radius:10px;
    font-size:20px;
}
</style>
</head>
<body>

<h1>🚀 PrepperPi Pro</h1>
<p>Offline Survival Server</p>

<a href="http://$IP:8080">📚 Wikipedia</a>

</body>
</html>
EOL

sudo systemctl restart nginx

# =========================
# FINAL CHECK
# =========================
echo "🔍 Verifying hotspot..."

IP_CHECK=$(ip a | grep $IP || true)

if [ -z "$IP_CHECK" ]; then
    echo "⚠️ Hotspot may not be active. Check WiFi driver support."
else
    echo "✅ Hotspot running at $IP"
fi

echo ""
echo "🎉 DONE!"
echo "📡 WiFi: $SSID"
echo "🔑 Password: $PASSWORD"
echo "🌐 Open: http://$IP"
echo "📚 Wikipedia: http://$IP:8080"
echo ""