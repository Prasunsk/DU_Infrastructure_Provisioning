# OpenStack endpoints — confirm all values with team before running
os_auth_url     = "PLACEHOLDER_CONFIRM_WITH_TEAM"   # e.g. https://keystone.rmn.local:5000/v3
os_region       = "PLACEHOLDER_CONFIRM_WITH_TEAM"   # e.g. RegionOne
os_project_name = "PLACEHOLDER_CONFIRM_WITH_TEAM"   # e.g. ran-ops

# Infrastructure IDs — confirm with team
os_network_id  = "PLACEHOLDER_CONFIRM_WITH_TEAM"   # OpenStack network UUID for DU IPv6 network
rhel_image_id  = "PLACEHOLDER_CONFIRM_WITH_TEAM"   # Glance image UUID for RHEL 8.10
flavor_id      = "PLACEHOLDER_CONFIRM_WITH_TEAM"   # Nova flavor UUID (8 vCPU / 16GB RAM)
keypair_name   = "PLACEHOLDER_CONFIRM_WITH_TEAM"   # keypair registered in Nova

security_group = "default"

# Inventory location in JFrog Artifactory
inventory_url = "https://jfrog.katana-rcp.stg.rmn.local:443/artifactory/du-inventory/clusters.yaml"

# Secrets — do NOT set here. Use env vars instead:
#   export TF_VAR_os_username="..."
#   export TF_VAR_os_password="..."
#   export TF_VAR_ssh_public_key="$(cat ~/.ssh/id_rsa.pub)"
#   export TF_VAR_artifactory_token="..."
