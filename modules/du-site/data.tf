data "openstack_images_image_v2" "rhel" {
  image_id = var.rhel_image_id
  region   = var.os_region
}

data "openstack_compute_flavor_v2" "node" {
  flavor_id = var.flavor_id
  region    = var.os_region
}

data "openstack_networking_network_v2" "du_network" {
  network_id = var.os_network_id
  region     = var.os_region
}
