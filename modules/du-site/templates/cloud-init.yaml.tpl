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
