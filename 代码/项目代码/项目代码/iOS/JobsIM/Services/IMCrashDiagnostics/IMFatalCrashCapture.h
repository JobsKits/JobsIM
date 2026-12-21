//
//  IMFatalCrashCapture.h
//  JobsIM
//
//  Created by Jobs on 2026年11月28日，星期六.
//

#ifndef IMFatalCrashCapture_h
#define IMFatalCrashCapture_h

#include <stdint.h>

typedef struct {
    int64_t unixSeconds;
    int32_t signalNumber;
    int32_t signalCode;
} IMFatalCrashEvent;

void IMInstallFatalCrashCapture(const char * _Nonnull path);

#endif
