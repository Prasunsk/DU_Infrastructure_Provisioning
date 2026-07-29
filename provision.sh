#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"

usage() {
  echo "Usage: $0 --site <site_id> --mode <provision|reprovision> [--node <node_name>]"
  echo ""
  echo "  provision     Create all 7 VMs for a new site"
  echo "  reprovision   Recreate a single failed node (requires --node)"
  echo ""
  echo "  --node format: master-01, master-02, master-03, worker-01 .. worker-04"
  exit 1
}

SITE_ID=""
MODE=""
NODE=""

while [[ $# -gt 0 ]]; do
  case "$1" in
    (--site)   SITE_ID="$2"; shift 2 ;;
    (--mode)   MODE="$2";    shift 2 ;;
    (--node)   NODE="$2";    shift 2 ;;
    (*)        echo "ERROR: unknown argument: $1" >&2; usage ;;
  esac
done

[[ -z "$SITE_ID" || -z "$MODE" ]] && usage
[[ "$MODE" == "reprovision" && -z "$NODE" ]] && { echo "ERROR: --node required for reprovision mode" >&2; exit 1; }
[[ "$MODE" != "provision" && "$MODE" != "reprovision" ]] && { echo "ERROR: --mode must be provision or reprovision" >&2; exit 1; }

# --- Validate required env vars ---
for var in TF_VAR_os_username TF_VAR_os_password TF_VAR_ssh_public_key TF_VAR_artifactory_token ARTIFACTORY_USER ARTIFACTORY_TOKEN; do
  [[ -z "${!var:-}" ]] && { echo "ERROR: $var env var not set" >&2; exit 1; }
done

# --- Validate site exists in inventory ---
"$SCRIPT_DIR/scripts/validate-site.sh" "$SITE_ID"

# --- Artifactory backend URLs ---
ARTIFACTORY_BASE="${ARTIFACTORY_URL:-https://jfrog.katana-rcp.stg.rmn.local:443/artifactory}"
STATE_PATH="${ARTIFACTORY_BASE}/terraform-vm-state/${SITE_ID}/terraform.tfstate"

export TF_HTTP_USERNAME="$ARTIFACTORY_USER"
export TF_HTTP_PASSWORD="$ARTIFACTORY_TOKEN"

# --- terraform init ---
echo "==> terraform init (site: $SITE_ID)"
terraform -chdir="$SCRIPT_DIR" init -reconfigure \
  -backend-config="address=${STATE_PATH}" \
  -backend-config="lock_address=${STATE_PATH}.lock" \
  -backend-config="unlock_address=${STATE_PATH}.lock"

if [[ "$MODE" == "provision" ]]; then
  echo "==> Provisioning all 7 VMs for site: $SITE_ID"
  terraform -chdir="$SCRIPT_DIR" apply -auto-approve -var="site_id=${SITE_ID}"

elif [[ "$MODE" == "reprovision" ]]; then
  INSTANCE_TARGET="module.du_site.openstack_compute_instance_v2.nodes[\"${SITE_ID}-${NODE}\"]"
  PORT_TARGET="module.du_site.openstack_networking_port_v2.nodes[\"${SITE_ID}-${NODE}\"]"
  echo "==> Reprovisioning node: ${SITE_ID}-${NODE}"
  echo "==> Destroying failed VM..."
  terraform -chdir="$SCRIPT_DIR" destroy -auto-approve -target="$INSTANCE_TARGET" -target="$PORT_TARGET" -var="site_id=${SITE_ID}"
  echo "==> Recreating VM..."
  terraform -chdir="$SCRIPT_DIR" apply -auto-approve -target="$PORT_TARGET" -target="$INSTANCE_TARGET" -var="site_id=${SITE_ID}"
fi

echo ""
echo "==> Done. Node IPs:"
terraform -chdir="$SCRIPT_DIR" output -json all_node_ips

echo ""
echo "==> Handoff: run Ansible recovery tool for site ${SITE_ID}"
echo "    cd ../Ansible_Project && ./recover.sh --site ${SITE_ID} --mode reapply"
