#!/usr/bin/env bash
# Installs the agent as a systemd user service that listens only on the host's Tailscale address.
# Usage: ./build.sh && ./deploy.sh [HOST...]
# The port and default hosts come from deploy.conf; see deploy.conf.example.
set -euo pipefail
cd "$(dirname "$0")"

[ -f deploy.conf ] || { echo "copy deploy.conf.example to deploy.conf and fill it in" >&2; exit 1; }
port=8080
hosts=()
. ./deploy.conf
[ $# -gt 0 ] || set -- "${hosts[@]}"
[ $# -gt 0 ] || { echo "no hosts: set them in deploy.conf or name them" >&2; exit 1; }

# Runs a command on $host: over SSH, or directly for localhost.
run() {
    if [ "$host" = localhost ]; then bash -c "$*"; else ssh "$host" "$*"; fi
}

for host in "$@"; do
    echo "== $host"
    arch=$(run uname -m)
    # Write beside the running binary, then rename over it.
    run 'mkdir -p ~/.local/bin && cat > ~/.local/bin/hoststat.new' < "dist/hoststat-$arch"
    run bash -s -- "$port" <<'REMOTE'
set -euo pipefail
port=$1
user=$(id -un)
export XDG_RUNTIME_DIR=/run/user/$(id -u)
addr=$(tailscale ip -4 | head -n 1)
[ -n "$addr" ] || { echo "no Tailscale address" >&2; exit 1; }

# Without lingering, the service would stop at logout and not start at boot.
if [ "$(loginctl show-user "$user" -p Linger --value)" != yes ]; then
    loginctl --no-ask-password enable-linger "$user" 2>/dev/null ||
        sudo -n loginctl enable-linger "$user" ||
        { echo "run 'sudo loginctl enable-linger $user' on this host first" >&2; exit 1; }
fi

chmod 755 ~/.local/bin/hoststat.new
mv ~/.local/bin/hoststat.new ~/.local/bin/hoststat
mkdir -p ~/.config/systemd/user
cat > ~/.config/systemd/user/hoststat.service <<UNIT
[Unit]
Description=hoststat JSON agent
# Tailscale can bring its address up after this starts, so keep retrying.
StartLimitIntervalSec=0

[Service]
ExecStart=%h/.local/bin/hoststat
Environment=BIND_ADDR=$addr PORT=$port
Restart=always
RestartSec=5
# Also stops the agent from using sudo.
NoNewPrivileges=yes
MemoryMax=128M

[Install]
WantedBy=default.target
UNIT
systemctl --user daemon-reload
systemctl --user enable --quiet hoststat
systemctl --user restart hoststat
sleep 2
systemctl --user is-active hoststat
echo "http://$addr:$port/"
REMOTE
done
