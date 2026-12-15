locals {
  vms_store = {
    "server" = {
      name     = "armazenamento-vm-server.qcow2"
      capacity = 10737418240 # 10gb
    }
    "agente" = {
      name     = "armazenamento-vm-worker.qcow2"
      capacity = 32212254720 # 30gb
    }
    "redis" = {
      name     = "armazenamento-vm-redis.qcow2"
      capacity = 10737418240 # 10gb
    }
  }
}

resource "libvirt_volume" "store_base" {
  for_each = local.vms_store
  name     = each.value.name
  pool     = libvirt_pool.k8s.name
  target = {
    format = {
      type = "qcow2"
    }
  }
  capacity = each.value.capacity

  backing_store = {
    path = libvirt_volume.ubuntu_base.path
    format = {
      type = "qcow2" # sem isso o libvirt trata a imagem base como raw
    }
  }
}
