# GitHub Runner Strategy

## 1. Metadata Runner

Label:

```text
ubuntu-24.04
```

Responsibilities:

- Install host packages
- Compile small host test programs
- Validate workflow configuration
- Clone source metadata repositories
- Parse BitBake metadata
- Upload evidence

It must not perform the full image build.

## 2. Self-Hosted Yocto Runner

Required labels:

```text
self-hosted
linux
x64
yocto
```

Recommended host:

```text
Ubuntu 24.04 LTS
8+ logical CPUs
16 GB minimum RAM
150 GB minimum free disk
persistent cache directory
```

## 3. Persistent Directories

Default:

```text
~/yocto-ci-cache/downloads
~/yocto-ci-cache/sstate-cache
```

Optional repository variable:

```text
YOCTO_CI_CACHE_ROOT=/large-disk/yocto-ci-cache
```

The runner service account must have read/write permission to that directory.

## 4. Ephemeral Project Build Directory

Each job uses a Build Directory below `RUNNER_TEMP`:

```text
${RUNNER_TEMP}/yocto-ci-work/builds/09_ci_manual_configuration
```

This avoids mixing output from different workflow runs while still reusing the
large download and shared-state caches.

## 5. Why Not a Standard Hosted Full Build

A complete Raspberry Pi Yocto build needs substantially more working disk than
a standard hosted runner reliably provides.

Using the hosted runner only for parsing keeps pull-request feedback useful and
predictable.

## 6. Runner Maintenance

The self-hosted runner owner must maintain:

- OS security updates
- GitHub Actions runner updates
- Yocto host packages
- Disk cleanup policy
- Cache permissions
- Monitoring of free space

CI verifies prerequisites with `--check-only`; it does not automatically mutate
the persistent runner.
