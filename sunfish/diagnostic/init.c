// SPDX-License-Identifier: MIT
/* PID 1 for the sunfish RAM probe. The only mount is read-only sysfs.
 * Output uses the kernel-provided /dev/console, no serial or gadget setup. */
#include <errno.h>
#include <fcntl.h>
#include <signal.h>
#include <stdio.h>
#include <string.h>
#include <sys/mount.h>
#include <sys/utsname.h>
#include <unistd.h>

static int is_sunfish(void)
{
    char compat[512];
    int fd = open("/sys/firmware/devicetree/base/compatible", O_RDONLY);
    if (fd == -1)
        return 0;
    ssize_t count = read(fd, compat, sizeof(compat));
    close(fd);
    const char expected[] = "google,sunfish";
    return count >= (ssize_t)sizeof(expected)
        && memcmp(compat, expected, sizeof(expected)) == 0;
}

int main(void)
{
    if (getpid() != 1) {
        fputs("sunfish diagnostic requires PID 1\n", stderr);
        return 64;
    }
    int console = open("/dev/console", O_WRONLY | O_NOCTTY);
    if (console >= 0) {
        dup2(console, STDERR_FILENO);
        if (console != STDERR_FILENO)
            close(console);
    }
    struct utsname kernel;
    if (uname(&kernel) == 0)
        fprintf(stderr, "OmaMobile RAM diagnostic: %s %s\n", kernel.machine, kernel.release);
    if (mount("sysfs", "/sys", "sysfs", MS_RDONLY | MS_NOSUID | MS_NODEV | MS_NOEXEC, NULL))
        fprintf(stderr, "Cannot inspect board identity: %s\n", strerror(errno));
    else if (is_sunfish())
        fputs("OmaMobile RAM diagnostic: google,sunfish confirmed\n", stderr);
    else
        fputs("OmaMobile RAM diagnostic: board identity mismatch\n", stderr);
    fputs("Probe finished. No storage mounted. Waiting for manual reset.\n", stderr);
    for (;;)
        pause();
}
