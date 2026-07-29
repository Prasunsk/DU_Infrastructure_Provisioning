# Terraform Architecture: 5G DU VM Provisioning

## What This Is

A VM provisioning tool for 5G DU sites running on KVM via OpenStack. It sits **one layer below** the Ansible recovery tool — Terraform creates and owns the VM objects, Ansible takes over once nodes are SSH-reachable.

This is a pure-infrastructure Terraform project. No `null_resource` hacks, no remote-exec, no shell polling. Terraform does what it is actually good at: creating and tracking VM lifecycle in OpenStack using real provider resources.

---

## Handoff Boundary

```
OpenStack infra exists (KVM hypervisors + Nova + Neutron + Glance already running)
      ↓
[THIS TOOL — Terraform]
  Create Neutron port per node (static IPv6 pre-assigned)
  Boot RHEL 8.10 Glance image × 7 VMs per site
  Inject hostname + static IPv6 via cloud-init user_data
  Wait for cloud-init completion (SSH-reachable)
  Output node IPs + cluster metadata
      ↓
[Ansible_Project]
  Robin.io install, cluster bootstrap, F1 wiring
```

---

## Pre-requisite: RHEL 8.10 Glance Image

This project assumes a RHEL 8.10 image already exists in Glance with:

- Base OS installed (RHEL 8.10, `4.18.0-372.9.1.el8.x86_64` kernel or lower)
- `cloud-init` package installed and enabled (for hostname + network injection via user_data)
- `cloud-utils-growpart` for root disk resize on first boot

**This image is built and maintained separately — outside this project's scope.**  
Confirm the Glance image UUID with the team before running.

---

## Usage

```bash
# Provision a brand-new site (all 7 VMs)
./provision.sh --site uhn7spr1ga --mode provision

# Replace a specific failed node at an existing site
./provision.sh --site uhn7spr1ga --mode reprovision --node worker-02
```

---

## What Each Mode Does

### `provision` — Greenfield Site

```
1. terraform init  (pulls fresh state from Artifactory)
2. terraform apply
   ├── openstack_networking_port_v2 × 7  (pre-assign static IPv6 per node)
   └── openstack_compute_instance_v2 × 7 (all in parallel)
       ├── Boot from RHEL 8.10 Glance image
       ├── Attach pre-assigned Neutron port
       ├── Inject cloud-init user_data per VM:
       │     hostname:  <site_id>-master-01 ... worker-04
       │     IPv6:      derived from site subnet (::0 through ::6)
       │     gateway:   site IPv6 gateway
       └── cloud-init runs on first boot; node becomes SSH-reachable
3. Output: 7 node IPs + cluster_name → consumed by Ansible inventory
```

### `reprovision` — Hardware Replacement

```
1. terraform init  (loads existing site state from Artifactory)
2. terraform destroy -target=module.du_site.openstack_compute_instance_v2.nodes[<node>]
                     -target=module.du_site.openstack_networking_port_v2.nodes[<node>]
3. terraform apply  -target=module.du_site.openstack_networking_port_v2.nodes[<node>]
                    -target=module.du_site.openstack_compute_instance_v2.nodes[<node>]
   └── Recreates port + VM with same hostname + IPv6; other 6 untouched
4. Output: refreshed node IP for the replaced node
```

`provision.sh` translates `--node worker-02` into the correct `-target` arguments.

---

## Repository Structure

```
Terraform_Project/
├── modules/
│   └── du-site/
│       ├── versions.tf                   # required openstack provider ~> 1.54
│       ├── variables.tf                  # site_id, subnet, os_network_id, image, flavor, ...
│       ├── locals.tf                     # derive 7 node names + IPs from subnet + site_id
│       ├── data.tf                       # OpenStack data sources (image, flavor, network, sg)
│       ├── vms.tf                        # networking_port × 7 + compute_instance × 7
│       ├── templates/
│       │   └── cloud-init.yaml.tpl       # hostname, IPv6, SSH key injection
│       └── outputs.tf                    # node IPs, cluster_name, instance IDs
│
├── inventory/
│   └── clusters.yaml                     # same source-of-truth as Ansible_Project
│
├── backend.tf                            # JFrog Artifactory HTTP backend (per-site state)
├── provider.tf                           # OpenStack provider (Keystone auth from env vars)
├── main.tf                               # reads inventory, calls du-site module
├── variables.tf                          # top-level vars
├── terraform.tfvars                      # static config (non-secret); committed to git
├── provision.sh                          # entry point: --site, --mode, --node
└── scripts/
    └── validate-site.sh                  # confirms site exists in inventory before apply
```

---

## Inventory Entry Shape (`clusters.yaml`)

Same schema as `Ansible_Project/inventory/clusters.yaml` — single source of truth, shared between both tools.

```yaml
clusters:
  - site_id: "uhn7spr1ga"
    subnet: "240b:c039:138:1111:12:2:1:"   # /125 — ::0 through ::6 = 7 nodes
    ipv6_gateway: "PLACEHOLDER_CONFIRM_WITH_TEAM"
    vcu_f1c: "240b:c031:1e1:28c5:d18:2:10:863b"
    vcu_login_ipv6: "240b:c039:1e1:5474:c12:2::0"
```

vSphere-specific fields (`datacenter`, `cluster`, `datastore`, `portgroup`, `template`) are gone — replaced by OpenStack resource IDs in `terraform.tfvars` which are global across all sites.

---

## Node IP + Hostname Derivation (locals.tf)

All 7 node addresses derived from the single `subnet` field. No manual IP listing.

```hcl
locals {
  nodes = [
    { index = 0, role = "master", name = "${var.site_id}-master-01" },
    { index = 1, role = "master", name = "${var.site_id}-master-02" },
    { index = 2, role = "master", name = "${var.site_id}-master-03" },
    { index = 3, role = "worker", name = "${var.site_id}-worker-01" },
    { index = 4, role = "worker", name = "${var.site_id}-worker-02" },
    { index = 5, role = "worker", name = "${var.site_id}-worker-03" },
    { index = 6, role = "worker", name = "${var.site_id}-worker-04" },
  ]

  node_map = { for n in local.nodes : n.name => n }
}
```

---

## VM Resources (vms.tf)

Two resources per node — Neutron port (static IPv6) then Nova instance:

```hcl
resource "openstack_networking_port_v2" "nodes" {
  for_each   = local.node_map
  name       = each.key
  network_id = data.openstack_networking_network_v2.du_network.id

  fixed_ip {
    ip_address = "${var.subnet}${each.value.index}"
  }
}

resource "openstack_compute_instance_v2" "nodes" {
  for_each  = local.node_map
  name      = each.key
  image_id  = data.openstack_images_image_v2.rhel.id
  flavor_id = data.openstack_compute_flavor_v2.node.id
  key_pair  = var.keypair_name

  user_data = templatefile("${path.module}/templates/cloud-init.yaml.tpl", {
    hostname = each.key
    ipv6     = "${var.subnet}${each.value.index}"
    gateway  = var.ipv6_gateway
  })

  network {
    port = openstack_networking_port_v2.nodes[each.key].id
  }
}
```

All 7 ports and all 7 instances are created in parallel within their respective resource blocks. Port creation completes first (implicit dependency via `port =`), then instances boot simultaneously.

---

## cloud-init Template (templates/cloud-init.yaml.tpl)

Replaces VMware customization spec — cleaner, KVM-native:

```yaml
#cloud-config

hostname: ${hostname}
fqdn: ${hostname}.rmn.local
manage_etc_hosts: true

network:
  version: 2
  ethernets:
    eth0:
      addresses:
        - ${ipv6}/125
      gateway6: ${gateway}

users:
  - name: root
    ssh_authorized_keys:
      - ${ssh_public_key}

runcmd:
  - hostnamectl set-hostname ${hostname}
```

---

## Provider Config (provider.tf)

Credentials injected via environment variables — never in files.

```hcl
provider "openstack" {
  auth_url    = var.os_auth_url
  region      = var.os_region
  tenant_name = var.os_project_name
  user_name   = var.os_username    # from TF_VAR_os_username
  password    = var.os_password    # from TF_VAR_os_password
  insecure    = false
}
```

---

## terraform.tfvars (static config — committed to git)

```hcl
os_auth_url     = "https://keystone.rmn.local:5000/v3"   # confirm with team
os_region       = "RegionOne"                              # confirm with team
os_project_name = "ran-ops"                               # confirm with team
os_network_id   = "<uuid>"                                # Neutron network UUID
rhel_image_id   = "<uuid>"                                # Glance image UUID for RHEL 8.10
flavor_id       = "<uuid>"                                # Nova flavor (8 vCPU / 16 GB RAM)
keypair_name    = "<name>"                                # keypair registered in Nova
security_group  = "default"

# Secrets — set as env vars, never here:
#   export TF_VAR_os_username="..."
#   export TF_VAR_os_password="..."
#   export TF_VAR_ssh_public_key="$(cat ~/.ssh/id_rsa.pub)"
```

---

## Backend Config (backend.tf)

Per-site state in JFrog Artifactory — same pattern as Ansible recovery tool.

```hcl
terraform {
  backend "http" {
    lock_method   = "PUT"
    unlock_method = "DELETE"
    # address injected at terraform init time by provision.sh:
    # https://jfrog.katana-rcp.stg.rmn.local:443/artifactory/terraform-vm-state/<site_id>/terraform.tfstate
  }
}
```

`provision.sh` passes the per-site address via `-backend-config` flags at `terraform init -reconfigure` time.

---

## `provision.sh` Logic

```bash
#!/usr/bin/env bash
# Usage: ./provision.sh --site <site_id> --mode <provision|reprovision> [--node <node_name>]

# 1. Parse args; validate --node is provided when mode=reprovision
# 2. Check required env vars: TF_VAR_os_username, TF_VAR_os_password,
#                             TF_VAR_ssh_public_key, ARTIFACTORY_USER, ARTIFACTORY_TOKEN
# 3. scripts/validate-site.sh — confirm site_id exists in inventory
# 4. Export TF_HTTP_USERNAME, TF_HTTP_PASSWORD for Artifactory backend
# 5. terraform init -reconfigure -backend-config="address=<per-site-url>" ...
# 6a. If provision:   terraform apply -auto-approve -var="site_id=$SITE_ID"
# 6b. If reprovision: terraform destroy -target=<port> -target=<instance>
#                     terraform apply  -target=<port> -target=<instance>
# 7. Print outputs: node IPs, handoff message for Ansible
```

---

## What This Does NOT Do

- Does not install Robin.io or bootstrap the K8s cluster — that is Ansible_Project
- Does not wire the F1 interface to the vCU — that is Ansible_Project
- Does not provision KVM hypervisors, OpenStack control plane, or Neutron networks — those already exist
- Does not build or maintain the RHEL 8.10 Glance image — maintained separately
- Does not auto-trigger Ansible after provisioning — that handoff is manual or via Jenkins

---

## Open Items — Confirm With Team

| Item | Why needed |
|---|---|
| Keystone auth URL | provider.tf / terraform.tfvars |
| OpenStack region + project name | provider.tf / terraform.tfvars |
| Neutron network UUID for DU IPv6 network | terraform.tfvars |
| Glance image UUID for RHEL 8.10 | terraform.tfvars |
| Nova flavor UUID (CPU + RAM per node) | terraform.tfvars |
| Nova keypair name | terraform.tfvars |
| Security group name | terraform.tfvars |
| IPv6 gateway per site (or global) | inventory/clusters.yaml |
| Artifactory repo name for VM state | backend.tf / provision.sh |
| OpenStack service account credentials | TF_VAR_os_username / TF_VAR_os_password |
