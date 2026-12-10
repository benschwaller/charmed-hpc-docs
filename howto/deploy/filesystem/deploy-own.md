---
myst:
  html_meta:
    description: Learn how to deploy a Lustre or CephFS shared filesystem with Juju for a Charmed HPC cluster and mount it on cluster nodes with filesystem-client.
relatedlinks: "[Lustre&#32;wiki](https://wiki.lustre.org/), [Lustre&#32;manual](https://doc.lustre.org/lustre_manual.xhtml), [lustre-server-operator&#32;repository](https://github.com/canonical/lustre-server-operator), [Charmed&#32;Ceph&#32;documentation](https://ubuntu.com/ceph/docs), [CephFS&#32;documentation](https://docs.ceph.com/en/tentacle/cephfs/), [filesystem-charms&#32;repository](https://github.com/canonical/filesystem-charms)"
---

(howto-deploy-filesystem-deploy-own)=
# How to deploy your own filesystem

Deploy a shared filesystem for your Charmed HPC cluster with Juju and mount it on cluster nodes
with the `filesystem-client` charm. Choose Lustre for high-throughput parallel storage or CephFS
for general-purpose shared storage.

To use an NFS or CephFS filesystem that is not managed by Juju, see
{ref}`howto-deploy-filesystem-integrate-existing` instead.

(howto-deploy-filesystem-lustre)=
(howto-deploy-deploy-lustre)=
## Deploy Lustre

Deploy the Lustre parallel filesystem in your Charmed HPC cluster using the `lustre-server` charm,
and integrate it with compute nodes via the `filesystem-client` charm.

See the {ref}`Lustre explanation page <explanation-lustre>` for background on Lustre, how Charmed
HPC provides it through the `lustre-server` charm, and related terminology.

### Prerequisites

- The [Juju CLI client](https://documentation.ubuntu.com/juju/latest/user/howto/manage-juju/) installed on your machine.
- Secure boot **disabled** on target machines, as the charm builds DKMS kernel modules.
- _Optional_: If you're using Terraform, then the [Juju Terraform provider](https://canonical.com/juju/docs/terraform-provider-juju/2.3/).

(howto-deploy-deploy-lustre-server)=
### Deploy the `lustre-server` charm

A Lustre deployment requires at least two `lustre-server` units:

- One combined Management Server and Metadata Server (MGS+MDS).
- One or more Object Storage Servers (OSS).

Deploy `lustre-server` with the total number of units (MGS+MDS and OSS):

:::{code-block} shell
juju deploy lustre-server \
  --channel 2.17/candidate \
  --num-units <number-of-units>
:::

Assign unit roles by attaching storage. The examples use the `loop` storage pool, which is suitable
for testing only. For production, replace it with an [appropriate Juju storage pool](https://canonical.com/juju/docs/juju-cli/latest/reference/storage/#storage-pool)
and choose capacities for the filesystem workload.

The MGS+MDS role uses mirrored storage. Use an even number of volumes, such as 2, 4, or 6.
Available capacity is approximately half the total volume capacity, so four 1GB volumes provide
about 2GB of usable capacity. To configure unit `lustre-server/0` as the combined MGS+MDS, attach
storage to its `mgt-mdt` endpoint:

:::{code-block} shell
juju add-storage lustre-server/0 mgt-mdt=loop,4,1G
:::

This creates four 1GB volumes for `mgt-mdt`.

The OSS role uses RAIDZ2 storage. Use at least three volumes. Available capacity is approximately
the total volume capacity minus the capacity of two volumes, so six 1GB volumes provide about 4GB
of usable capacity. To configure `lustre-server/1` as an OSS, attach storage to its `ost` endpoint:

:::{code-block} shell
juju add-storage lustre-server/1 ost=loop,6,1G
:::

This creates six 1GB volumes for `ost`.

Repeat the `juju add-storage` command for each additional unit that should act as an OSS.

(howto-deploy-deploy-lustre-terraform)=
#### Deploy with Terraform

Use the `lustre-server` Terraform module in the
[`lustre-server-operator`](https://github.com/canonical/lustre-server-operator/tree/main/terraform)
repository instead of the `juju deploy`{l=shell} command above.

First, create the Terraform configuration file _{{ lustre_tf_file }}_ using `mkdir`{l=shell} and
`touch`{l=shell}:

:::{code-block} shell
mkdir lustre
touch lustre/main.tf
:::

Now open _{{ lustre_tf_file }}_ in a text editor and add the Juju Terraform provider to your
configuration:

:::{literalinclude} /reuse/howto/deploy/filesystem/lustre-server.tf
:caption: {{ lustre_tf_file }}
:language: terraform
:lines: 1-8
:::

Next, add a reference to the existing Juju model containing your Slurm cluster:

:::{literalinclude} /reuse/howto/deploy/filesystem/lustre-server.tf
:caption: {{ lustre_tf_file }}
:language: terraform
:lines: 10-13
:::

Now add the `lustre-server` module, setting `units` to the total number of units (MGS+MDS and OSS):

:::{literalinclude} /reuse/howto/deploy/filesystem/lustre-server.tf
:caption: {{ lustre_tf_file }}
:language: terraform
:lines: 15-21
:::

To deploy with a custom LNet configuration, add `lnet-networks` to a `config` map on the module. See
{ref}`howto-deploy-deploy-lustre-custom-lnet` below.

Then add the `filesystem-client` module, setting `mountpoint` to the desired Lustre mount path and
`enable-lustre` to `true`:

:::{literalinclude} /reuse/howto/deploy/filesystem/lustre-server.tf
:caption: {{ lustre_tf_file }}
:language: terraform
:lines: 23-33
:::

Finally, integrate `filesystem-client` with `lustre-server` on the `filesystem` endpoint:

:::{literalinclude} /reuse/howto/deploy/filesystem/lustre-server.tf
:caption: {{ lustre_tf_file }}
:language: terraform
:lines: 35-46
:::

Review the full Terraform configuration file in the dropdown below, then apply it with the
`terraform`{l=shell} command:

:::{code-block} shell
terraform -chdir=lustre init
terraform -chdir=lustre apply -auto-approve
:::

:::{dropdown} Full _{{ lustre_tf_file }}_ Terraform configuration file
:::{literalinclude} /reuse/howto/deploy/filesystem/lustre-server.tf
:caption: {{ lustre_tf_file }}
:language: terraform
:::
:::

:::{admonition} Storage must still be attached with the Juju CLI
:class: important

The `lustre-server` Terraform module does not attach storage. Storage attachment determines unit
roles. After applying the configuration, assign unit roles with the `juju add-storage`{l=shell}
commands shown above. Otherwise, no unit takes the MGS+MDS or OSS role and the filesystem is never
created.
:::

(howto-deploy-deploy-lustre-custom-lnet)=
#### Deploy with custom LNet configuration

By default, the charm configures a `tcp` LNet network on the interface that provides the default route. If it detects RDMA interfaces, it also configures them as a multi-rail `o2ib` network.

Set `lnet-networks` when you deploy `lustre-server` if you need to override the default, for
example to select specific interfaces or exclude an automatically detected interface. For help
planning the network configuration, see {ref}`LNet configuration <explanation-lustre-lnet-configuration>`
and the [Lustre Operations Manual](https://doc.lustre.org/lustre_manual.xhtml#understandinglustrenetworking).

Set this option only during the initial deployment. The charm does not apply changes to
`lnet-networks` after deployment.

The option accepts comma-separated network definitions in the format `<name>(<iface>[,<iface>...])`. For example, the following command configures `tcp` on `eth0` and a multi-rail `o2ib0` network on `ib0` and `ib1`:

:::{code-block} shell
juju deploy lustre-server \
  --channel 2.17/candidate \
  --config lnet-networks="tcp(eth0),o2ib0(ib0,ib1)" \
  --num-units <number-of-units>
:::

### Deploy the `filesystem-client` charm

To mount the Lustre filesystem on client nodes, deploy the `filesystem-client` subordinate charm
with `mountpoint` set to the desired Lustre mount path on each client and `enable-lustre` set to
`true`.

If `lustre-server` was deployed with a
{ref}`custom LNet configuration <howto-deploy-deploy-lustre-custom-lnet>`, also provide a
compatible `--config lnet-networks` flag when deploying `filesystem-client`. See the
{ref}`LNet configuration explanation <explanation-lustre-lnet-configuration>` to determine a
compatible configuration.

:::{code-block} shell
juju deploy filesystem-client \
  --channel latest/stable \
  --config mountpoint="/mnt/lustre" \
  --config enable-lustre=true
:::

Then integrate `filesystem-client` with the `lustre-server` application on the `filesystem` endpoint:

:::{code-block} shell
juju integrate filesystem-client:filesystem lustre-server:filesystem
:::

:::{include} /reuse/howto/deploy/filesystem/one-filesystem-per-client-note.txt
:::

:::{include} /reuse/howto/deploy/filesystem/lxd-container-warning.txt
:::

Integrate each deployed primary charm with `filesystem-client` on the `juju-info` endpoint to
mount Lustre. For example, to mount it on all `slurmd` compute nodes in a Slurm cluster deployment:

:::{code-block} shell
juju integrate filesystem-client:juju-info slurmd:juju-info
:::

`filesystem-client` then mounts Lustre at the path defined in `mountpoint`, here `/mnt/lustre`, on
each compute node. Run `juju status`{l=shell} and check that the output resembles the following:

:::{terminal}
:scroll:

juju status

Model   Controller    Cloud/Region         Version  SLA          Timestamp
lustre  charmed-hpc   charmed-hpc/default  3.6.27   unsupported  15:51:22+01:00

App                Version  Status  Scale  Charm              Channel         Rev  Exposed  Message
filesystem-client           active      1  filesystem-client  latest/stable    42  no       Integrated with `lustre` provider
lustre-server               active      2  lustre-server      2.17/candidate   13  no       MGS+MDS ready
slurmctld          25.11.2  active      1  slurmctld          25.11/stable    168  no       primary - UP
slurmd             25.11.2  active      1  slurmd             25.11/stable    185  no

Unit                    Workload  Agent  Machine  Public address  Ports          Message
lustre-server/0*        active    idle   2        10.200.245.163                 MGS+MDS ready
lustre-server/1         active    idle   3        10.200.245.225                 OSS ready
slurmctld/0*            active    idle   0        10.200.245.162  6817,9092/tcp  primary - UP
slurmd/0*               active    idle   1        10.200.245.25   6818/tcp
  filesystem-client/0*  active    idle            10.200.245.25                  Mounted filesystem at `/mnt/lustre`

Machine  State    Address         Inst id        Base          AZ  Message
0        started  10.200.245.162  juju-b8dc1c-0  ubuntu@26.04      Running
1        started  10.200.245.25   juju-b8dc1c-1  ubuntu@26.04      Running
2        started  10.200.245.163  juju-b8dc1c-2  ubuntu@26.04      Running
3        started  10.200.245.225  juju-b8dc1c-3  ubuntu@26.04      Running
:::

Confirm the Lustre filesystem is usable by creating a test file:

:::{code-block} shell
juju exec --unit slurmd/0 -- sudo touch /mnt/lustre/afile
:::

Then verify that you can query the file stripe layout with the [`lfs getstripe`](https://doc.lustre.org/lustre_manual.xhtml#file_striping.lfs_getstripe) command:

:::{terminal}
juju exec --unit slurmd/0 -- sudo lfs getstripe /mnt/lustre

/mnt/lustre
stripe_count:  1 stripe_size:   4194304 pattern:        stripe_offset: -1

/mnt/lustre/afile
lmm_stripe_count:  1
lmm_stripe_size:   4194304
lmm_pattern:       raid0
lmm_layout_gen:    0
lmm_stripe_offset: 1
	obdidx		 objid		 objid		 group
	     1	             2	          0x2	   0x240000400
:::

The output should resemble the example above. This confirms that the client can access the Lustre
filesystem and communicate with its metadata and storage services. For more Lustre administration
commands, see the [Lustre Operations Manual - Part III. Administering Lustre](https://doc.lustre.org/lustre_manual.xhtml#part3).

(howto-deploy-filesystem-cephfs)=
## Deploy CephFS

Deploy Ceph with Juju to provide a CephFS shared filesystem for your Charmed HPC cluster, and
integrate it with cluster nodes via the `filesystem-client` charm.

[CephFS](https://docs.ceph.com/en/tentacle/cephfs/) is a POSIX-compliant file system interface that
runs on top of a Ceph storage cluster. When Juju deploys and manages Ceph in the same model as your
cluster, you do not need a proxy charm. `filesystem-client` integrates directly with the `ceph-fs`
charm.

If your Ceph cluster is **not** managed by Juju, see
{ref}`howto-deploy-filesystem-integrate-existing` instead. That guide uses the
`cephfs-server-proxy` charm.

### Prerequisites

- A Juju model containing the application on whose units you want to mount the filesystem. The
  examples in this guide use the `sackd` and `slurmd` applications from a
  [Slurm cluster](#howto-deploy-deploy-slurm).
- The [Juju CLI client](https://documentation.ubuntu.com/juju/latest/user/howto/manage-juju/) installed on your machine.
- _Optional_: If you're using Terraform, then the [Juju Terraform provider](https://canonical.com/juju/docs/terraform-provider-juju/2.3/).

### Deploy Ceph

Charmed HPC does not provide its own Ceph charms. Deploy Ceph using the Canonical Ceph
documentation, then return to this guide to expose it as a filesystem and mount it.

Both deployment options below provide CephFS through the `ceph-fs` charm.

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

#### Deploy with MicroCeph

For step-by-step instructions on deploying MicroCeph with `ceph-fs` and `filesystem-client`
alongside a Slurm cluster, see the
{ref}`Getting started with Charmed HPC <tutorial-getting-started-with-charmed-hpc>` tutorial, which
covers the whole sequence as part of building a cluster.

For MicroCeph installation and administration reference, see the
[MicroCeph documentation](https://canonical.com/ceph/docs/stable/).

#### Deploy with Charmed Ceph

See the [Charmed Ceph documentation](https://ubuntu.com/ceph/docs) for instructions on deploying
and operating a full Charmed Ceph cluster, including `ceph-mon`, `ceph-osd`, and `ceph-fs`.

:::{admonition} Tested versions
:class: note

For the MicroCeph and `ceph-fs` channels and revisions verified with this release of Charmed HPC,
see the {ref}`release notes <release-notes-1-0-rc1>`.
:::

### Expose the filesystem with `ceph-fs`

Whichever Ceph deployment option you choose, the [`ceph-fs`](https://charmhub.io/ceph-fs) charm
exposes the Ceph cluster as a shared filesystem using CephFS, and provides the mount information
that `filesystem-client` requires.

Integrate `ceph-fs` with your Ceph deployment so that it can provide a filesystem. For example,
with MicroCeph:

:::{code-block} shell
juju integrate ceph-fs microceph
:::

### Deploy the `filesystem-client` charm

To mount the Ceph filesystem on cluster nodes, deploy the `filesystem-client` subordinate charm
with `mountpoint` set to the desired mount path on each node:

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

Now add the `filesystem-client` module, setting `mountpoint` to the desired mount path:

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

Review the full Terraform configuration file in the dropdown below, then apply it with the
`terraform`{l=shell} command:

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

`filesystem-client` then mounts CephFS at the path defined in `mountpoint`, here `/scratch`, on
each node. Run `juju status`{l=shell} and check that the `filesystem-client` units report
`Mounted filesystem at '/scratch'`.

Test that the filesystem is readable and writable from the `slurmd` application machines:

:::{code-block} shell
juju ssh slurmd/0 -- touch /scratch/script.py
juju ssh slurmd/1 -- stat /scratch/script.py
:::

## Next steps

- {ref}`Integrate an existing filesystem <howto-deploy-filesystem-integrate-existing>` to use an NFS
  or CephFS filesystem that is not managed by Juju.
