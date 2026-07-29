variable "site_id" {
  description = "Unique site identifier, e.g. uhn7spr1ga"
  type        = string
}

variable "subnet" {
  description = "IPv6 /125 subnet prefix for this site, e.g. 240b:c039:138:1111:12:2:1:"
  type        = string
}

variable "ipv6_gateway" {
  description = "IPv6 default gateway for this site's subnet"
  type        = string
}

variable "os_region" {
  description = "OpenStack region name"
  type        = string
}

variable "os_network_id" {
  description = "OpenStack network ID for the DU IPv6 network"
  type        = string
}

variable "rhel_image_id" {
  description = "Glance image ID for RHEL 8.10"
  type        = string
}

variable "flavor_id" {
  description = "OpenStack flavor ID (CPU + RAM sizing)"
  type        = string
}

variable "ssh_public_key" {
  description = "SSH public key injected via cloud-init for Ansible access"
  type        = string
  sensitive   = true
}

variable "keypair_name" {
  description = "OpenStack keypair name registered in Nova"
  type        = string
}

variable "security_group" {
  description = "Security group name to attach to each node"
  type        = string
  default     = "default"
}

variable "compute_host" {
  description = "Physical compute host to pin VMs to, in nova:<hostname> format"
  type        = string
}
