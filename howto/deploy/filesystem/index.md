---
myst:
  html_meta:
    description: Deploy shared storage for a Charmed HPC cluster by integrating an existing NFS or CephFS server, or by deploying your own Lustre or CephFS filesystem with Juju.
---

(howto-deploy-filesystem)=
# Deploy Filesystems

Charmed HPC clusters use a shared filesystem to provide common storage, such as user home
directories and scratch space, across login and compute nodes. This section shows you how to set up shared storage for your cluster, either by deploying a new
Lustre or CephFS filesystem with Juju or by integrating an existing NFS or CephFS filesystem
through a proxy charm.

## Choosing an approach

:::{list-table}
:header-rows: 1
:widths: 50 50

* - Use case & requirements
  - Recommended approach
* - __Existing storage__ : You want to use an existing NFS or CephFS filesystem that is not managed by Juju, such as a cloud provider's managed filesystem service or a separately
    administered site filesystem.
  - {ref}`Integrate an existing filesystem <howto-deploy-filesystem-integrate-existing>`
* - __New filesystem__ : You want Juju to deploy and manage the filesystem servers. Choose Lustre
    for high-throughput, scalable storage for data-intensive workloads, or CephFS for
    general-purpose shared storage.
  - {ref}`Deploy your own filesystem <howto-deploy-filesystem-deploy-own>`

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

:::{toctree}
:titlesonly:
:maxdepth: 1
:hidden:

Integrate an existing filesystem <integrate-existing>
Deploy your own filesystem <deploy-own>
:::
