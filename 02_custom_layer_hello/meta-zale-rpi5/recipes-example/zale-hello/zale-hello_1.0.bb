SUMMARY = "Zale Yocto hello application"
DESCRIPTION = "A small C application used to demonstrate a custom Yocto layer, recipe compilation, package installation, and target validation."
SECTION = "examples"

LICENSE = "MIT"
LIC_FILES_CHKSUM = "file://${COMMON_LICENSE_DIR}/MIT;md5=0835ade698e0bcf8506ecda2f7b4f302"

SRC_URI = "file://zale-hello.c"

S = "${WORKDIR}"

do_compile() {
    ${CC} ${CFLAGS} ${LDFLAGS} \
        "${S}/zale-hello.c" \
        -o "${B}/zale-hello"
}

do_install() {
    install -d "${D}${bindir}"
    install -m 0755 "${B}/zale-hello" "${D}${bindir}/zale-hello"
}
