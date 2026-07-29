# 5G DU VM Provisioning Tool

Terraform-based VM provisioning for 5G Distributed Unit (DU) sites running on KVM via OpenStack. This tool sits one layer below the Ansible recovery tool — it creates and owns the VM objects, then hands off to Ansible once nodes are SSH-reachable.

For full architecture details see [`terraform-vm-provisioning-architecture.md`](terraform-vm-provisioning-architecture.md).  
For the end-to-end workflow see [`vm-provisioning-workflow.md`](vm-provisioning-workflow.md).

---

## What This Tool Does

- Provisions 7 VMs per site (3 masters + 4 workers) from a RHEL 8.10 Glance image
- Pre-assigns static IPv6 addresses via Neutron ports (derived from per-site `/125` subnet)
- Pins all VMs to the correct physical compute host for that site's network area
- Injects hostname, IPv6, and SSH key via cloud-init on first boot
- Stores per-site Terraform state in JFrog Artifactory
- Fetches the site inventory live from JFrog Artifactory at run time

## What This Tool Does NOT Do

- Does not install Robin.io or bootstrap Kubernetes — that is the Ansible recovery tool
- Does not provision the OpenStack control plane, KVM hypervisors, or Neutron networks
- Does not build or maintain the RHEL 8.10 Glance image
- Does not auto-trigger Ansible after provisioning

---

## Repository Structure

```
.
├── modules/
│   └── du-site/
│       ├── versions.tf                 # openstack + http providers
│       ├── variables.tf                # all module inputs
│       ├── locals.tf                   # derives 7 node names + IPs from subnet
│       ├── data.tf                     # OpenStack data sources
│       ├── vms.tf                      # Neutron ports + Nova instances × 7
│       ├── templates/
│       │   └── cloud-init.yaml.tpl     # hostname, IPv6, SSH key injection
│       └── outputs.tf                  # node IPs, cluster_name, instance IDs
├── inventory/
│   └── clusters.yaml                   # local reference copy (live copy is in JFrog)
├── scripts/
│   └── validate-site.sh                # pre-flight: site exists in inventory
├── backend.tf                          # JFrog Artifactory HTTP backend
├── provider.tf                         # OpenStack + HTTP provider config
├── main.tf                             # fetches inventory from JFrog, calls du-site module
├── variables.tf                        # all input variable declarations
├── terraform.tfvars                    # static config (non-secret) — committed to git
└── provision.sh                        # entry point
```

---

## Prerequisites

- Terraform >= 1.5.0
- Access to OpenStack (Keystone endpoint reachable)
- Access to JFrog Artifactory (inventory + state storage)
- RHEL 8.10 Glance image already present in OpenStack
- Nova keypair registered in OpenStack
- Physical compute hosts tagged in inventory (`compute_host` field per site)

---

## Configuration

### 1. Fill in `terraform.tfvars`

Open `terraform.tfvars` and replace all `PLACEHOLDER_CONFIRM_WITH_TEAM` values:

```hcl
os_auth_url     = "https://keystone.rmn.local:5000/v3"
os_region       = "RegionOne"
os_project_name = "ran-ops"
os_network_id   = "<neutron-network-uuid>"
rhel_image_id   = "<glance-image-uuid>"
flavor_id       = "<nova-flavor-uuid>"
keypair_name    = "<keypair-name>"
inventory_url   = "https://jfrog.katana-rcp.stg.rmn.local:443/artifactory/du-inventory/clusters.yaml"
```

### 2. Export secret env vars

These are never stored in files:

```bash
export TF_VAR_os_username="<openstack-username>"
export TF_VAR_os_password="<openstack-password>"
export TF_VAR_ssh_public_key="$(cat ~/.ssh/id_rsa.pub)"
export TF_VAR_artifactory_token="<artifactory-token>"
export ARTIFACTORY_USER="<artifactory-username>"
export ARTIFACTORY_TOKEN="<artifactory-token>"
```

### 3. Update `inventory/clusters.yaml`

Ensure each site entry has the correct `compute_host` value (the physical KVM host serving that area):

```yaml
- site_id: "uhn7spr1ga"
  compute_host: "nova:compute-host-01.rmn.local"
  subnet: "240b:c039:138:1111:12:2:1:"
  ipv6_gateway: "240b:c039:138:1111::1"
  ...
```

---

## Running the Tool

### Provision a new site (all 7 VMs)

```bash
./provision.sh --site uhn7spr1ga --mode provision
```

### Replace a failed node at an existing site

```bash
./provision.sh --site uhn7spr1ga --mode reprovision --node worker-02
```

Valid node names: `master-01`, `master-02`, `master-03`, `worker-01`, `worker-02`, `worker-03`, `worker-04`

---

## What Happens After Provisioning

Once `provision.sh` completes, all 7 nodes are SSH-reachable with hostname and IPv6 configured. The output prints the node IPs and the Ansible handoff command:

```
==> Done. Node IPs:
{
  "uhn7spr1ga-master-01": "240b:c039:138:1111:12:2:1:0",
  ...
}

==> Handoff: run Ansible recovery tool for site uhn7spr1ga
    cd ../Ansible_Project && ./recover.sh --site uhn7spr1ga --mode reapply
```

---

## Terraform State

State is stored per-site in JFrog Artifactory:

```
https://jfrog.katana-rcp.stg.rmn.local:443/artifactory/terraform-vm-state/<site_id>/terraform.tfstate
```

Each site has its own isolated state file. Locking is handled via `PUT`/`DELETE` on a `.lock` file — prevents concurrent runs against the same site.

---

## Node IP Allocation

All 7 node IPs are derived automatically from the site's `/125` IPv6 subnet — no manual IP assignment needed:

| Offset | Role |
|--------|------|
| `::0` | master-01 (Robin bootstrap node) |
| `::1` | master-02 |
| `::2` | master-03 |
| `::3` | worker-01 |
| `::4` | worker-02 |
| `::5` | worker-03 |
| `::6` | worker-04 |
