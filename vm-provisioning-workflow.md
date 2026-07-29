# 5G DU VM Provisioning Tool — High Level Workflow

---

## Trigger

```
New site commissioned (greenfield)
        ↓
OR hardware failure confirmed by RCA
        ↓
You need bare RHEL 8.10 nodes ready for Robin install
```

---

## Mode Decision Point

```
                   Provisioning Needed
                          │
         ┌────────────────┴────────────────┐
         │                                 │
   Brand new site                  Hardware replaced
   (no VMs exist yet)              (one or more VMs dead)
         │                                 │
   --mode provision             --mode reprovision
   (all 7 VMs created)          --node <node_name>
                                 (one VM recreated)
```

---

## Provision Flow (`--mode provision`)

```
./provision.sh --site uhn7spr1ga --mode provision
        │
        ▼
1. VALIDATE
   └── site exists in inventory?
   └── required env vars set? (TF_VAR_os_username, TF_VAR_os_password, TF_VAR_ssh_public_key)
   └── OpenStack Keystone reachable? (provider connectivity check)
   └── Glance image UUID exists?
   └── Neutron network UUID exists?
        │
        ▼
2. TERRAFORM INIT
   └── Pull fresh state from Artifactory (per-site path)
   └── Credentials injected via TF_VAR_* env vars (never in files)
        │
        ▼
3. CREATE NEUTRON PORTS × 7  (openstack_networking_port_v2)
   └── Pre-assign static IPv6 per node (::0 through ::6)
   └── All 7 ports created in parallel
        │
        ▼
4. BOOT VMs × 7  (openstack_compute_instance_v2)
   ├── Boot from RHEL 8.10 Glance image (all 7 in parallel)
   ├── Attach pre-assigned Neutron port per VM
   └── Inject cloud-init user_data per VM:
         hostname:  uhn7spr1ga-master-01 ... uhn7spr1ga-worker-04
         IPv6:      derived from site subnet (::0 through ::6)
         gateway:   site IPv6 gateway
         SSH key:   from TF_VAR_ssh_public_key
        │
        ▼
5. CLOUD-INIT RUNS ON FIRST BOOT  (inside each VM)
   └── Sets hostname, configures static IPv6, injects SSH key
   └── Node becomes SSH-reachable
        │
        ▼
6. STATE SAVED
   └── All 7 ports + instances tracked in Artifactory
   └── Per-site state path: terraform-vm-state/<site_id>/terraform.tfstate
        │
        ▼
7. DONE — HAND OFF TO ANSIBLE
   └── Output: 7 node IPs + cluster_name
   └── "Nodes ready — run Ansible recovery tool for uhn7spr1ga"
```

---

## Reprovision Flow (`--mode reprovision --node worker-02`)

```
./provision.sh --site uhn7spr1ga --mode reprovision --node worker-02
        │
        ▼
1. VALIDATE
   └── site exists in inventory?
   └── --node value matches a valid node name for this site?
   └── required env vars set?
        │
        ▼
2. TERRAFORM INIT
   └── Load existing site state from Artifactory
   └── Credentials injected via env vars
        │
        ▼
3. DESTROY FAILED NODE
   └── terraform destroy -target=openstack_compute_instance_v2.nodes["uhn7spr1ga-worker-02"]
                         -target=openstack_networking_port_v2.nodes["uhn7spr1ga-worker-02"]
   └── Removes dead VM + port from OpenStack and from Terraform state
   └── Other 6 nodes untouched
        │
        ▼
4. RECREATE NODE
   └── terraform apply -target=openstack_networking_port_v2.nodes["uhn7spr1ga-worker-02"]
                       -target=openstack_compute_instance_v2.nodes["uhn7spr1ga-worker-02"]
   └── Same hostname + IPv6 as before (derived from inventory)
   └── cloud-init injects hostname, IPv6, SSH key on first boot
        │
        ▼
5. DONE — HAND OFF TO ANSIBLE
   └── Output: replaced node IP
   └── "Node ready — run Ansible recovery tool for uhn7spr1ga --mode reapply"
```

---

## What Happens After Handoff

```
Terraform declares success (nodes SSH-reachable, cloud-init complete)
        │
        ▼
Ansible_Project takes over
   └── roles/preflight  — swap, SELinux, kernel modules, /etc/hosts
   └── roles/robin      — Robin.io install, cluster bootstrap, node join
   └── roles/f1_wiring  — F1 interface to vCU IPv6
        │
        ▼
K8s Deployment Workflow (separate, out of scope)
   └── Namespaces, DU operator, workloads
        │
        ▼
Site uhn7spr1ga back in service
```

---

## Node IP Reference (derived from site subnet)

```
Site subnet:  240b:c039:138:1111:12:2:1:

  ::0  →  master-01  (Robin bootstrap node)
  ::1  →  master-02
  ::2  →  master-03
  ::3  →  worker-01
  ::4  →  worker-02
  ::5  →  worker-03
  ::6  →  worker-04
```

All 7 IPs derived automatically from the single subnet entry in inventory.

---

## Key Boundaries

| Responsibility | Owner |
|---|---|
| Detect site failure / greenfield request | Monitoring / Ops team |
| RCA and mode decision | You |
| KVM hypervisors, OpenStack control plane, Neutron networks | Already exist — out of scope |
| RHEL 8.10 Glance image | Maintained separately — out of scope |
| Neutron port creation + static IPv6 assignment | **This tool (Terraform)** |
| VM creation + cloud-init (hostname, IPv6, SSH key) | **This tool (Terraform)** |
| Robin install + cluster formation | Ansible_Project |
| F1 interface to vCU | Ansible_Project |
| DU software + workloads | K8s deployment workflow (separate) |
| vCU management | Another team |
| Other 4999 sites | Untouched |
