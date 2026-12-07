---
myst:
  html_meta:
    description: Learn how to deploy CephFS storage for a Charmed HPC cluster with MicroCeph or Charmed Ceph, and mount it on cluster nodes with the filesystem-client charm.
relatedlinks: "[Charmed&#32;Ceph&#32;documentation](https://ubuntu.com/ceph/docs), [CephFS&#32;documentation](https://docs.ceph.com/en/tentacle/cephfs/), [filesystem-charms&#32;repository](https://github.com/canonical/filesystem-charms)"
---

(howto-deploy-filesystem-cephfs)=
# How to deploy CephFS

This how-to guide shows you how to provide a CephFS shared filesystem for your Charmed HPC cluster
using Ceph deployed with Juju, and integrate it with cluster nodes via the `filesystem-client`
charm.

[CephFS](https://docs.ceph.com/en/tentacle/cephfs/) is a POSIX-compliant file system interface that
runs on top of a Ceph storage cluster. Because Ceph is deployed and managed by Juju in the same
model as your cluster, no proxy charm is required: `filesystem-client` integrates directly with the
`ceph-fs` charm.

To integrate with a Ceph cluster that is **not** managed by Juju, see
{ref}`howto-deploy-filesystem-integrate-existing` instead, which uses the `cephfs-server-proxy`
charm.

## Prerequisites

- A [Slurm cluster](#howto-deploy-deploy-slurm).
- The [Juju CLI client](https://documentation.ubuntu.com/juju/latest/user/howto/manage-juju/) installed on your machine.
- _Optional_: If you're using Terraform, then the [Juju Terraform provider](https://canonical.com/juju/docs/terraform-provider-juju/2.3/).

## Deploy Ceph

Charmed HPC does not provide its own Ceph charms. Deploy Ceph using the Canonical Ceph
documentation, then return to this guide to expose it as a filesystem and mount it.

Two deployment options are available, both of which provide CephFS through the `ceph-fs` charm.

:::{list-table}
:header-rows: 1
:widths: 30 70

* - Option
  - Use case
* - [MicroCeph](https://canonical.com/ceph/docs/stable/)
  - A single charm that simplifies deployment and management of Ceph storage. Suitable for small
    clusters, development, and testing.
* - [Charmed Ceph](https://ubuntu.com/ceph/docs)
  - A full Ceph deployment with separate `ceph-mon` and `ceph-osd` applications. Suitable for
    production deployments requiring independent scaling and placement of Ceph components.

:::

### Deploy with MicroCeph

For step-by-step instructions on deploying MicroCeph with `ceph-fs` and `filesystem-client`
alongside a Slurm cluster, see the
{ref}`Getting started with Charmed HPC <tutorial-getting-started-with-charmed-hpc>` tutorial, which
covers the whole sequence as part of building a cluster.

For MicroCeph installation and administration reference, see the
[MicroCeph documentation](https://canonical.com/ceph/docs/stable/).

### Deploy with Charmed Ceph

For deploying and operating a full Charmed Ceph cluster, including `ceph-mon`, `ceph-osd`, and
`ceph-fs`, see the [Charmed Ceph documentation](https://ubuntu.com/ceph/docs).

:::{admonition} Tested versions
:class: note

For the MicroCeph and `ceph-fs` channels and revisions verified with this release of Charmed HPC,
see the {ref}`release notes <release-notes-1-0-rc1>`.
:::

## Expose the filesystem with `ceph-fs`

Whichever Ceph deployment option you choose, the [`ceph-fs`](https://charmhub.io/ceph-fs) charm
exposes the Ceph cluster as a shared filesystem using CephFS, and provides the mount information
that `filesystem-client` requires.

Integrate `ceph-fs` with your Ceph deployment so that it can provide a filesystem. For example,
with MicroCeph:

:::{code-block} shell
juju integrate ceph-fs microceph
:::

## Deploy the `filesystem-client` charm

To mount the Ceph filesystem on cluster nodes, deploy the `filesystem-client` subordinate charm,
setting `mountpoint` to the desired mount path on each node:

:::::{tab-set}

::::{tab-item} CLI
:sync: cli

:::{code-block} shell
juju deploy filesystem-client \
  --base ubuntu@26.04 \
  --channel latest/stable \
  --config mountpoint=/scratch \
  --config noexec=true
:::

Then integrate with the `ceph-fs` application on the `filesystem` endpoint:

:::{code-block} shell
juju integrate filesystem-client:filesystem ceph-fs
:::

::::

::::{tab-item} Terraform
:sync: terraform

First, create the Terraform configuration file _{{ cephfs_tf_file }}_ using `mkdir`{l=shell} and
`touch`{l=shell}:

:::{code-block} shell
mkdir cephfs
touch cephfs/main.tf
:::

Now open _{{ cephfs_tf_file }}_ in a text editor and add the Juju Terraform provider to your
configuration:

:::{literalinclude} /reuse/howto/deploy/filesystem/cephfs.tf
:caption: {{ cephfs_tf_file }}
:language: terraform
:lines: 1-8
:::

Next, add references to the existing Juju model containing your Slurm cluster and to the deployed
`ceph-fs` application:

:::{literalinclude} /reuse/howto/deploy/filesystem/cephfs.tf
:caption: {{ cephfs_tf_file }}
:language: terraform
:lines: 10-18
:::

Now add the `filesystem-client` module, setting `mountpoint` to the path that the filesystem will be
mounted onto:

:::{literalinclude} /reuse/howto/deploy/filesystem/cephfs.tf
:caption: {{ cephfs_tf_file }}
:language: terraform
:lines: 20-30
:::

Finally, integrate `filesystem-client` with `ceph-fs` on the `filesystem` endpoint:

:::{literalinclude} /reuse/howto/deploy/filesystem/cephfs.tf
:caption: {{ cephfs_tf_file }}
:language: terraform
:lines: 32-42
:::

You can expand the dropdown below to see the full Terraform configuration file before applying it.
Now use the `terraform`{l=shell} command to apply your configuration:

:::{code-block} shell
terraform -chdir=cephfs init
terraform -chdir=cephfs apply -auto-approve
:::

:::{dropdown} Full _{{ cephfs_tf_file }}_ Terraform configuration file
:::{literalinclude} /reuse/howto/deploy/filesystem/cephfs.tf
:caption: {{ cephfs_tf_file }}
:language: terraform
:::
:::

::::

:::::

:::{include} /reuse/howto/deploy/filesystem/one-filesystem-per-client-note.txt
:::

:::{include} /reuse/howto/deploy/filesystem/lxd-container-warning.txt
:::

:::{include} /reuse/howto/deploy/filesystem/mount-on-nodes.txt
:::

CephFS will then be mounted at the path defined in the `mountpoint` configuration, here `/scratch`,
on each node. Confirm this by running `juju status`{l=shell} and checking that the
`filesystem-client` units report `Mounted filesystem at '/scratch'`.

Confirm the filesystem is usable for reading and writing from the `slurmd` application machines:

:::{code-block} shell
juju ssh slurmd/0 -- touch /scratch/script.py
juju ssh slurmd/1 -- stat /scratch/script.py
:::

## Next steps

- {ref}`Deploy Lustre <howto-deploy-filesystem-lustre>` if your workloads require a parallel
  filesystem for high-throughput I/O.
- {ref}`Integrate an existing filesystem <howto-deploy-filesystem-integrate-existing>` to use a Ceph
  cluster that is not managed by Juju.
