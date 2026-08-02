SUMMARY = "Userspace test for the Git-sourced simple misc driver"
DESCRIPTION = "Validates /dev/simple_misc_rw using an exact write/read round trip."
SECTION = "tests"

LICENSE = "MIT"
LIC_FILES_CHKSUM = "file://simple_misc_rw_test.c;beginline=1;endline=1;md5=6ec41034e04432ee375d0e14fba596f4"

SRC_URI = "file://simple_misc_rw_test.c"
S = "${WORKDIR}"

RDEPENDS:${PN} += "kernel-module-simple-misc-rw-drv"

do_compile() {
    ${CC} ${CFLAGS} ${LDFLAGS} \
        "${S}/simple_misc_rw_test.c" \
        -o "${B}/simple-misc-rw-test"
}

do_install() {
    install -d "${D}${bindir}"
    install -m 0755 \
        "${B}/simple-misc-rw-test" \
        "${D}${bindir}/simple-misc-rw-test"
}
