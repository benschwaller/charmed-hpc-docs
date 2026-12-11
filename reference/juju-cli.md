---
relatedlinks: "[Juju CLI documentation](https://documentation.ubuntu.com/juju/latest/user/reference/)"
myst:
  html_meta:
    description: Reference for the juju exec and juju ssh commands as used with Charmed HPC, covering privilege model, output behaviour, and timeout defaults.
---

(reference-juju-cli)=
# Juju CLI on cluster units

Use `juju exec` to run a command on one or more cluster units or machines. Use `juju ssh` when you need an interactive terminal instead. Go to the [Juju CLI documentation](https://documentation.ubuntu.com/juju/latest/user/reference/) for the complete command syntax.

## Run commands with juju exec

Specify a unit with `--unit`, an application with `--application`, or a machine with `--machine`. Put `--` before the remote command:

```console
juju exec --unit slurmctld/0 -- systemctl status slurmctld
juju exec --application slurmd -- systemctl is-active slurmd
juju exec --machine 0 -- systemctl is-active ssh
```

Always use `--` when the remote command has options of its own. Without the separator, Juju can interpret those options as arguments to `juju exec` itself.

Pass a compound command as one quoted argument when its shell operators must run on the remote target:

```console
juju exec --unit slurmd/0 -- 'systemctl is-active slurmd && systemctl show slurmd --property=ActiveState'
```

The single quoted argument is passed to the remote shell as-is, so `&&` and `|` inside it run remotely rather than on your workstation.

## Users and privileges

The user that runs the command depends on the target type:

| Target | User |
|--------|------|
| Unit | `root` |
| Machine | `ubuntu` |

Commands targeting units therefore already have administrative privileges. Commands targeting machines still need `sudo` for privileged operations:

```console
juju exec --machine 0 -- sudo systemctl restart ssh
```

## Output and exit status

`juju exec` returns standard output and standard error after the command finishes. It does not stream output while the command is running, so a long-running command produces no incremental output.

If the command exits with a non-zero status, Juju prints the command output and then reports a `task failed` error.

## Wait timeout

In Juju 3.6, the effective default wait time is **five minutes**. Although `juju exec --help` displays `--wait (= 0s)`, that value is a placeholder for the raw flag. During command initialization, Juju substitutes a five-minute effective default and sends it to the server as the task timeout.

Set `--wait` explicitly when a command can legitimately take longer:

```console
juju exec --unit slurmd/0 --wait=15m -- systemctl status slurmd
```

## Open an interactive shell with juju ssh

For interactive administration, open a shell on a unit or machine with `juju ssh`:

```console
juju ssh slurmctld/0
juju ssh 0
```

Unlike `juju exec`, `juju ssh` provides an interactive terminal session.
