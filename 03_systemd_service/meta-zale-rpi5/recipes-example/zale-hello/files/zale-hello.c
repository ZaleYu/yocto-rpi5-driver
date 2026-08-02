// SPDX-License-Identifier: MIT

/*
 * zale-hello
 *
 * Purpose
 *
 * Demonstrate a small application controlled by a systemd oneshot service.
 *
 * Service lifecycle:
 *
 *   systemd
 *       |
 *       +-- ExecStart: zale-hello --service-start
 *       |       |
 *       |       '-- Create /run/zale-hello-service.ready
 *       |
 *       '-- ExecStop: zale-hello --service-stop
 *               |
 *               '-- Remove /run/zale-hello-service.ready
 *
 * The application also keeps the normal command-line functions from the
 * previous custom-layer project.
 */

#include <errno.h>
#include <stdio.h>
#include <string.h>
#include <sys/utsname.h>
#include <unistd.h>

#define APP_NAME        "zale-hello"
#define APP_VERSION     "2.0"
#define SERVICE_NAME    "zale-hello.service"
#define READY_FILE      "/run/zale-hello-service.ready"
#define BOOT_ID_FILE    "/proc/sys/kernel/random/boot_id"

static void print_usage(const char *program_name)
{
    printf("Usage: %s [option]\n", program_name);
    printf("\n");
    printf("Options:\n");
    printf("  --check          Validate the target architecture.\n");
    printf("  --service-start  Execute the systemd service start action.\n");
    printf("  --service-stop   Execute the systemd service stop action.\n");
    printf("  --version        Print the application version.\n");
    printf("  -h, --help       Show this help message.\n");
}

static int read_boot_id(char *buffer, size_t buffer_size)
{
    FILE *file;
    size_t length;

    if ((buffer == NULL) || (buffer_size == 0U)) {
        return -1;
    }

    file = fopen(BOOT_ID_FILE, "r");

    if (file == NULL) {
        return -1;
    }

    if (fgets(buffer, (int)buffer_size, file) == NULL) {
        fclose(file);
        return -1;
    }

    fclose(file);

    length = strlen(buffer);

    while ((length > 0U) &&
           ((buffer[length - 1U] == '\n') ||
            (buffer[length - 1U] == '\r'))) {
        buffer[length - 1U] = '\0';
        length--;
    }

    return 0;
}

static int get_system_info(struct utsname *system_info)
{
    if (system_info == NULL) {
        return -1;
    }

    if (uname(system_info) != 0) {
        perror("uname");
        return -1;
    }

    return 0;
}

static int validate_target_architecture(const struct utsname *system_info)
{
    if (system_info == NULL) {
        return -1;
    }

    if (strcmp(system_info->machine, "aarch64") != 0) {
        fprintf(stderr,
                "ERROR: expected aarch64 but detected %s\n",
                system_info->machine);
        return -1;
    }

    return 0;
}

static int run_target_check(void)
{
    struct utsname system_info;

    if (get_system_info(&system_info) != 0) {
        return 1;
    }

    printf("Application: %s\n", APP_NAME);
    printf("Version: %s\n", APP_VERSION);
    printf("System: %s\n", system_info.sysname);
    printf("Release: %s\n", system_info.release);
    printf("Machine: %s\n", system_info.machine);

    if (validate_target_architecture(&system_info) != 0) {
        printf("Status: FAIL\n");
        return 1;
    }

    printf("Status: PASS\n");
    return 0;
}

static int service_start(void)
{
    struct utsname system_info;
    char boot_id[128] = "unavailable";
    FILE *marker;

    if (get_system_info(&system_info) != 0) {
        return 1;
    }

    if (validate_target_architecture(&system_info) != 0) {
        return 1;
    }

    (void)read_boot_id(boot_id, sizeof(boot_id));

    marker = fopen(READY_FILE, "w");

    if (marker == NULL) {
        fprintf(stderr,
                "ERROR: cannot create %s: %s\n",
                READY_FILE,
                strerror(errno));
        return 1;
    }

    fprintf(marker, "service=%s\n", SERVICE_NAME);
    fprintf(marker, "application=%s\n", APP_NAME);
    fprintf(marker, "version=%s\n", APP_VERSION);
    fprintf(marker, "machine=%s\n", system_info.machine);
    fprintf(marker, "boot_id=%s\n", boot_id);
    fprintf(marker, "status=ready\n");

    if (fclose(marker) != 0) {
        fprintf(stderr,
                "ERROR: cannot close %s: %s\n",
                READY_FILE,
                strerror(errno));
        return 1;
    }

    printf("Zale Hello systemd service started.\n");
    printf("Service: %s\n", SERVICE_NAME);
    printf("Application: %s\n", APP_NAME);
    printf("Version: %s\n", APP_VERSION);
    printf("Machine: %s\n", system_info.machine);
    printf("Marker: %s\n", READY_FILE);
    printf("Status: PASS\n");

    return 0;
}

static int service_stop(void)
{
    if (unlink(READY_FILE) != 0) {
        if (errno != ENOENT) {
            fprintf(stderr,
                    "ERROR: cannot remove %s: %s\n",
                    READY_FILE,
                    strerror(errno));
            return 1;
        }
    }

    printf("Zale Hello systemd service stopped.\n");
    printf("Service: %s\n", SERVICE_NAME);
    printf("Removed marker: %s\n", READY_FILE);
    printf("Status: PASS\n");

    return 0;
}

int main(int argc, char *argv[])
{
    if (argc == 1) {
        printf("Hello from the Zale Yocto systemd service project.\n");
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

    if (strcmp(argv[1], "--service-start") == 0) {
        return service_start();
    }

    if (strcmp(argv[1], "--service-stop") == 0) {
        return service_stop();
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
