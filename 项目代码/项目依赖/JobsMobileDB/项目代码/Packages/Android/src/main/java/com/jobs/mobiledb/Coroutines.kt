package com.jobs.mobiledb

import kotlinx.coroutines.suspendCancellableCoroutine
import org.json.JSONObject

// A cancelled continuation says nothing about the commit. Resolve with the same operation ID.
suspend fun JobsMobileDB.execute(command: JSONObject): JSONObject =
    suspendCancellableCoroutine { continuation ->
        val request = command.optString("request")
        val result = call(command)
        continuation.invokeOnCancellation {
            result.cancel(false)
            if (request.isNotEmpty()) {
                runCatching { cancel(request) }
            }
        }
        result.whenComplete { value, failure ->
            if (failure == null) {
                continuation.resumeWith(Result.success(value))
            } else {
                continuation.resumeWith(Result.failure(failure))
            }
        }
    }
