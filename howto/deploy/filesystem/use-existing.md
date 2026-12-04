---
myst:
  html_meta:
    description: Learn how to integrate an existing NFS, CephFS, or Lustre filesystem with a Charmed HPC cluster using the nfs-server-proxy, cephfs-server-proxy, and lustre-server-proxy charms.
relatedlinks: "[filesystem-charms&#32;repository](https://github.com/canonical/filesystem-charms)"
---

(howto-deploy-filesystem-use-existing)=
# How to use an existing filesystem

Charmed HPC allows automatic integration with shared filesystems using the
[filesystem-client](https://charmhub.io/filesystem-client) charm. This how-to guide shows you how to
deploy `filesystem-client` to integrate with externally managed shared filesystems.

If you want Juju to deploy and manage the filesystem servers themselves, see
{ref}`howto-deploy-filesystem-lustre` or {ref}`howto-deploy-filesystem-cephfs` instead.

:::{admonition} Terraform modules available
:class: note

If you plan on using Terraform to handle your deployment, we also provide Terraform modules to setup a
cloud managed NFS server on the [`charmed-hpc-terraform`][hpc-tf] repository, with
[examples][nfs-tf-examples] on how to deploy the modules.
:::

[hpc-tf]: https://github.com/canonical/charmed-hpc-terraform
[nfs-tf-examples]: https://github.com/canonical/charmed-hpc-terraform/blob/main/examples

## Prerequisites

- A [Slurm cluster](#howto-deploy-deploy-slurm).
- The [Juju CLI client](https://documentation.ubuntu.com/juju/latest/user/howto/manage-juju/) installed on your machine.
- _Optional_: If you're using Terraform, then the [Juju Terraform provider](https://canonical.com/juju/docs/terraform-provider-juju/2.3/).

## Deploy an external filesystem server

External servers that provide a shared filesystem cannot be integrated directly. Instead,
we can use a [proxy charm](https://canonical.com/juju/docs/juju-cli/latest/reference/charm/#proxy-charm) in order to expose
the required information to applications managed by Juju.

:::::::{tab-set}

::::::{tab-item} NFS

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

::::::

::::::{tab-item} CephFS

CephFS is a POSIX-compliant file system interface that runs on top of a Ceph storage cluster.

To integrate with an external CephFS share, you will require:
 - The unique identifier of the cluster (commonly known as fsid).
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

::::::

::::::{tab-item} Lustre

Lustre is an open source parallel distributed filesystem designed for high-performance computing.
For an explanation of Lustre and its terminology, see the
{ref}`Lustre explanation page <explanation-lustre>`.

To integrate with an external Lustre filesystem, you will require:
 - An externally managed Lustre filesystem, such as a storage appliance or a separately
   administered site filesystem.
 - The list of MGS NIDs (LNet network identifiers) for the filesystem.
 - The name of the filesystem exported by the Lustre cluster.

A NID identifies a Lustre service endpoint on an LNet network and takes the form
`<address>@<lnet-network>`, for example `192.168.227.11@tcp1`. Obtain the MGS NIDs and the
filesystem name from the administrator of the Lustre filesystem. On a Lustre client that already
mounts the filesystem, both values can also be read from the existing mount: the mount source has
the form `<mgs-nids>:/<fs-name>`, with multiple NIDs separated by colons.

:::{admonition} Lustre client support and LNet configuration
:class: important

Mounting Lustre requires the `enable-lustre=true` configuration on `filesystem-client`, which
installs the Lustre client packages and configures LNet. Without it, `filesystem-client` blocks with
the message `mounting a lustre filesystem requires setting the 'enable-lustre' config to true`.

`filesystem-client` must also be able to reach the external filesystem over a common LNet network.
By default it configures a `tcp` network on the interface providing the default route, and an
`o2ib` network on any detected RDMA interfaces. If the external filesystem's NIDs use an LNet
network that auto-detection does not produce, such as `tcp1` or `o2ib1`, set the `lnet-networks`
configuration option to match. See {ref}`explanation-lustre-lnet-configuration` for the syntax and
for how to determine a compatible configuration.
:::

Having collected all the required information, you can deploy the `lustre-server-proxy` charm to
expose the externally managed Lustre filesystem inside a Juju model.

:::::{tab-set}

::::{tab-item} CLI
:sync: cli

:::{code-block} shell
juju deploy lustre-server-proxy \
  --base ubuntu@26.04 \
  --channel latest/edge \
  --config mgs-nids="<MGS NIDs>" \
  --config fs-name=<filesystem name>
:::

The `mgs-nids` configuration takes a space-separated list of NIDs. For example, for a filesystem
named `lustrefs` with two MGS NIDs:

:::{code-block} shell
juju deploy lustre-server-proxy \
  --base ubuntu@26.04 \
  --channel latest/edge \
  --config mgs-nids="192.168.227.11@tcp1 192.168.227.12@tcp1" \
  --config fs-name=lustrefs
:::

The charm reports `No configured mgs-nids` or `No configured fs-name` until both options are set.

::::

::::{tab-item} Terraform
:sync: terraform

First, create the Terraform configuration file _{{ lustre_server_proxy_tf_file }}_ using
`mkdir`{l=shell} and `touch`{l=shell}:

:::{code-block} shell
mkdir lustre-server-proxy
touch lustre-server-proxy/main.tf
:::

Now open _{{ lustre_server_proxy_tf_file }}_ in a text editor and add the Juju Terraform provider to
your configuration:

:::{literalinclude} /reuse/howto/deploy/filesystem/lustre-server-proxy.tf
:caption: {{ lustre_server_proxy_tf_file }}
:language: terraform
:lines: 1-8
:::

Next, add a reference to the existing Juju model containing your Slurm cluster:

:::{literalinclude} /reuse/howto/deploy/filesystem/lustre-server-proxy.tf
:caption: {{ lustre_server_proxy_tf_file }}
:language: terraform
:lines: 10-13
:::

Now add the `lustre-server-proxy` module, setting `mgs-nids` to a space-separated list of the MGS
NIDs and `fs-name` to the name of the exported filesystem:

:::{literalinclude} /reuse/howto/deploy/filesystem/lustre-server-proxy.tf
:caption: {{ lustre_server_proxy_tf_file }}
:language: terraform
:lines: 15-25
:::

Then add the `filesystem-client` module, setting `mountpoint` to the path that the filesystem will
be mounted onto and `enable-lustre` to `true`:

:::{literalinclude} /reuse/howto/deploy/filesystem/lustre-server-proxy.tf
:caption: {{ lustre_server_proxy_tf_file }}
:language: terraform
:lines: 27-37
:::

Finally, integrate `filesystem-client` with the proxy charm on the `filesystem` endpoint:

:::{literalinclude} /reuse/howto/deploy/filesystem/lustre-server-proxy.tf
:caption: {{ lustre_server_proxy_tf_file }}
:language: terraform
:lines: 39-51
:::

You can expand the dropdown below to see the full Terraform configuration file before applying it.
Now use the `terraform`{l=shell} command to apply your configuration:

:::{code-block} shell
terraform -chdir=lustre-server-proxy init
terraform -chdir=lustre-server-proxy apply -auto-approve
:::

:::{dropdown} Full _{{ lustre_server_proxy_tf_file }}_ Terraform configuration file
:::{literalinclude} /reuse/howto/deploy/filesystem/lustre-server-proxy.tf
:caption: {{ lustre_server_proxy_tf_file }}
:language: terraform
:::
:::

::::

:::::

::::::

:::::::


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

When integrating with an external Lustre filesystem, also set `enable-lustre=true`:

:::{code-block} shell
juju deploy filesystem-client \
  --base ubuntu@26.04 \
  --channel latest/stable \
  --config mountpoint=/scratch \
  --config enable-lustre=true
:::

:::{include} /reuse/howto/deploy/filesystem/one-filesystem-per-client-note.txt
:::

:::{include} /reuse/howto/deploy/filesystem/lxd-container-warning.txt
:::

:::{include} /reuse/howto/deploy/filesystem/mount-on-nodes.txt
:::

## Relate the filesystem client with the filesystem provider

Every filesystem provider can be integrated with the filesystem client using the
`filesystem` endpoint.

:::{code-block} shell
juju integrate filesystem-client:filesystem <filesystem-provider>:filesystem
:::

Afterwards, test that the filesystem is accessible to read and write from the `slurmd` application
machines:

:::{code-block} shell
juju ssh slurmd/0 -- touch /scratch/script.py
juju ssh slurmd/1 -- stat /scratch/script.py
:::

## Next steps

- {ref}`Deploy Lustre <howto-deploy-filesystem-lustre>` to have Juju deploy and manage a Lustre
  filesystem instead of integrating an existing one.
- {ref}`Deploy CephFS <howto-deploy-filesystem-cephfs>` to have Juju deploy and manage a Ceph
  cluster instead of integrating an existing one.
