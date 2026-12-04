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

module "lustre-server" {
  source     = "git::https://github.com/canonical/lustre-server-operator//terraform"
  model_uuid = data.juju_model.slurm.uuid
  base       = "ubuntu@26.04"
  channel    = "2.17/candidate"
  units      = 2
}

module "filesystem-client" {
  source     = "git::https://github.com/canonical/filesystem-charms//charms/filesystem-client/terraform"
  model_uuid = data.juju_model.slurm.uuid
  base       = "ubuntu@26.04"
  channel    = "latest/stable"

  config = {
    mountpoint    = "/mnt/lustre"
    enable-lustre = "true"
  }
}

resource "juju_integration" "filesystem_client_to_lustre_server" {
  model_uuid = data.juju_model.slurm.uuid

  application {
    name     = module.filesystem-client.application.name
    endpoint = module.filesystem-client.requires.filesystem
  }

  application {
    name     = module.lustre-server.application.name
    endpoint = module.lustre-server.provides.filesystem
  }
}
