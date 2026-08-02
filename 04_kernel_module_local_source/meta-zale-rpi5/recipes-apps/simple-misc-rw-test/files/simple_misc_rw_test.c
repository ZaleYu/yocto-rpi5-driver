// SPDX-License-Identifier: MIT

/*
 * simple_misc_rw_test.c
 *
 * Purpose
 *
 * Validate the public userspace interface of the simple_misc_rw driver.
 * The test does not require a test-only ioctl or sysfs attribute.
 *
 * Round-trip flow:
 *
 *      open device for write
 *          |
 *          v
 *      write payload
 *          |
 *          v
 *      close and reopen for read
 *          |
 *          v
 *      read payload
 *          |
 *          v
 *      compare exact bytes
 */

#include <errno.h>
#include <fcntl.h>
#include <getopt.h>
#include <stdbool.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/stat.h>
#include <unistd.h>

#define DEFAULT_DEVICE  "/dev/simple_misc_rw"
#define DEFAULT_PAYLOAD "yocto-local-source-test"
#define READ_BUFFER_SIZE 256

struct options {
    const char *device;
    const char *payload;
    enum {
        COMMAND_CHECK,
        COMMAND_ROUND_TRIP,
        COMMAND_WRITE,
        COMMAND_READ
    } command;
};

static void print_usage(const char *program_name)
{
    printf("Usage: %s [options]\n", program_name);
    printf("\n");
    printf("Options:\n");
    printf("  --check              Run the default automated validation.\n");
    printf("  --round-trip TEXT    Write and read back TEXT.\n");
    printf("  --write TEXT         Write TEXT to the device.\n");
    printf("  --read               Read the current driver buffer.\n");
    printf("  --device PATH        Override the device node.\n");
    printf("  -h, --help           Show this help message.\n");
}

static int write_all(int fd, const char *buffer, size_t length)
{
    size_t total = 0;

    while (total < length) {
        ssize_t written = write(fd, buffer + total, length - total);

        if (written < 0) {
            if (errno == EINTR)
                continue;

            perror("write");
            return -1;
        }

        if (written == 0) {
            fprintf(stderr, "ERROR: write returned zero\n");
            return -1;
        }

        total += (size_t)written;
    }

    return 0;
}

static int write_payload(const char *device, const char *payload)
{
    int fd;
    int result;

    fd = open(device, O_WRONLY);
    if (fd < 0) {
        perror("open for write");
        return -1;
    }

    result = write_all(fd, payload, strlen(payload));

    if (close(fd) != 0) {
        perror("close after write");
        result = -1;
    }

    return result;
}

static int read_payload(const char *device,
                        char *buffer,
                        size_t buffer_size,
                        size_t *read_length)
{
    int fd;
    ssize_t result;

    if ((buffer == NULL) || (buffer_size < 2U) || (read_length == NULL)) {
        errno = EINVAL;
        return -1;
    }

    fd = open(device, O_RDONLY);
    if (fd < 0) {
        perror("open for read");
        return -1;
    }

    do {
        result = read(fd, buffer, buffer_size - 1U);
    } while ((result < 0) && (errno == EINTR));

    if (result < 0) {
        perror("read");
        close(fd);
        return -1;
    }

    buffer[result] = '\0';
    *read_length = (size_t)result;

    if (close(fd) != 0) {
        perror("close after read");
        return -1;
    }

    return 0;
}

static int validate_device_node(const char *device)
{
    struct stat device_stat;

    if (stat(device, &device_stat) != 0) {
        perror("stat device");
        return -1;
    }

    if (!S_ISCHR(device_stat.st_mode)) {
        fprintf(stderr, "ERROR: %s is not a character device\n", device);
        return -1;
    }

    return 0;
}

static int run_round_trip(const char *device, const char *payload)
{
    char read_buffer[READ_BUFFER_SIZE];
    size_t read_length = 0;
    size_t payload_length = strlen(payload);

    if (payload_length >= READ_BUFFER_SIZE) {
        fprintf(stderr, "ERROR: payload is too large\n");
        return EXIT_FAILURE;
    }

    if (validate_device_node(device) != 0)
        return EXIT_FAILURE;

    if (write_payload(device, payload) != 0)
        return EXIT_FAILURE;

    if (read_payload(device,
                     read_buffer,
                     sizeof(read_buffer),
                     &read_length) != 0)
        return EXIT_FAILURE;

    printf("Device: %s\n", device);
    printf("Write payload: %s\n", payload);
    printf("Read payload: %s\n", read_buffer);
    printf("Written bytes: %zu\n", payload_length);
    printf("Read bytes: %zu\n", read_length);

    if ((read_length != payload_length) ||
        (memcmp(read_buffer, payload, payload_length) != 0)) {
        printf("Status: FAIL\n");
        return EXIT_FAILURE;
    }

    printf("Status: PASS\n");
    return EXIT_SUCCESS;
}

static int parse_options(int argc, char *argv[], struct options *options)
{
    static const struct option long_options[] = {
        { "check",      no_argument,       NULL, 'c' },
        { "round-trip", required_argument, NULL, 'r' },
        { "write",      required_argument, NULL, 'w' },
        { "read",       no_argument,       NULL, 'R' },
        { "device",     required_argument, NULL, 'd' },
        { "help",       no_argument,       NULL, 'h' },
        { NULL,           0,                 NULL,  0  }
    };
    int option;

    options->device = DEFAULT_DEVICE;
    options->payload = DEFAULT_PAYLOAD;
    options->command = COMMAND_CHECK;

    while ((option = getopt_long(argc,
                                 argv,
                                 "cr:w:Rd:h",
                                 long_options,
                                 NULL)) != -1) {
        switch (option) {
        case 'c':
            options->command = COMMAND_CHECK;
            options->payload = DEFAULT_PAYLOAD;
            break;

        case 'r':
            options->command = COMMAND_ROUND_TRIP;
            options->payload = optarg;
            break;

        case 'w':
            options->command = COMMAND_WRITE;
            options->payload = optarg;
            break;

        case 'R':
            options->command = COMMAND_READ;
            break;

        case 'd':
            options->device = optarg;
            break;

        case 'h':
            print_usage(argv[0]);
            exit(EXIT_SUCCESS);

        default:
            return -1;
        }
    }

    if (optind != argc)
        return -1;

    return 0;
}

int main(int argc, char *argv[])
{
    struct options options;

    if (parse_options(argc, argv, &options) != 0) {
        print_usage(argv[0]);
        return EXIT_FAILURE;
    }

    switch (options.command) {
    case COMMAND_CHECK:
    case COMMAND_ROUND_TRIP:
        return run_round_trip(options.device, options.payload);

    case COMMAND_WRITE:
        if (validate_device_node(options.device) != 0)
            return EXIT_FAILURE;

        if (write_payload(options.device, options.payload) != 0)
            return EXIT_FAILURE;

        printf("Wrote %zu bytes to %s\n",
               strlen(options.payload),
               options.device);
        return EXIT_SUCCESS;

    case COMMAND_READ: {
        char buffer[READ_BUFFER_SIZE];
        size_t length = 0;

        if (validate_device_node(options.device) != 0)
            return EXIT_FAILURE;

        if (read_payload(options.device,
                         buffer,
                         sizeof(buffer),
                         &length) != 0)
            return EXIT_FAILURE;

        printf("Read %zu bytes from %s\n", length, options.device);
        printf("Data: %s\n", buffer);
        return EXIT_SUCCESS;
    }
    }

    return EXIT_FAILURE;
}
