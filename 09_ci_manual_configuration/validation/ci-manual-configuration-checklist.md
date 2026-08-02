# Manual CI Configuration Checklist

## 1. Repository Installation

```bash
./install-github-workflow.sh
```

Confirm:

```text
[ ] .github/workflows/09-yocto-manual-ci.yml exists at repository root
[ ] Installed workflow matches github-actions/09-yocto-manual-ci.yml
[ ] Both files are committed
```

## 2. Static Validation

```bash
./ci/run-static-validation.sh
```

Confirm:

```text
[ ] Bash scripts pass bash -n
[ ] Target shell scripts pass sh -n
[ ] Test C programs pass strict C11 compilation
[ ] Workflow YAML parses
[ ] Workflow semantic checks pass
[ ] git diff --check passes
```

## 3. CI Configuration Validation

```bash
./validation/validate-ci-configuration.sh
```

Confirm:

```text
[ ] Metadata job uses ubuntu-24.04
[ ] Self-hosted job requires yocto label
[ ] contents permission is read-only
[ ] Checkout credentials are not persisted
[ ] metadata/components/full-image profiles exist
[ ] WIC upload is explicit
[ ] Evidence retention is 14 days
[ ] WIC retention is 3 days
[ ] actions/cache is not used for Yocto caches
[ ] BB_DISKMON_DIRS is configured
```

## 4. Hosted Metadata Job

Push a Stage 9 change or open a pull request.

Confirm:

```text
[ ] Host dependencies install
[ ] en_US.UTF-8 is available
[ ] Poky is checked out at yocto-5.0.18
[ ] meta-raspberrypi is checked out at scarthgap
[ ] meta-zale-rpi5 is added
[ ] bitbake -p succeeds
[ ] bitbake -e zale-rpi5-image succeeds
[ ] Metadata evidence artifact uploads
```

## 5. Self-Hosted Runner

Confirm labels:

```text
[ ] self-hosted
[ ] linux
[ ] x64
[ ] yocto
```

Confirm resources:

```text
[ ] Ubuntu 24.04
[ ] Required host packages installed
[ ] en_US.UTF-8 available
[ ] Persistent cache directory writable
[ ] Sufficient free disk
```

## 6. Component Profile

Run workflow manually with:

```text
build_profile = components
```

Confirm:

```text
[ ] Button Driver builds
[ ] Overlay builds and deploys
[ ] Test tools build
[ ] Boot-validation package builds
[ ] Product packagegroup builds
[ ] Evidence artifact uploads
```

## 7. Full Image Profile

Run workflow manually with:

```text
build_profile = full-image
upload_wic_image = false
```

Confirm:

```text
[ ] zale-rpi5-image builds
[ ] Artifact validation passes
[ ] Manifest is collected
[ ] Checksums are collected
[ ] Evidence artifact uploads
[ ] WIC image is not uploaded by default
```

## 8. Optional WIC Upload

Run with:

```text
upload_wic_image = true
```

Confirm:

```text
[ ] .wic.bz2 uploads without extra compression
[ ] .wic.bmap uploads
[ ] .manifest uploads
[ ] Retention is 3 days
```

## 9. Failure Exercise

Introduce a temporary invalid recipe variable or patch path.

Confirm:

```text
[ ] Build job fails
[ ] Evidence upload still runs
[ ] failure-context file exists
[ ] Final local.conf is preserved
[ ] Final bblayers.conf is preserved
[ ] Recent task log tail is preserved
```

Revert the intentional failure after validation.

## 10. Local Reproduction

```bash
./ci/run-local-ci.sh metadata
```

Confirm local results match the hosted metadata job.
