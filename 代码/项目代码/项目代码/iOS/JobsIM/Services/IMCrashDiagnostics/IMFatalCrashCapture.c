//
//  IMFatalCrashCapture.c
//  JobsIM
//
//  Created by Jobs on 2026年11月28日，星期六.
//

#include "IMFatalCrashCapture.h"
#include <errno.h>
#include <fcntl.h>
#include <limits.h>
#include <signal.h>
#include <string.h>
#include <time.h>
#include <unistd.h>

static char capturePath[PATH_MAX];

static void captureFatalSignal(int number, siginfo_t *info, void *context) {
    (void)context;
    const int savedErrno = errno;
    struct sigaction defaultAction = { .sa_handler = SIG_DFL };
    sigemptyset(&defaultAction.sa_mask);
    sigaction(number, &defaultAction, NULL);

    // The exclusive file open gives concurrent signals a single writer.
    int descriptor = open(capturePath, O_WRONLY | O_CREAT | O_EXCL | O_CLOEXEC | O_NOFOLLOW, 0600);
    if (descriptor >= 0) {
        const IMFatalCrashEvent event = {
            .unixSeconds = time(NULL),
            .signalNumber = number,
            .signalCode = info != NULL ? info->si_code : 0,
        };
        const char *bytes = (const char *)&event;
        size_t remaining = sizeof(event);
        while (remaining > 0) {
            ssize_t count = write(descriptor, bytes, remaining);
            if (count < 0 && errno == EINTR) {
                continue;
            }
            if (count <= 0) {
                break;
            }
            bytes += count;
            remaining -= (size_t)count;
        }
        close(descriptor);
    }

    // Hardware faults recur on return. Software-raised signals must be requeued for Apple CrashReporter.
    if (number == SIGABRT || info == NULL || info->si_code <= 0 ||
        info->si_code == SI_USER || info->si_code == SI_QUEUE) {
        raise(number);
    }
    errno = savedErrno;
}

void IMInstallFatalCrashCapture(const char *path) {
    size_t length = strlen(path);
    if (capturePath[0] != '\0' || length == 0 || length >= sizeof(capturePath)) {
        return;
    }
    memcpy(capturePath, path, length + 1);

    const int watched[] = { SIGABRT, SIGBUS, SIGFPE, SIGILL, SIGSEGV, SIGTRAP };
    struct sigaction action = { .sa_sigaction = captureFatalSignal, .sa_flags = SA_SIGINFO };
    sigfillset(&action.sa_mask);
    for (size_t index = 0; index < sizeof(watched) / sizeof(watched[0]); index++) {
        struct sigaction previous;
        int number = watched[index];
        if (sigaction(number, NULL, &previous) == 0 && previous.sa_handler == SIG_DFL) {
            sigaction(number, &action, NULL);
        }
    }
}
