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

data "juju_application" "ceph_fs" {
  model_uuid = data.juju_model.slurm.uuid
  name       = "ceph-fs"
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

resource "juju_integration" "filesystem_client_to_ceph_fs" {
  model_uuid = data.juju_model.slurm.uuid

  application {
    name     = module.filesystem-client.application.name
    endpoint = module.filesystem-client.requires.filesystem
  }

  application {
    name = data.juju_application.ceph_fs.name
  }
}
