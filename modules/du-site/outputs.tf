output "cluster_name" {
  description = "Site identifier — passed to Ansible as cluster name"
  value       = var.site_id
}

output "master_ips" {
  description = "IPv6 addresses of the 3 master nodes"
  value = {
    for name, node in openstack_compute_instance_v2.nodes :
    name => "${var.subnet}${local.node_map[name].index}"
    if local.node_map[name].role == "master"
  }
}

output "worker_ips" {
  description = "IPv6 addresses of the 4 worker nodes"
  value = {
    for name, node in openstack_compute_instance_v2.nodes :
    name => "${var.subnet}${local.node_map[name].index}"
    if local.node_map[name].role == "worker"
  }
}

output "all_node_ips" {
  description = "All 7 node IPs keyed by hostname — consumed by Ansible inventory"
  value = {
    for name, node in openstack_compute_instance_v2.nodes :
    name => "${var.subnet}${local.node_map[name].index}"
  }
}

output "instance_ids" {
  description = "OpenStack instance IDs — useful for targeted reprovision operations"
  value = {
    for name, node in openstack_compute_instance_v2.nodes : name => node.id
  }
}
