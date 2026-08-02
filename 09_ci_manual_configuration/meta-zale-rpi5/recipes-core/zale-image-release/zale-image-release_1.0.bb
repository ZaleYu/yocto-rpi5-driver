SUMMARY = "Zale Raspberry Pi 5 image identity file"
DESCRIPTION = "Installs a release file that identifies the custom image and its integrated boot-validation feature set."
SECTION = "base"

LICENSE = "MIT"
LIC_FILES_CHKSUM = "file://${COMMON_LICENSE_DIR}/MIT;md5=0835ade698e0bcf8506ecda2f7b4f302"

PACKAGE_ARCH = "${MACHINE_ARCH}"

S = "${WORKDIR}"

do_install() {
    install -d "${D}${sysconfdir}"

    cat > "${D}${sysconfdir}/zale-image-release" <<RELEASE_EOF
IMAGE_NAME=zale-rpi5-image
IMAGE_VERSION=${PV}
PROJECT_STAGE=09_ci_manual_configuration
TARGET_MACHINE=${MACHINE}
DISTRO=${DISTRO}
FEATURE_SET=rpi-button-driver,boot-validation,manual-ci
PACKAGEGROUP=packagegroup-zale-rpi5
RELEASE_EOF
}

FILES:${PN} += "${sysconfdir}/zale-image-release"
