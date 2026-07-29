#!/usr/bin/env bash
set -euo pipefail

SITE_ID="${1:-}"
INVENTORY="${2:-$(dirname "$0")/../inventory/clusters.yaml}"

if [[ -z "$SITE_ID" ]]; then
  echo "ERROR: site_id argument required" >&2
  exit 1
fi

if ! command -v python3 &>/dev/null; then
  echo "ERROR: python3 required to parse inventory" >&2
  exit 1
fi

FOUND=$(python3 - <<EOF
import yaml, sys
with open("$INVENTORY") as f:
    data = yaml.safe_load(f)
ids = [s["site_id"] for s in data.get("clusters", [])]
print("yes" if "$SITE_ID" in ids else "no")
EOF
)

if [[ "$FOUND" != "yes" ]]; then
  echo "ERROR: site '$SITE_ID' not found in inventory" >&2
  exit 1
fi

echo "OK: site '$SITE_ID' found in inventory"
