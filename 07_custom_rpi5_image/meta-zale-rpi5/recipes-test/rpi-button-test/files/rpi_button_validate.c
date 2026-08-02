// SPDX-License-Identifier: MIT

#define _POSIX_C_SOURCE 200809L

/*
 * rpi_button_validate.c
 *
 * Purpose
 *
 * Perform non-interactive boot validation for the Raspberry Pi GPIO button
 * Driver. The program verifies only static system state:
 *
 *   - Device Tree overlay node exists and has the expected compatible string
 *   - rpi_button_input module is loaded
 *   - platform Driver has a bound device
 *   - Linux input device appears under /dev/input/eventX
 *   - input device supports EV_KEY and KEY_ENTER
 *
 * It never waits for a physical button press, so it is safe to run from a
 * systemd boot service.
 */

#include <dirent.h>
#include <errno.h>
#include <fcntl.h>
#include <getopt.h>
#include <linux/input.h>
#include <stdbool.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/stat.h>
#include <time.h>
#include <unistd.h>

#define EXPECTED_INPUT_NAME "Raspberry Pi GPIO Button"
#define EXPECTED_COMPATIBLE "zale,rpi-button-input"
#define MODULE_SYSFS_PATH    "/sys/module/rpi_button_input"
#define DRIVER_SYSFS_PATH    "/sys/bus/platform/drivers/rpi_button_input"
#define DT_COMPATIBLE_PATH   "/sys/firmware/devicetree/base/rpi-button/compatible"
#define INPUT_DIRECTORY      "/dev/input"
#define EVENT_PREFIX         "event"
#define DEFAULT_TIMEOUT_SEC  10

#define BITS_PER_LONG (sizeof(unsigned long) * 8U)
#define NBITS(x) ((((x) - 1U) / BITS_PER_LONG) + 1U)

static bool test_bit(unsigned int bit, const unsigned long *array)
{
    return (array[bit / BITS_PER_LONG] &
            (1UL << (bit % BITS_PER_LONG))) != 0UL;
}

static bool path_exists(const char *path)
{
    struct stat path_stat;

    return stat(path, &path_stat) == 0;
}

static int read_compatible(char *buffer, size_t buffer_size)
{
    int fd;
    ssize_t result;

    fd = open(DT_COMPATIBLE_PATH, O_RDONLY);
    if (fd < 0)
        return -1;

    result = read(fd, buffer, buffer_size - 1U);
    close(fd);

    if (result <= 0)
        return -1;

    buffer[result] = '\0';
    return 0;
}

static int driver_has_bound_device(void)
{
    struct dirent *entry;
    DIR *directory;

    directory = opendir(DRIVER_SYSFS_PATH);
    if (directory == NULL)
        return -1;

    while ((entry = readdir(directory)) != NULL) {
        if ((strcmp(entry->d_name, ".") == 0) ||
            (strcmp(entry->d_name, "..") == 0) ||
            (strcmp(entry->d_name, "bind") == 0) ||
            (strcmp(entry->d_name, "unbind") == 0) ||
            (strcmp(entry->d_name, "uevent") == 0) ||
            (strcmp(entry->d_name, "module") == 0)) {
            continue;
        }

        closedir(directory);
        return 0;
    }

    closedir(directory);
    errno = ENODEV;
    return -1;
}

static int validate_input_fd(int fd)
{
    unsigned long event_bits[NBITS(EV_MAX + 1U)];
    unsigned long key_bits[NBITS(KEY_MAX + 1U)];

    memset(event_bits, 0, sizeof(event_bits));
    memset(key_bits, 0, sizeof(key_bits));

    if (ioctl(fd,
              EVIOCGBIT(0, sizeof(event_bits)),
              event_bits) < 0) {
        return -1;
    }

    if (!test_bit(EV_KEY, event_bits)) {
        errno = ENODEV;
        return -1;
    }

    if (ioctl(fd,
              EVIOCGBIT(EV_KEY, sizeof(key_bits)),
              key_bits) < 0) {
        return -1;
    }

    if (!test_bit(KEY_ENTER, key_bits)) {
        errno = ENODEV;
        return -1;
    }

    return 0;
}

static int find_input_device(char *path, size_t path_size)
{
    struct dirent *entry;
    DIR *directory;

    directory = opendir(INPUT_DIRECTORY);
    if (directory == NULL)
        return -1;

    while ((entry = readdir(directory)) != NULL) {
        char name[256];
        int fd;

        if (strncmp(entry->d_name,
                    EVENT_PREFIX,
                    strlen(EVENT_PREFIX)) != 0) {
            continue;
        }

        if (snprintf(path,
                     path_size,
                     "%s/%s",
                     INPUT_DIRECTORY,
                     entry->d_name) >= (int)path_size) {
            continue;
        }

        fd = open(path, O_RDONLY | O_NONBLOCK);
        if (fd < 0)
            continue;

        memset(name, 0, sizeof(name));

        if ((ioctl(fd, EVIOCGNAME(sizeof(name)), name) >= 0) &&
            (strcmp(name, EXPECTED_INPUT_NAME) == 0) &&
            (validate_input_fd(fd) == 0)) {
            close(fd);
            closedir(directory);
            return 0;
        }

        close(fd);
    }

    closedir(directory);
    errno = ENODEV;
    return -1;
}

static long elapsed_seconds(const struct timespec *start,
                            const struct timespec *now)
{
    return now->tv_sec - start->tv_sec;
}

static void print_usage(const char *program_name)
{
    printf("Usage: %s [--timeout SEC]\n", program_name);
}

int main(int argc, char *argv[])
{
    static const struct option long_options[] = {
        { "timeout", required_argument, NULL, 't' },
        { "help",    no_argument,       NULL, 'h' },
        { NULL,       0,                 NULL,  0  }
    };

    char compatible[256];
    char input_path[256];
    struct timespec start_time;
    int timeout_sec = DEFAULT_TIMEOUT_SEC;
    int option;

    while ((option = getopt_long(argc,
                                 argv,
                                 "t:h",
                                 long_options,
                                 NULL)) != -1) {
        switch (option) {
        case 't':
            timeout_sec = atoi(optarg);
            if (timeout_sec < 0) {
                fprintf(stderr, "ERROR: timeout cannot be negative\n");
                return EXIT_FAILURE;
            }
            break;

        case 'h':
            print_usage(argv[0]);
            return EXIT_SUCCESS;

        default:
            print_usage(argv[0]);
            return EXIT_FAILURE;
        }
    }

    if (optind != argc) {
        print_usage(argv[0]);
        return EXIT_FAILURE;
    }

    printf("Raspberry Pi Button Driver Boot Validation\n");
    printf("==========================================\n");

    if (read_compatible(compatible, sizeof(compatible)) != 0) {
        perror("Device Tree compatible");
        printf("Status: FAIL\n");
        return EXIT_FAILURE;
    }

    if (strcmp(compatible, EXPECTED_COMPATIBLE) != 0) {
        fprintf(stderr,
                "ERROR: unexpected compatible string: %s\n",
                compatible);
        printf("Status: FAIL\n");
        return EXIT_FAILURE;
    }

    printf("[PASS] Device Tree compatible: %s\n", compatible);

    if (!path_exists(MODULE_SYSFS_PATH)) {
        fprintf(stderr, "ERROR: module sysfs path is missing\n");
        printf("Status: FAIL\n");
        return EXIT_FAILURE;
    }

    printf("[PASS] Module loaded: rpi_button_input\n");

    if (driver_has_bound_device() != 0) {
        perror("platform Driver binding");
        printf("Status: FAIL\n");
        return EXIT_FAILURE;
    }

    printf("[PASS] Platform Driver has a bound device\n");

    if (clock_gettime(CLOCK_MONOTONIC, &start_time) != 0) {
        perror("clock_gettime");
        return EXIT_FAILURE;
    }

    for (;;) {
        struct timespec now;

        if (find_input_device(input_path, sizeof(input_path)) == 0)
            break;

        if (clock_gettime(CLOCK_MONOTONIC, &now) != 0) {
            perror("clock_gettime");
            return EXIT_FAILURE;
        }

        if (elapsed_seconds(&start_time, &now) >= timeout_sec) {
            fprintf(stderr,
                    "ERROR: expected input device did not appear\n");
            printf("Status: FAIL\n");
            return EXIT_FAILURE;
        }

        sleep(1);
    }

    printf("[PASS] Input device: %s\n", input_path);
    printf("[PASS] Input name: %s\n", EXPECTED_INPUT_NAME);
    printf("[PASS] Capability: EV_KEY / KEY_ENTER\n");
    printf("Status: PASS\n");

    return EXIT_SUCCESS;
}
