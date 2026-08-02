SUMMARY = "Raspberry Pi GPIO button test and boot validation tools"
DESCRIPTION = "Provides an interactive Linux input-event test, a non-interactive boot validator, and a systemd validation service for the Raspberry Pi GPIO button Driver."
SECTION = "tests"

LICENSE = "MIT"
LIC_FILES_CHKSUM = "file://${COMMON_LICENSE_DIR}/MIT;md5=0835ade698e0bcf8506ecda2f7b4f302"

SRC_URI = " \
    file://rpi_button_test.c \
    file://rpi_button_validate.c \
    file://rpi-button-validation.service \
"

S = "${WORKDIR}"

inherit features_check systemd

REQUIRED_DISTRO_FEATURES = "systemd"

RDEPENDS:${PN} += "kernel-module-rpi-button-input"

SYSTEMD_SERVICE:${PN} = "rpi-button-validation.service"
SYSTEMD_AUTO_ENABLE = "enable"

do_compile() {
    ${CC} ${CFLAGS} ${LDFLAGS} \
        "${S}/rpi_button_test.c" \
        -o "${B}/rpi-button-test"

    ${CC} ${CFLAGS} ${LDFLAGS} \
        "${S}/rpi_button_validate.c" \
        -o "${B}/rpi-button-validate"
}

do_install() {
    install -d "${D}${bindir}"

    install -m 0755 \
        "${B}/rpi-button-test" \
        "${D}${bindir}/rpi-button-test"

    install -m 0755 \
        "${B}/rpi-button-validate" \
        "${D}${bindir}/rpi-button-validate"

    install -d "${D}${systemd_system_unitdir}"

    install -m 0644 \
        "${S}/rpi-button-validation.service" \
        "${D}${systemd_system_unitdir}/rpi-button-validation.service"
}

FILES:${PN} += " \
    ${systemd_system_unitdir}/rpi-button-validation.service \
"
