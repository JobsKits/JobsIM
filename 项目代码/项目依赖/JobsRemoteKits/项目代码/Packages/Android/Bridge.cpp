#include <jni.h>
#include "JobsRemoteKits.h"

#define JR_JNI(type, name) extern "C" JNIEXPORT type JNICALL Java_com_jobskits_remote_Session_##name

JR_JNI(jint, create)(JNIEnv *, jclass) {
    return static_cast<jint>(jr_new());
}

JR_JNI(void, release)(JNIEnv *, jclass, jint id) {
    jr_free(id);
}

JR_JNI(jint, readState)(JNIEnv *, jclass, jint id, jlong now) {
    return jr_state(id, now);
}

JR_JNI(jboolean, startView)(JNIEnv *, jclass, jint id) {
    return jr_start(id);
}

JR_JNI(jboolean, requestInput)(JNIEnv *, jclass, jint id) {
    return jr_request(id);
}

JR_JNI(jboolean, denyInput)(JNIEnv *, jclass, jint id) {
    return jr_deny(id);
}

JR_JNI(jboolean, revokeInput)(JNIEnv *, jclass, jint id) {
    return jr_revoke(id);
}

JR_JNI(jboolean, stopView)(JNIEnv *, jclass, jint id) {
    return jr_stop(id);
}

JR_JNI(jlong, grantInput)(JNIEnv *, jclass, jint id, jlong now, jlong ttl) {
    return jr_grant(id, now, ttl);
}

JR_JNI(jboolean, acceptInput)(JNIEnv *, jclass, jint id, jlong grant, jlong seq, jlong now) {
    return jr_accept(id, grant, seq, now);
}

JR_JNI(jint, pixel)(JNIEnv *, jclass, jdouble offset, jdouble extent, jint size) {
    return size > 0 ? jr_pixel(jr_map(offset, extent), size) : -1;
}
