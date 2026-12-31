#!/usr/bin/env bash
# على سيرفر Ubuntu:  bash relay-setup.sh /path/to/lightspeed-master
set -euo pipefail
SRC="$(cd "$1" && pwd)"

sudo apt-get update
sudo apt-get install -y build-essential pkg-config cmake curl openssl
# سيرفر 1GB يحتاج swap حتى لا يفشل البناء
if [ "$(free -m | awk '/Mem:/{print $2}')" -lt 3000 ] && [ ! -f /swapfile ]; then
  sudo fallocate -l 4G /swapfile && sudo chmod 600 /swapfile
  sudo mkswap /swapfile && sudo swapon /swapfile
  echo '/swapfile none swap sw 0 0' | sudo tee -a /etc/fstab
fi
command -v cargo >/dev/null || curl -sSf https://sh.rustup.rs | sh -s -- -y
. "$HOME/.cargo/env"

# تعديل صغير: قبول رمز ثابت من SH_STATIC_TOKEN (بدل تسجيل QUIC)، مع بقاء رفض الباقي
AUTH="$SRC/proxy/src/auth.rs"
if ! grep -q SH_STATIC_TOKEN "$AUTH"; then
  sed -i '/pub fn validate(&self, principal: Ipv4Addr, data_port: u16, token: u32, now: Instant) -> bool {/a\
        static STATIC: std::sync::OnceLock<Option<u32>> = std::sync::OnceLock::new();\
        let fixed = *STATIC.get_or_init(|| {\
            std::env::var("SH_STATIC_TOKEN").ok().and_then(|t| u32::from_str_radix(\&t, 16).ok())\
        });\
        if token != 0 \&\& fixed == Some(token) {\
            return true;\
        }' "$AUTH"
fi
grep -q SH_STATIC_TOKEN "$AUTH" || { echo "فشل تعديل auth.rs"; exit 1; }

(cd "$SRC" && cargo build --release -p lightspeed-proxy)
sudo install -m755 "$SRC/target/release/lightspeed-proxy" /usr/local/bin/

sudo mkdir -p /etc/lightspeed
[ -f /etc/lightspeed/env ] || echo "SH_STATIC_TOKEN=$(openssl rand -hex 4)" | sudo tee /etc/lightspeed/env >/dev/null
sudo chmod 600 /etc/lightspeed/env
sed 's/max_destinations_per_window = 10/max_destinations_per_window = 50/; /^\[geo\]/,$ s/^enabled .*/enabled = false/' \
  "$SRC/proxy/proxy.toml" | sudo tee /etc/lightspeed/proxy.toml >/dev/null

sudo tee /etc/systemd/system/lightspeed.service >/dev/null <<UNIT
[Unit]
After=network-online.target
[Service]
EnvironmentFile=/etc/lightspeed/env
ExecStart=/usr/local/bin/lightspeed-proxy --config /etc/lightspeed/proxy.toml
Restart=always
DynamicUser=yes
[Install]
WantedBy=multi-user.target
UNIT
sudo systemctl daemon-reload
sudo systemctl enable --now lightspeed
# صور Oracle تغلق المنافذ داخلياً أيضاً
sudo iptables -C INPUT -p udp --dport 4434 -j ACCEPT 2>/dev/null || sudo iptables -I INPUT -p udp --dport 4434 -j ACCEPT
command -v netfilter-persistent >/dev/null && sudo netfilter-persistent save

echo "ضع هذين في config.mk:"
echo "SH_RELAY_IP ?= $(curl -4 -s https://ifconfig.me)"
echo "SH_TOKEN ?= $(sudo cut -d= -f2 /etc/lightspeed/env)"
