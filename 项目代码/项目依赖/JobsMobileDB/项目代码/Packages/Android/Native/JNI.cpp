#include "jmdb.h"
#include <jni.h>
#include <limits>
#include <memory>
#include <new>

extern "C" JNIEXPORT jbyteArray JNICALL
Java_com_jobs_mobiledb_JobsMobileDB_nativeCall(JNIEnv *env, jclass, jbyteArray input) {
    if (!input) {
        return nullptr;
    }
    const auto size = env->GetArrayLength(input);
    if (size <= 0 || size > 1024 * 1024) {
        return nullptr;
    }

    // Modified UTF-8 from GetStringUTFChars would break embedded NUL and emoji.
    std::unique_ptr<jbyte[]> bytes(new (std::nothrow) jbyte[size]);
    if (!bytes) {
        return nullptr;
    }
    env->GetByteArrayRegion(input, 0, size, bytes.get());
    if (env->ExceptionCheck()) {
        return nullptr;
    }

    const auto result = jmdb_call(JMDB_ABI, reinterpret_cast<const char *>(bytes.get()), size);
    jbyteArray output = nullptr;
    if (result.data && result.size <= std::numeric_limits<jsize>::max()) {
        const auto length = static_cast<jsize>(result.size);
        output = env->NewByteArray(length);
        if (output) {
            env->SetByteArrayRegion(output, 0, length, reinterpret_cast<const jbyte *>(result.data));
        }
    }
    jmdb_free(result);
    return output;
}
