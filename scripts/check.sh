#!/usr/bin/bash
set -euo pipefail
source ./versions.env

if command -v shellcheck >/dev/null 2>&1; then
  shellcheck -x versions.env build_files/*.sh scripts/*.sh
elif [[ -n ${CI:-} ]]; then
  echo "shellcheck is required in CI" >&2
  exit 1
else
  echo "Skipping shellcheck (not installed locally)" >&2
fi

cmp cosign.pub "system_files/etc/pki/containers/$IMAGE_PREFIX.pub"
openssl pkey -pubin -in cosign.pub -noout -pubcheck
[[ $DOUBLETAKE_RELEASE =~ ^v[0-9]+\.[0-9]+\.[0-9]+$ && $DOUBLETAKE_SHA256 =~ ^[0-9a-f]{64}$ ]]
[[ $DUX_SHELL_RELEASE =~ ^[A-Za-z0-9._-]+$ && $DUX_SHELL_SHA256 =~ ^[0-9a-f]{64}$ ]]
grep -Fxq "ARG BASE_REGISTRY=$REGISTRY" Containerfile
grep -Fxq "ARG BASE_IMAGE_PREFIX=$BASE_IMAGE_PREFIX" Containerfile
grep -Fxq "ARG BASE_TAG=$BASE_TAG" Containerfile

# Verify policy.jq drops any legacy vendor-wide rule while preserving base entries.
jq -n --arg r "$REGISTRY" --arg b "$BASE_IMAGE_PREFIX" '{
  transports: {docker: {
    ($r): [],
    ("\($r)/\($b)-gnome"): [{type:"sigstoreSigned", keyPath:"/etc/pki/containers/\($b).pub"}]
  }}
}' | jq -e --arg registry "$REGISTRY" --arg prefix "$IMAGE_PREFIX" -f build_files/policy.jq |
  jq -e --arg r "$REGISTRY" --arg b "$BASE_IMAGE_PREFIX" --arg p "$IMAGE_PREFIX" '
    .transports.docker | (has($r) | not) and has("\($r)/\($b)-gnome") and
    has("\($r)/\($p)") and has("\($r)/\($p)-gnome")
  ' >/dev/null

python3 - <<'PY'
import json
from pathlib import Path
import yaml

for directory in (Path(".github"), Path("system_files")):
    for path in directory.rglob("*"):
        if path.suffix == ".json":
            json.loads(path.read_text())
        elif path.suffix in {".yml", ".yaml"}:
            yaml.safe_load(path.read_text())
print("All config checks passed")
PY
