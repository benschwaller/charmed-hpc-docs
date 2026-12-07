---
myst:
  html_meta:
    description: Learn how to integrate an existing NFS or CephFS filesystem with a Charmed HPC cluster using the nfs-server-proxy and cephfs-server-proxy charms.
relatedlinks: "[filesystem-charms&#32;repository](https://github.com/canonical/filesystem-charms)"
---

(howto-deploy-filesystem-integrate-existing)=
# How to integrate an existing filesystem

The [`filesystem-client`](https://charmhub.io/filesystem-client) charm mounts shared filesystems on
Charmed HPC cluster nodes. When your NFS or CephFS server is managed outside Juju, use a proxy
charm to make the server available to `filesystem-client` through a Juju integration.

This guide shows you how to deploy and configure `nfs-server-proxy` or `cephfs-server-proxy`,
integrate the proxy with `filesystem-client`, and mount the filesystem on cluster nodes.

## Why use a proxy charm?

Juju charms exchange connection information through integrations. An externally managed filesystem
server is not a Juju application, so it cannot provide the `filesystem` endpoint that
`filesystem-client` expects.

A [proxy charm](https://canonical.com/juju/docs/juju-cli/latest/reference/charm/#proxy-charm)
represents the external server in your Juju model. You configure the proxy with the server's
connection details, and it provides those details to `filesystem-client` through the `filesystem`
endpoint. The external server continues to provide the storage; the proxy only supplies the
information needed to mount it.

Choose the proxy that matches your filesystem:

:::{list-table}
:header-rows: 1
:widths: 15 30 55

* - Filesystem
  - Proxy charm
  - Required connection information
* - NFS
  - [`nfs-server-proxy`](https://charmhub.io/nfs-server-proxy)
  - Server hostname, exported path, and optionally the port.
* - CephFS
  - [`cephfs-server-proxy`](https://charmhub.io/cephfs-server-proxy)
  - Cluster FSID, filesystem name and exported path, MON node hostnames, and cephx credentials.

:::

:::{admonition} Terraform modules available
:class: note

If you plan on using Terraform to handle your deployment, we also provide Terraform modules to setup a
cloud managed NFS server on the [`charmed-hpc-terraform`][hpc-tf] repository, with
[examples][nfs-tf-examples] on how to deploy the modules.
:::

[hpc-tf]: https://github.com/canonical/charmed-hpc-terraform
[nfs-tf-examples]: https://github.com/canonical/charmed-hpc-terraform/blob/main/examples

## Prerequisites

- A Juju model containing the application on whose units you want to mount the filesystem. The
  examples in this guide use the `sackd` and `slurmd` applications from a
  [Slurm cluster](#howto-deploy-deploy-slurm).
- The [Juju CLI client](https://documentation.ubuntu.com/juju/latest/user/howto/manage-juju/) installed on your machine.
- _Optional_: If you're using Terraform, then the [Juju Terraform provider](https://canonical.com/juju/docs/terraform-provider-juju/2.3/).

## Deploy an NFS proxy

Use [`nfs-server-proxy`](https://charmhub.io/nfs-server-proxy) to represent an external NFS server
in your Juju model.

To integrate with an external NFS server, you will require:
- An externally managed NFS server.
- The server's hostname.
- The exported path.
- (optional) the port.

Each public cloud has its own procedure to deploy a public NFS server. Provided here are links to
the set up procedures on a few well-known public clouds.

::::{grid} 1 1 2 3

:::{grid-item-card} Amazon Web Services
:link: https://docs.aws.amazon.com/filegateway/latest/files3/nfs-fileshare-quickstart-settings.html
:link-alt: docs.aws.amazon.com
Set up information.
:::

:::{grid-item-card} Microsoft Azure
:link: https://learn.microsoft.com/en-us/azure/storage/files/storage-files-quick-create-use-linux
:link-alt: learn.microsoft.com
Set up information.
:::

:::{grid-item-card} Google Cloud Platform
:link: https://cloud.google.com/filestore/docs/create-instance-gcloud
:link-alt: cloud.google.com
Set up information.
:::
::::

However, if only a minimal server for testing is necessary, a small NFS server can be set up with LXD.

::::{dropdown} Deploy an NFS server on LXD

First, launch a virtual machine using [LXD](https://canonical.com/lxd):

:::{code-block} shell
$ snap install lxd
$ lxd init --auto
$ lxc launch ubuntu:26.04 nfs-server --vm
$ lxc shell nfs-server
:::

Inside the LXD virtual machine, set up an NFS kernel server that exports
a `/data` directory:

:::{code-block} shell
apt update && apt upgrade
apt install nfs-kernel-server
mkdir -p /data
cat << 'EOF' > /etc/exports
/srv     *(ro,sync,subtree_check)
/data    *(rw,sync,no_subtree_check,no_root_squash)
EOF
exportfs -a
systemctl restart nfs-kernel-server
:::

:::{admonition} Verification
:class: note

You can verify if the NFS server is exporting the desired directories
by using the command `showmount -e localhost`{l=shell} while inside the LXD virtual machine.
:::

Grab the network address of the LXD virtual machine and exit the current shell session:

:::{code-block} shell
hostname -I
exit
:::

::::


After gathering all the required information, you can deploy the `nfs-server-proxy` charm in order to
expose the externally managed server inside a Juju model.

:::::{tab-set}

::::{tab-item} CLI
:sync: cli

:::{code-block} shell
juju deploy nfs-server-proxy \
  --base ubuntu@26.04 \
  --channel latest/stable \
  --config hostname=<server hostname> \
  --config path=<exported path> \
  --config port=<server port>
:::

To require clients to mount the share using NFSv4, also set the `force-v4` configuration option:

:::{code-block} shell
juju deploy nfs-server-proxy \
  --base ubuntu@26.04 \
  --channel latest/stable \
  --config hostname=<server hostname> \
  --config path=<exported path> \
  --config port=<server port> \
  --config force-v4=true
:::

::::

::::{tab-item} Terraform
:sync: terraform

First, create the Terraform configuration file _{{ nfs_server_proxy_tf_file }}_ using
`mkdir`{l=shell} and `touch`{l=shell}:

:::{code-block} shell
mkdir nfs-server-proxy
touch nfs-server-proxy/main.tf
:::

Now open _{{ nfs_server_proxy_tf_file }}_ in a text editor and add the Juju Terraform provider to
your configuration:

:::{literalinclude} /reuse/howto/deploy/filesystem/nfs-server-proxy.tf
:caption: {{ nfs_server_proxy_tf_file }}
:language: terraform
:lines: 1-8
:::

Next, add a reference to the existing Juju model containing your Slurm cluster:

:::{literalinclude} /reuse/howto/deploy/filesystem/nfs-server-proxy.tf
:caption: {{ nfs_server_proxy_tf_file }}
:language: terraform
:lines: 10-13
:::

Now add the `nfs-server-proxy` module, setting the configuration options for your external NFS
server. To require clients to mount the share using NFSv4, also add `force-v4 = "true"` to the
`config` map:

:::{literalinclude} /reuse/howto/deploy/filesystem/nfs-server-proxy.tf
:caption: {{ nfs_server_proxy_tf_file }}
:language: terraform
:lines: 15-26
:::

Then add the `filesystem-client` module, setting `mountpoint` to the path that the filesystem will
be mounted onto:

:::{literalinclude} /reuse/howto/deploy/filesystem/nfs-server-proxy.tf
:caption: {{ nfs_server_proxy_tf_file }}
:language: terraform
:lines: 28-38
:::

Finally, integrate `filesystem-client` with the proxy charm on the `filesystem` endpoint:

:::{literalinclude} /reuse/howto/deploy/filesystem/nfs-server-proxy.tf
:caption: {{ nfs_server_proxy_tf_file }}
:language: terraform
:lines: 40-52
:::

You can expand the dropdown below to see the full Terraform configuration file before applying it.
Now use the `terraform`{l=shell} command to apply your configuration:

:::{code-block} shell
terraform -chdir=nfs-server-proxy init
terraform -chdir=nfs-server-proxy apply -auto-approve
:::

:::{dropdown} Full _{{ nfs_server_proxy_tf_file }}_ Terraform configuration file
:::{literalinclude} /reuse/howto/deploy/filesystem/nfs-server-proxy.tf
:caption: {{ nfs_server_proxy_tf_file }}
:language: terraform
:::
:::

::::

:::::

## Deploy a CephFS proxy

Use [`cephfs-server-proxy`](https://charmhub.io/cephfs-server-proxy) to represent an external
CephFS filesystem in your Juju model. CephFS is a POSIX-compliant file system interface that runs
on top of a Ceph storage cluster.

To integrate with an external CephFS share, you will require:

- The unique identifier of the cluster (commonly known as the FSID).
- The name of the filesystem within the Ceph cluster.
- The exported path of the filesystem.
- The list of hostnames for MON nodes of the Ceph cluster.
- The username with permissions to access the filesystem.
- The cephx key for the username.

If your Ceph cluster is deployed in the same Juju model as your cluster, you do not need a proxy
charm. See {ref}`howto-deploy-filesystem-cephfs` for how to integrate `filesystem-client` directly
with the `ceph-fs` charm.

If only a minimal Ceph cluster for testing is necessary, one can be set up with LXD.

::::{dropdown} Deploy a Ceph cluster on LXD

Here, a Ceph cluster will be set up using [MicroCeph](https://canonical.com/ceph/docs/stable/),
a tool that simplifies deployment and management of Ceph storage,
in both standalone and charmed environments, using Juju.

First, launch a virtual machine using [LXD](https://canonical.com/lxd):

:::{code-block} shell
snap install lxd
lxd init --auto
lxc launch ubuntu:26.04 cephfs-server --vm
lxc shell cephfs-server
:::

Inside the LXD virtual machine, set up MicroCeph to export a Ceph filesystem.

:::{code-block} shell
# Setup environment
ln -s /bin/true /usr/local/bin/udevadm
apt-get -y update
apt-get -y install ceph-common jq
snap install microceph --channel tentacle/stable

# Bootstrap Microceph
microceph cluster bootstrap

# Add a storage disk to Microceph
microceph disk add loop,2G,3
:::

We will create two new disk pools, then
assign the two pools to a new filesystem with the name `cephfs`.

:::{code-block} shell
# Create a new data pool for our filesystem
microceph.ceph osd pool create cephfs_data

# and a metadata pool for the same filesystem
microceph.ceph osd pool create cephfs_metadata

# Create a new filesystem that uses the two created data pools
microceph.ceph fs new cephfs cephfs_metadata cephfs_data
:::

We will also use `fs-client` as the username for the
clients, and expose the whole directory tree (`/`) in read-write mode (`rw`).

:::{code-block} shell
microceph.ceph fs authorize cephfs client.fs-client / rw
:::

:::{admonition} Verification
:class: note

You can verify if the CephFS server is working correctly by using the command
`microceph.ceph fs status cephfs` while inside the LXD virtual machine.
:::

To gather the required information for proxying the externally managed Ceph filesystem:

:::{code-block} shell
export HOST=$(hostname -I | tr -d '[:space:]'):6789
export FSID=$(microceph.ceph -s -f json | jq -r '.fsid')
export CLIENT_KEY=$(microceph.ceph auth print-key client.fs-client)
:::

Print the required information for reference and then exit the current shell session:

:::{code-block} shell
echo $HOST
echo $FSID
echo $CLIENT_KEY
exit
:::

::::

Having collected all the required information, you can deploy the `cephfs-server-proxy` charm to
expose the externally managed Ceph filesystem inside a Juju model.

:::::{tab-set}

::::{tab-item} CLI
:sync: cli

:::{code-block} shell
juju deploy cephfs-server-proxy \
  --base ubuntu@26.04 \
  --channel latest/stable \
  --config fsid=<value of $FSID> \
  --config sharepoint=cephfs:/ \
  --config monitor-hosts="<value of $HOST>" \
  --config auth-info=fs-client:<value of $CLIENT_KEY>
:::

::::

::::{tab-item} Terraform
:sync: terraform

First, create the Terraform configuration file _{{ cephfs_server_proxy_tf_file }}_ using
`mkdir`{l=shell} and `touch`{l=shell}:

:::{code-block} shell
mkdir cephfs-server-proxy
touch cephfs-server-proxy/main.tf
:::

Now open _{{ cephfs_server_proxy_tf_file }}_ in a text editor and add the Juju Terraform provider to
your configuration:

:::{literalinclude} /reuse/howto/deploy/filesystem/cephfs-server-proxy.tf
:caption: {{ cephfs_server_proxy_tf_file }}
:language: terraform
:lines: 1-8
:::

Next, add a reference to the existing Juju model containing your Slurm cluster:

:::{literalinclude} /reuse/howto/deploy/filesystem/cephfs-server-proxy.tf
:caption: {{ cephfs_server_proxy_tf_file }}
:language: terraform
:lines: 10-13
:::

Now add the `cephfs-server-proxy` module, setting the configuration options gathered from your Ceph
cluster:

:::{literalinclude} /reuse/howto/deploy/filesystem/cephfs-server-proxy.tf
:caption: {{ cephfs_server_proxy_tf_file }}
:language: terraform
:lines: 15-27
:::

Then add the `filesystem-client` module, setting `mountpoint` to the path that the filesystem will
be mounted onto:

:::{literalinclude} /reuse/howto/deploy/filesystem/cephfs-server-proxy.tf
:caption: {{ cephfs_server_proxy_tf_file }}
:language: terraform
:lines: 29-39
:::

Finally, integrate `filesystem-client` with the proxy charm on the `filesystem` endpoint:

:::{literalinclude} /reuse/howto/deploy/filesystem/cephfs-server-proxy.tf
:caption: {{ cephfs_server_proxy_tf_file }}
:language: terraform
:lines: 41-53
:::

You can expand the dropdown below to see the full Terraform configuration file before applying it.
Now use the `terraform`{l=shell} command to apply your configuration:

:::{code-block} shell
terraform -chdir=cephfs-server-proxy init
terraform -chdir=cephfs-server-proxy apply -auto-approve
:::

:::{dropdown} Full _{{ cephfs_server_proxy_tf_file }}_ Terraform configuration file
:::{literalinclude} /reuse/howto/deploy/filesystem/cephfs-server-proxy.tf
:caption: {{ cephfs_server_proxy_tf_file }}
:language: terraform
:::
:::

::::

:::::

## Deploy the filesystem-client

To add the `filesystem-client` charm, which mounts a shared filesystem to the cluster nodes:

:::{code-block} shell
juju deploy filesystem-client \
  --base ubuntu@26.04 \
  --channel latest/stable \
  --config mountpoint=/scratch \
  --config noexec=true
:::

The `mountpoint` configuration represents the path that the filesystem will be mounted onto.

:::{include} /reuse/howto/deploy/filesystem/one-filesystem-per-client-note.txt
:::

:::{include} /reuse/howto/deploy/filesystem/lxd-container-warning.txt
:::

:::{include} /reuse/howto/deploy/filesystem/mount-on-nodes.txt
:::

## Integrate `filesystem-client` with the proxy

After deploying the proxy and `filesystem-client`, integrate them on the `filesystem` endpoint.
Use the command for your filesystem:

:::::{tab-set}

::::{tab-item} NFS
:sync: nfs

:::{code-block} shell
juju integrate filesystem-client:filesystem nfs-server-proxy:filesystem
:::

::::

::::{tab-item} CephFS
:sync: cephfs

:::{code-block} shell
juju integrate filesystem-client:filesystem cephfs-server-proxy:filesystem
:::

::::

:::::

Afterwards, test that the filesystem is accessible to read and write from the `slurmd` application
machines:

:::{code-block} shell
juju ssh slurmd/0 -- touch /scratch/script.py
juju ssh slurmd/1 -- stat /scratch/script.py
:::

## Next steps

- {ref}`Deploy your own filesystem <howto-deploy-filesystem-deploy-own>` to have Juju deploy and
  manage a Lustre or CephFS filesystem for your cluster.
