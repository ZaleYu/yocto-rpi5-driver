SUMMARY = "Zale Yocto systemd service example"
DESCRIPTION = "A small C application and systemd oneshot service used to demonstrate unit packaging, automatic enablement, journal logging, and runtime service validation."
SECTION = "examples"

LICENSE = "MIT"
LIC_FILES_CHKSUM = "file://${COMMON_LICENSE_DIR}/MIT;md5=0835ade698e0bcf8506ecda2f7b4f302"

SRC_URI = " \
    file://zale-hello.c \
    file://zale-hello.service \
"

S = "${WORKDIR}"

inherit features_check systemd

REQUIRED_DISTRO_FEATURES = "systemd"

SYSTEMD_SERVICE:${PN} = "zale-hello.service"
SYSTEMD_AUTO_ENABLE = "enable"

do_compile() {
    ${CC} ${CFLAGS} ${LDFLAGS} \
        "${S}/zale-hello.c" \
        -o "${B}/zale-hello"
}

do_install() {
    install -d "${D}${bindir}"
    install -m 0755 \
        "${B}/zale-hello" \
        "${D}${bindir}/zale-hello"

    install -d "${D}${systemd_system_unitdir}"
    install -m 0644 \
        "${S}/zale-hello.service" \
        "${D}${systemd_system_unitdir}/zale-hello.service"
}

FILES:${PN} += " \
    ${systemd_system_unitdir}/zale-hello.service \
"
