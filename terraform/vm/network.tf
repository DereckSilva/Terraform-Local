resource "libvirt_network" "vm-network" {
  name      = "cluster-network"
  autostart = true
  forward = {
    mode = "nat" # busca info na internet para as vms
  }

  # DNS local
  domain = {
    name       = "k8s.local"
    local_only = "yes"
  }

  dns = {
    enable = "yes" # comunicar via dns

    forwarders = [{
      addr = "8.8.8.8" # oq não é local manda para esse ip
    }]

    host = [
      # cada ip recebe um hostname
      {
        ip = "192.168.100.50"
        hostnames = [{
          hostname = "api-server.k8s.local"
        }]
      },
      {
        ip = "192.168.100.60"
        hostnames = [{
          hostname = "api-worker.k8s.local"
        }]
      },
      {
        ip = "192.168.100.70"
        hostnames = [{
          hostname = "vm-redis.k8s.local"
        }]
      }
    ]
  }

  ips = [{
    address = "192.168.100.5"
    prefix  = 24

    dhcp = {
      ranges = [{
        start = "192.168.100.100"
        end   = "192.168.100.200"
      }]

      hosts = [
        { mac = "52:54:00:00:00:10", name = "k8s-master", ip = "192.168.100.50" },
        { mac = "52:54:00:00:00:20", name = "k8s-worker", ip = "192.168.100.60" },
        { mac = "52:54:00:00:00:30", name = "vm-redis", ip = "192.168.100.70" },
      ]
    }
  }]
}
