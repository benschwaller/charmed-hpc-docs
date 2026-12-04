---
myst:
  html_meta:
    description: Choose and deploy a shared filesystem for a Charmed HPC cluster, either by integrating an existing NFS, CephFS, or Lustre server through a proxy charm, or by deploying Lustre or CephFS with Juju.
---

(howto-deploy-filesystem)=
# Filesystems

Charmed HPC clusters use a shared filesystem to provide common storage, such as user home
directories and scratch space, across login and compute nodes. Compute nodes mount the filesystem
with the [`filesystem-client`](https://charmhub.io/filesystem-client) charm, regardless of which
filesystem is used or how it is provided.

Detailed steps for integrating a filesystem you already operate, and for deploying a new filesystem
with Juju.

## Choosing an approach

:::{list-table}
:header-rows: 1
:widths: 50 50

* - Use case & requirements
  - Recommended approach
* - __Existing storage__ : Your cluster must use an NFS, CephFS, or Lustre filesystem that already
    exists and is not managed by Juju, such as a storage appliance, a cloud provider's managed
    filesystem service, or a separately administered site filesystem.
  - {ref}`Use an existing filesystem <howto-deploy-filesystem-use-existing>`
* - __New parallel filesystem__ : Your cluster requires high-throughput, scalable storage for
    data-intensive workloads, and you want Juju to deploy and manage the filesystem servers.
  - {ref}`Deploy Lustre <howto-deploy-filesystem-lustre>`
* - __New general-purpose filesystem__ : Your cluster requires general-purpose shared storage, and
    you want Juju to deploy and manage the filesystem servers.
  - {ref}`Deploy CephFS <howto-deploy-filesystem-cephfs>`

:::

:::{admonition} Shared storage for Slurm controller high availability
:class: note

Running the Slurm controller in {ref}`high availability <explanation-high-availability>` requires a
shared `StateSaveLocation`, which has different requirements from general cluster storage: it is
latency-sensitive rather than throughput-sensitive, and is written by the `slurmctld` units rather
than by jobs.

Any of the approaches above can provide it, but choose and size the filesystem for low latency, and
use a filesystem dedicated to the controllers rather than the one mounted by compute nodes, so that
I/O-intensive jobs cannot affect controller responsiveness. See
{ref}`explanation-slurmctld-high-availability-state-save-location` and
{ref}`howto-manage-single-slurmctld-to-high-availability`.
:::

## Guides

- {ref}`Use an existing filesystem <howto-deploy-filesystem-use-existing>`
- {ref}`Deploy Lustre <howto-deploy-filesystem-lustre>`
- {ref}`Deploy CephFS <howto-deploy-filesystem-cephfs>`

:::{toctree}
:titlesonly:
:maxdepth: 1
:hidden:

Use an existing filesystem <use-existing>
Deploy Lustre <lustre>
Deploy CephFS <cephfs>
:::
