#include "jmdb_demo.h"
#include <jni.h>
#include <cstring>
#include <string>

extern "C" JNIEXPORT jbyteArray JNICALL Java_com_jobs_mobiledb_Demo_run(JNIEnv *env, jclass, jbyteArray data) {
    if (!data) return nullptr;
    auto size = env->GetArrayLength(data);
    if (size <= 0 || size > 65536) return nullptr;
    try {
        std::string input(size, '\0');
        env->GetByteArrayRegion(data, 0, size, reinterpret_cast<jbyte *>(input.data()));
        if (env->ExceptionCheck() || input.find('\0') != std::string::npos) return nullptr;
        char *result = jmdb_demo_run(input.c_str());
        if (!result) return nullptr;
        auto length = static_cast<jsize>(std::strlen(result));
        auto output = env->NewByteArray(length);
        if (output) env->SetByteArrayRegion(output, 0, length, reinterpret_cast<jbyte *>(result));
        jmdb_demo_release(result);
        return output;
    } catch (...) {
        return nullptr;
    }
}
