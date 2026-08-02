SUMMARY = "Reusable Raspberry Pi 5 boot-validation framework"
DESCRIPTION = "Installs a systemd oneshot validator, shared result library, failure diagnostics collector, summary command, configuration, and tmpfiles rule."
SECTION = "tests"

LICENSE = "MIT"
LIC_FILES_CHKSUM = "file://${COMMON_LICENSE_DIR}/MIT;md5=0835ade698e0bcf8506ecda2f7b4f302"

SRC_URI = " \
    file://zale-validation-lib.sh \
    file://zale-boot-validation \
    file://zale-boot-validation-summary \
    file://boot-validation.conf \
    file://zale-boot-validation.service \
    file://zale-boot-validation-failure.service \
    file://zale-validation-tmpfiles.conf \
"

S = "${WORKDIR}"

inherit features_check systemd

REQUIRED_DISTRO_FEATURES = "systemd"

RDEPENDS:${PN} += " \
    rpi-button-test \
    zale-image-release \
"

#
# Only the main validator is enabled. The failure collector is intentionally
# not enabled; systemd starts it through OnFailure= when validation fails.
#

SYSTEMD_SERVICE:${PN} = "zale-boot-validation.service"
SYSTEMD_AUTO_ENABLE:${PN} = "enable"

do_install() {
    install -d "${D}${libexecdir}/zale-validation"

    install -m 0644 \
        "${S}/zale-validation-lib.sh" \
        "${D}${libexecdir}/zale-validation/zale-validation-lib.sh"

    install -m 0755 \
        "${S}/zale-boot-validation" \
        "${D}${libexecdir}/zale-validation/zale-boot-validation"

    install -d "${D}${bindir}"

    install -m 0755 \
        "${S}/zale-boot-validation-summary" \
        "${D}${bindir}/zale-boot-validation-summary"

    install -d "${D}${sysconfdir}/zale-validation"

    install -m 0644 \
        "${S}/boot-validation.conf" \
        "${D}${sysconfdir}/zale-validation/boot-validation.conf"

    install -d "${D}${systemd_system_unitdir}"

    install -m 0644 \
        "${S}/zale-boot-validation.service" \
        "${D}${systemd_system_unitdir}/zale-boot-validation.service"

    install -m 0644 \
        "${S}/zale-boot-validation-failure.service" \
        "${D}${systemd_system_unitdir}/zale-boot-validation-failure.service"

    install -d "${D}${nonarch_libdir}/tmpfiles.d"

    install -m 0644 \
        "${S}/zale-validation-tmpfiles.conf" \
        "${D}${nonarch_libdir}/tmpfiles.d/zale-validation.conf"
}

FILES:${PN} += " \
    ${libexecdir}/zale-validation/zale-validation-lib.sh \
    ${libexecdir}/zale-validation/zale-boot-validation \
    ${bindir}/zale-boot-validation-summary \
    ${sysconfdir}/zale-validation/boot-validation.conf \
    ${systemd_system_unitdir}/zale-boot-validation.service \
    ${systemd_system_unitdir}/zale-boot-validation-failure.service \
    ${nonarch_libdir}/tmpfiles.d/zale-validation.conf \
"
