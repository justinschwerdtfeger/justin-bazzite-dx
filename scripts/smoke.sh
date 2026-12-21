#!/usr/bin/bash
# Run inside a candidate image without network access.
set -euo pipefail
bootc container lint
[[ -d /opt && ! -L /opt ]]
rpm -q dux-gop dux-calendar dux-search dux-files dux-edit dux-icons dux-greeter libheif-tools
doubletake --version
rpm -q chezmoi starship helium-bin vicinae keyd globalprotect-openconnect google-chrome-stable
if rpm -q dms >/dev/null 2>&1 || rpm -q dms-cli >/dev/null 2>&1; then
  echo "Upstream dms RPM is still installed" >&2
  exit 1
fi
for binary in dfiles dedit dux-icons dms-greeter heif-dec dms chezmoi starship helium vicinae keyd gpclient google-chrome-stable; do
  command -v "$binary" >/dev/null
done
test -s /usr/share/dux-shell/metadata.json
[[ $(cat "/usr/share/$2/image") == "$1/$2-$4" ]]
test -s "/etc/pki/containers/$2.pub"
test -s "/etc/pki/containers/$3.pub"

jq -e --arg registry "$1" --arg base "$2" --arg prefix "$3" '
  .transports.docker as $d |
  ($d | has($registry) | not) and
  all(["gnome","gnome-nvidia","kde","kde-nvidia"][];
    $d["\($registry)/\($base)-\(.)"][0].keyPath == "/etc/pki/containers/\($base).pub" and
    $d["\($registry)/\($prefix)-\(.)"][0].keyPath == "/etc/pki/containers/\($prefix).pub") and
  $d["\($registry)/\($prefix)"][0].keyPath == "/etc/pki/containers/\($prefix).pub"
' /etc/containers/policy.json >/dev/null
