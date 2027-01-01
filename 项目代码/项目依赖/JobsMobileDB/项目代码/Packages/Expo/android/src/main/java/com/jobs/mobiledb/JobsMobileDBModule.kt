package com.jobs.mobiledb

import expo.modules.kotlin.modules.Module
import expo.modules.kotlin.modules.ModuleDefinition
import org.json.JSONObject

internal object Demo {
    init {
        System.loadLibrary("jmdb_demo")
    }

    external fun run(input: ByteArray): ByteArray?
}

class JobsMobileDBModule : Module() {
    override fun definition() = ModuleDefinition {
        Name("JobsMobileDBDemo")

        AsyncFunction("run") { json: String ->
            val root = checkNotNull(appContext.reactContext).noBackupFilesDir
            val request = JSONObject(json).put("dir", root.absolutePath)
            val output = Demo.run(request.toString().toByteArray(Charsets.UTF_8))
            checkNotNull(output).toString(Charsets.UTF_8)
        }
    }
}
