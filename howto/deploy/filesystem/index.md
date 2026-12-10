---
myst:
  html_meta:
    description: Deploy shared storage for a Charmed HPC cluster by integrating an existing NFS or CephFS server, or by deploying your own Lustre or CephFS filesystem with Juju.
---

(howto-deploy-filesystem)=
# Deploy a filesystem

Charmed HPC clusters use a shared filesystem for common storage, such as user home directories
and scratch space, on login and compute nodes. Deploy a new Lustre or CephFS filesystem with Juju,
or integrate an existing NFS or CephFS filesystem through a proxy charm.

## Choosing an approach

:::{list-table}
:header-rows: 1
:widths: 50 50

* - Use case & requirements
  - Recommended approach
* - __New filesystem__ : You want Juju to deploy and manage the filesystem servers. Choose Lustre
    for high-throughput, scalable storage for data-intensive workloads, or CephFS for
    general-purpose shared storage.
  - {ref}`Deploy your own filesystem <howto-deploy-filesystem-deploy-own>`
* - __Existing storage__ : You want to use an existing NFS or CephFS filesystem that is not managed by Juju, such as a cloud provider's managed filesystem service or a separately
    administered site filesystem.
  - {ref}`Integrate an existing filesystem <howto-deploy-filesystem-integrate-existing>`

:::

:::{admonition} Shared storage for Slurm controller high availability
:class: note

Running the Slurm controller in {ref}`high availability <explanation-high-availability>` requires a
shared `StateSaveLocation`. Unlike general cluster storage, this location is latency-sensitive
rather than throughput-sensitive, and `slurmctld` units write to it rather than jobs.

All of the approaches above can provide it. Choose and size the filesystem for low latency, and use
a filesystem dedicated to the controllers rather than the one mounted by compute nodes so that
I/O-intensive jobs cannot affect controller responsiveness. See
{ref}`explanation-slurmctld-high-availability-state-save-location` and
{ref}`howto-manage-single-slurmctld-to-high-availability`.
:::

:::{toctree}
:titlesonly:
:maxdepth: 1
:hidden:

Deploy your own filesystem <deploy-own>
Integrate an existing filesystem <integrate-existing>
:::
