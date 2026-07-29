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
