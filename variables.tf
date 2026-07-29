variable "site_id" {
  description = "Site to provision, e.g. uhn7spr1ga"
  type        = string
}

# OpenStack auth — secrets injected via TF_VAR_* env vars, never in tfvars
variable "os_auth_url" {
  description = "OpenStack Keystone auth URL"
  type        = string
}

variable "os_username" {
  description = "OpenStack username"
  type        = string
  sensitive   = true
}

variable "os_password" {
  description = "OpenStack password"
  type        = string
  sensitive   = true
}

variable "os_project_name" {
  description = "OpenStack project / tenant name"
  type        = string
}

variable "os_region" {
  description = "OpenStack region"
  type        = string
}

# Infrastructure
variable "os_network_id" {
  description = "OpenStack network ID for the DU IPv6 network"
  type        = string
}

variable "rhel_image_id" {
  description = "Glance image ID for RHEL 8.10"
  type        = string
}

variable "flavor_id" {
  description = "OpenStack flavor ID (CPU + RAM)"
  type        = string
}

variable "keypair_name" {
  description = "OpenStack keypair name registered in Nova"
  type        = string
}

variable "ssh_public_key" {
  description = "SSH public key injected via cloud-init for Ansible access"
  type        = string
  sensitive   = true
}

variable "security_group" {
  description = "Security group name to attach to each node"
  type        = string
  default     = "default"
}

variable "artifactory_token" {
  description = "JFrog Artifactory token for fetching the inventory YAML"
  type        = string
  sensitive   = true
}

variable "inventory_url" {
  description = "JFrog Artifactory URL to clusters.yaml inventory"
  type        = string
}
