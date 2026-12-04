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

module "lustre-server-proxy" {
  source     = "git::https://github.com/canonical/filesystem-charms//charms/lustre-server-proxy/terraform"
  model_uuid = data.juju_model.slurm.uuid
  base       = "ubuntu@26.04"
  channel    = "latest/edge"

  config = {
    mgs-nids = "<MGS NIDs>"
    fs-name  = "<filesystem name>"
  }
}

module "filesystem-client" {
  source     = "git::https://github.com/canonical/filesystem-charms//charms/filesystem-client/terraform"
  model_uuid = data.juju_model.slurm.uuid
  base       = "ubuntu@26.04"
  channel    = "latest/stable"

  config = {
    mountpoint    = "/scratch"
    enable-lustre = "true"
  }
}

resource "juju_integration" "filesystem_client_to_lustre_server_proxy" {
  model_uuid = data.juju_model.slurm.uuid

  application {
    name     = module.filesystem-client.application.name
    endpoint = module.filesystem-client.requires.filesystem
  }

  application {
    name     = module.lustre-server-proxy.application.name
    endpoint = module.lustre-server-proxy.provides.filesystem
  }
}
