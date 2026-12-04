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

module "cephfs-server-proxy" {
  source     = "git::https://github.com/canonical/filesystem-charms//charms/cephfs-server-proxy/terraform"
  model_uuid = data.juju_model.slurm.uuid
  base       = "ubuntu@26.04"
  channel    = "latest/stable"

  config = {
    fsid          = "<value of $FSID>"
    sharepoint    = "cephfs:/"
    monitor-hosts = "<value of $HOST>"
    auth-info     = "fs-client:<value of $CLIENT_KEY>"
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

resource "juju_integration" "filesystem_client_to_cephfs_server_proxy" {
  model_uuid = data.juju_model.slurm.uuid

  application {
    name     = module.filesystem-client.application.name
    endpoint = module.filesystem-client.requires.filesystem
  }

  application {
    name     = module.cephfs-server-proxy.application.name
    endpoint = module.cephfs-server-proxy.provides.filesystem
  }
}
