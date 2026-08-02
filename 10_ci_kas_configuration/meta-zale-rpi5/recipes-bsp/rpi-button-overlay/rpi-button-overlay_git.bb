SUMMARY = "Raspberry Pi GPIO button Device Tree overlay"
DESCRIPTION = "Fetches the rpi-button-overlay.dts source from a pinned Git commit, compiles rpi-button.dtbo, and deploys it for the Raspberry Pi boot partition."
SECTION = "bsp"

LICENSE = "GPL-2.0-only"
LIC_FILES_CHKSUM = "file://${WORKDIR}/git/LICENSE;md5=570a9b3749dd0463a1778803b12a6dce"

SRC_URI = "git://github.com/ZaleYu/rpi-linux-device-driver.git;protocol=https;branch=main"

SRCREV = "f86f95d2aa062fc99313bbafa13b95e8312dc1f9"
PV = "1.0+git${SRCPV}"

S = "${WORKDIR}/git/rpi_button_input"
B = "${WORKDIR}/build"

DEPENDS = "dtc-native"

inherit deploy nopackages

do_compile() {
    install -d "${B}"

    "${STAGING_BINDIR_NATIVE}/dtc" \
        -@ \
        -I dts \
        -O dtb \
        -o "${B}/rpi-button.dtbo" \
        "${S}/rpi-button-overlay.dts"
}

do_deploy() {
    install -d "${DEPLOYDIR}"
    install -m 0644 \
        "${B}/rpi-button.dtbo" \
        "${DEPLOYDIR}/rpi-button.dtbo"
}

addtask deploy after do_compile before do_build

COMPATIBLE_MACHINE = "^raspberrypi5$"
