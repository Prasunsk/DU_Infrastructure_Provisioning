data "http" "inventory" {
  url = var.inventory_url

  request_headers = {
    Authorization = "Bearer ${var.artifactory_token}"
  }
}

locals {
  clusters = yamldecode(data.http.inventory.response_body).clusters
  site     = local.clusters[
    index([for s in local.clusters : s.site_id], var.site_id)
  ]
}

module "du_site" {
  source = "./modules/du-site"

  site_id        = local.site.site_id
  subnet         = local.site.subnet
  ipv6_gateway   = local.site.ipv6_gateway
  compute_host   = local.site.compute_host
  os_region      = var.os_region
  os_network_id  = var.os_network_id
  rhel_image_id  = var.rhel_image_id
  flavor_id      = var.flavor_id
  keypair_name   = var.keypair_name
  ssh_public_key = var.ssh_public_key
  security_group = var.security_group
}

output "cluster_name" {
  value = module.du_site.cluster_name
}

output "all_node_ips" {
  value = module.du_site.all_node_ips
}

output "master_ips" {
  value = module.du_site.master_ips
}

output "worker_ips" {
  value = module.du_site.worker_ips
}
