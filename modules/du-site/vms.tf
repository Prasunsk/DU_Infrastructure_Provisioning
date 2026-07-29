resource "openstack_networking_port_v2" "nodes" {
  for_each = local.node_map

  name       = each.key
  network_id = data.openstack_networking_network_v2.du_network.id
  region     = var.os_region

  fixed_ip {
    ip_address = "${var.subnet}${each.value.index}"
  }

  security_group_ids = [
    data.openstack_networking_secgroup_v2.sg.id
  ]
}

resource "openstack_compute_instance_v2" "nodes" {
  for_each = local.node_map

  name              = each.key
  image_id          = data.openstack_images_image_v2.rhel.id
  flavor_id         = data.openstack_compute_flavor_v2.node.id
  key_pair          = var.keypair_name
  region            = var.os_region
  availability_zone = var.compute_host

  user_data = templatefile("${path.module}/templates/cloud-init.yaml.tpl", {
    hostname = each.key
    ipv6     = "${var.subnet}${each.value.index}"
    gateway  = var.ipv6_gateway
  })

  network {
    port = openstack_networking_port_v2.nodes[each.key].id
  }

  metadata = {
    site_id = var.site_id
    role    = each.value.role
  }
}

data "openstack_networking_secgroup_v2" "sg" {
  name   = var.security_group
  region = var.os_region
}
