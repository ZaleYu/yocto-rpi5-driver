// SPDX-License-Identifier: MIT

/*
 * zale-hello
 *
 * Purpose
 *
 * Demonstrate the complete path from a C source file in a custom Yocto layer
 * to an executable installed in the target root filesystem:
 *
 *   zale-hello.c
 *       |
 *       v
 *   BitBake recipe
 *       |
 *       v
 *   Cross compilation
 *       |
 *       v
 *   zale-hello package
 *       |
 *       v
 *   /usr/bin/zale-hello
 *
 * The program intentionally has no external library dependency beyond the
 * standard C library.
 */

#include <stdio.h>
#include <string.h>
#include <sys/utsname.h>

#define APP_NAME "zale-hello"
#define APP_VERSION "1.0"

static void print_usage(const char *program_name)
{
    printf("Usage: %s [option]\n", program_name);
    printf("\n");
    printf("Options:\n");
    printf("  --check      Validate that the program runs on aarch64.\n");
    printf("  --version    Print the application version.\n");
    printf("  -h, --help   Show this help message.\n");
}

static int run_target_check(void)
{
    struct utsname system_info;

    if (uname(&system_info) != 0) {
        perror("uname");
        return 1;
    }

    printf("Application: %s\n", APP_NAME);
    printf("Version: %s\n", APP_VERSION);
    printf("System: %s\n", system_info.sysname);
    printf("Release: %s\n", system_info.release);
    printf("Machine: %s\n", system_info.machine);

    if (strcmp(system_info.machine, "aarch64") != 0) {
        printf("Status: FAIL\n");
        printf("Reason: expected aarch64 target architecture\n");
        return 1;
    }

    printf("Status: PASS\n");
    return 0;
}

int main(int argc, char *argv[])
{
    if (argc == 1) {
        printf("Hello from the Zale Yocto custom layer.\n");
        printf("Application: %s\n", APP_NAME);
        printf("Version: %s\n", APP_VERSION);
        return 0;
    }

    if (argc != 2) {
        fprintf(stderr, "ERROR: too many arguments\n");
        print_usage(argv[0]);
        return 1;
    }

    if (strcmp(argv[1], "--check") == 0) {
        return run_target_check();
    }

    if (strcmp(argv[1], "--version") == 0) {
        printf("%s %s\n", APP_NAME, APP_VERSION);
        return 0;
    }

    if ((strcmp(argv[1], "--help") == 0) ||
        (strcmp(argv[1], "-h") == 0)) {
        print_usage(argv[0]);
        return 0;
    }

    fprintf(stderr, "ERROR: unknown option: %s\n", argv[1]);
    print_usage(argv[0]);
    return 1;
}
