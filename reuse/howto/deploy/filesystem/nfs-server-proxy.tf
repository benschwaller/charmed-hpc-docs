terraform {
  required_providers {
    juju = {
      source  = "juju/juju"
      version = "~> 1.0"
    }
  }
}

data "juju_model" "slurm" {
  name  = "slurm"
  owner = "admin"
}

module "nfs-server-proxy" {
  source     = "git::https://github.com/canonical/filesystem-charms//charms/nfs-server-proxy/terraform"
  model_uuid = data.juju_model.slurm.uuid
  base       = "ubuntu@26.04"
  channel    = "latest/stable"

  config = {
    hostname = "<server hostname>"
    path     = "<exported path>"
    port     = "<server port>"
  }
}

module "filesystem-client" {
  source     = "git::https://github.com/canonical/filesystem-charms//charms/filesystem-client/terraform"
  model_uuid = data.juju_model.slurm.uuid
  base       = "ubuntu@26.04"
  channel    = "latest/stable"

  config = {
    mountpoint = "/scratch"
    noexec     = "true"
  }
}

resource "juju_integration" "filesystem_client_to_nfs_server_proxy" {
  model_uuid = data.juju_model.slurm.uuid

  application {
    name     = module.filesystem-client.application.name
    endpoint = module.filesystem-client.requires.filesystem
  }

  application {
    name     = module.nfs-server-proxy.application.name
    endpoint = module.nfs-server-proxy.provides.filesystem
  }
}
