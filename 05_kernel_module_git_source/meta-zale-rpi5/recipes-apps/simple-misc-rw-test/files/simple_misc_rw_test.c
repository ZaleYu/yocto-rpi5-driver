// SPDX-License-Identifier: MIT

/*
 * Validate the public read/write interface of /dev/simple_misc_rw.
 */

#include <errno.h>
#include <fcntl.h>
#include <getopt.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/stat.h>
#include <unistd.h>

#define DEFAULT_DEVICE   "/dev/simple_misc_rw"
#define DEFAULT_PAYLOAD  "yocto-git-source-test"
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
    printf("  --check              Run the default round-trip test.\n");
    printf("  --round-trip TEXT    Write and read back TEXT.\n");
    printf("  --write TEXT         Write TEXT to the device.\n");
    printf("  --read               Read the current driver buffer.\n");
    printf("  --device PATH        Override the device node.\n");
    printf("  -h, --help           Show this help.\n");
}

static int validate_device(const char *device)
{
    struct stat info;

    if (stat(device, &info) != 0) {
        perror("stat");
        return -1;
    }

    if (!S_ISCHR(info.st_mode)) {
        fprintf(stderr, "ERROR: %s is not a character device\n", device);
        return -1;
    }

    return 0;
}

static int write_payload(const char *device, const char *payload)
{
    int fd;
    size_t total = 0;
    size_t length = strlen(payload);

    fd = open(device, O_WRONLY);
    if (fd < 0) {
        perror("open for write");
        return -1;
    }

    while (total < length) {
        ssize_t result = write(fd, payload + total, length - total);

        if (result < 0) {
            if (errno == EINTR)
                continue;

            perror("write");
            close(fd);
            return -1;
        }

        if (result == 0) {
            fprintf(stderr, "ERROR: write returned zero\n");
            close(fd);
            return -1;
        }

        total += (size_t)result;
    }

    if (close(fd) != 0) {
        perror("close after write");
        return -1;
    }

    return 0;
}

static int read_payload(const char *device,
                        char *buffer,
                        size_t buffer_size,
                        size_t *length)
{
    int fd;
    ssize_t result;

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
    *length = (size_t)result;

    if (close(fd) != 0) {
        perror("close after read");
        return -1;
    }

    return 0;
}

static int round_trip(const char *device, const char *payload)
{
    char read_buffer[READ_BUFFER_SIZE];
    size_t read_length = 0;
    size_t payload_length = strlen(payload);

    if (payload_length >= READ_BUFFER_SIZE) {
        fprintf(stderr, "ERROR: payload is too large\n");
        return EXIT_FAILURE;
    }

    if (validate_device(device) != 0 ||
        write_payload(device, payload) != 0 ||
        read_payload(device,
                     read_buffer,
                     sizeof(read_buffer),
                     &read_length) != 0) {
        return EXIT_FAILURE;
    }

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

    while ((option = getopt_long(argc, argv, "cr:w:Rd:h",
                                 long_options, NULL)) != -1) {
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

    return optind == argc ? 0 : -1;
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
        return round_trip(options.device, options.payload);

    case COMMAND_WRITE:
        if (validate_device(options.device) != 0 ||
            write_payload(options.device, options.payload) != 0) {
            return EXIT_FAILURE;
        }
        printf("Wrote %zu bytes to %s\n",
               strlen(options.payload), options.device);
        return EXIT_SUCCESS;

    case COMMAND_READ: {
        char buffer[READ_BUFFER_SIZE];
        size_t length = 0;

        if (validate_device(options.device) != 0 ||
            read_payload(options.device,
                         buffer,
                         sizeof(buffer),
                         &length) != 0) {
            return EXIT_FAILURE;
        }

        printf("Read %zu bytes from %s\n", length, options.device);
        printf("Data: %s\n", buffer);
        return EXIT_SUCCESS;
    }
    }

    return EXIT_FAILURE;
}
