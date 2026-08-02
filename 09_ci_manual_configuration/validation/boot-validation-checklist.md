# Boot Validation Framework Checklist

## 1. Workspace

```bash
./setup-workspace.sh
```

Confirm:

```text
[ ] Poky exists at the configured revision
[ ] meta-raspberrypi exists at the configured revision
[ ] Stage 9 Build Directory exists
[ ] meta-zale-rpi5 is configured
[ ] Shared downloads and sstate paths are configured
```

---

## 2. Metadata

```bash
./validation/validate-boot-validation-metadata.sh
```

Confirm:

```text
[ ] zale-boot-validation recipe is visible
[ ] Recipe inherits features_check and systemd
[ ] Only zale-boot-validation.service is auto-enabled
[ ] Failure service is installed but not auto-enabled
[ ] Main service contains OnFailure=
[ ] Main service is ordered after button validation
[ ] Policy defines result, log, diagnostics, and ready-marker paths
[ ] tmpfiles rule creates /var/lib/zale-validation
[ ] Packagegroup includes zale-boot-validation
[ ] Image identity identifies 09_ci_manual_configuration
[ ] local.conf does not contain IMAGE_INSTALL
[ ] local.conf does not contain IMAGE_BOOT_FILES
[ ] All recipes parse
```

Expected:

```text
Result: PASS
```

---

## 3. Component Builds

```bash
./fetch-button-source.sh
./build-button-driver.sh
./build-device-tree-overlay.sh
./build-test-tools.sh
./build-boot-validation.sh
./build-packagegroup.sh
```

Confirm:

```text
[ ] Driver source fetches from pinned commit
[ ] Driver patches apply
[ ] rpi_button_input.ko builds
[ ] rpi-button.dtbo builds
[ ] rpi-button-test package builds
[ ] zale-boot-validation package builds
[ ] packagegroup-zale-rpi5 builds
```

---

## 4. Image Build

```bash
./build-custom-image.sh
```

Confirm:

```text
[ ] zale-rpi5-image builds
[ ] WIC image exists
[ ] WIC bmap exists
[ ] Manifest exists
[ ] Compressed WIC integrity check passes
```

---

## 5. Manifest

Confirm the image manifest contains:

```text
[ ] packagegroup-zale-rpi5
[ ] packagegroup-zale-rpi5-runtime
[ ] packagegroup-zale-rpi5-validation
[ ] zale-image-release
[ ] zale-boot-validation
[ ] kernel-module-rpi-button-input
[ ] rpi-button-test
```

---

## 6. Root Filesystem

Confirm the staged root filesystem contains:

```text
[ ] /etc/zale-image-release
[ ] /etc/zale-validation/boot-validation.conf
[ ] /usr/libexec/zale-validation/zale-validation-lib.sh
[ ] /usr/libexec/zale-validation/zale-boot-validation
[ ] /usr/bin/zale-boot-validation-summary
[ ] /usr/lib/tmpfiles.d/zale-validation.conf
[ ] zale-boot-validation.service
[ ] zale-boot-validation-failure.service
[ ] Main service enable symlink
[ ] No failure-service enable symlink
[ ] rpi_button_input.ko
[ ] rpi-button-test
[ ] rpi-button-validate
```

Confirm runtime files are not embedded in the static image:

```text
[ ] boot-validation.env is absent
[ ] boot-validation.log is absent
[ ] failure-diagnostics.txt is absent
[ ] /run/zale-boot-validation.ready is absent
```

---

## 7. Boot Partition

Confirm:

```text
[ ] rpi-button.dtbo is deployed
[ ] Overlay compatible string is correct
[ ] config.txt contains dtoverlay=rpi-button
[ ] Overlay is mapped to overlays/rpi-button.dtbo
```

---

## 8. Target PASS Validation

After flashing and booting:

```bash
systemctl status zale-boot-validation.service --no-pager
zale-boot-validation-summary all
```

Confirm:

```text
[ ] Main service is enabled
[ ] Main service is active (exited)
[ ] Main service Result is success
[ ] boot-validation.env exists
[ ] RESULT=PASS
[ ] FAIL_COUNT=0
[ ] boot-validation.log exists
[ ] Ready marker exists
[ ] Ready marker contains result=PASS
[ ] failure-diagnostics.txt is absent
[ ] Journal contains Boot validation completed: PASS
```

---

## 9. Target Script

```bash
./target-boot-validation-check.sh |
    tee target-boot-validation-check.txt
```

Expected:

```text
Result: PASS
```

---

## 10. Rerun Test

```bash
sudo ./target-boot-validation-check.sh --rerun |
    tee target-boot-validation-rerun.txt
```

Confirm:

```text
[ ] Old result files are removed
[ ] Service is restarted
[ ] New result file is created
[ ] New boot ID matches current boot
[ ] Result remains PASS
```

---

## 11. Physical Event Test

```bash
./target-boot-validation-check.sh \
    --event-test \
    --timeout 30 |
    tee target-boot-validation-event.txt
```

Confirm:

```text
[ ] KEY_ENTER press is received
[ ] KEY_ENTER release is received
[ ] Interactive event test reports PASS
```

---

## 12. Failure Injection

Temporarily edit:

```text
/etc/zale-validation/boot-validation.conf
```

Set:

```text
EXPECTED_MACHINE=incorrect-machine
```

Run:

```bash
sudo systemctl restart zale-boot-validation.service
```

Confirm:

```text
[ ] Main service enters failed state
[ ] boot-validation.env contains RESULT=FAIL
[ ] FAIL_COUNT is greater than zero
[ ] Ready marker is absent
[ ] OnFailure starts the failure service
[ ] failure-diagnostics.txt is created
[ ] Diagnostics include service status
[ ] Diagnostics include journals
[ ] Diagnostics include kernel messages
```

Restore the correct configuration and rerun validation.

---

## 13. Evidence

Recommended reviewed files:

```text
validation/output/
├── source-revisions.txt
├── boot-validation-metadata.txt
├── artifact-validation.txt
├── build-summary.txt
├── resolved-boot-validation-variables.txt
├── image-manifest-entries.txt
├── installed-zale-image-release.txt
├── installed-zale-boot-validation.service.txt
├── installed-zale-boot-validation-failure.service.txt
├── installed-boot-validation.conf.txt
├── sha256sums.txt
├── target-boot-validation-check.txt
├── target-boot-validation-rerun.txt
├── target-boot-validation-event.txt
└── failure-injection-diagnostics.txt
```

Do not commit WIC images, Build Directories, downloads, or sstate-cache.

---

## 14. Final Result

```text
Project:
    09_ci_manual_configuration

Metadata validation:
    PASS / FAIL

Boot-validation package build:
    PASS / FAIL

Custom image build:
    PASS / FAIL

Automatic boot validation:
    PASS / FAIL

Machine-readable result:
    PASS / FAIL

Ready marker:
    PASS / FAIL

Rerun test:
    PASS / FAIL

Failure injection:
    PASS / FAIL / NOT RUN

Physical event test:
    PASS / FAIL / NOT RUN
```
