import groovy.json.JsonOutput
import groovy.json.JsonSlurper
import java.net.URI
import java.security.cert.CertificateFactory
import java.security.cert.X509Certificate
import java.util.Base64

plugins {
    id("com.android.application")
    id("org.jetbrains.kotlin.plugin.compose")
    id("com.google.devtools.ksp")
}

val buildReceipt = providers.environmentVariable("JOBS_IM_FRONTEND_BUILD_RECEIPT").orNull?.takeIf { it.isNotBlank() }?.let { path ->
    val receipt = runCatching {
        JsonSlurper().parseText(providers.fileContents(layout.projectDirectory.file(path)).asText.get()) as? Map<*, *>
    }.getOrNull()
    val mode = receipt?.get("mode") as? String
    val url = receipt?.get("url") as? String
    val id = receipt?.get("deploymentId") as? String
    val origin = url?.let { runCatching { URI(it) }.getOrNull() }
    require(mode in setOf("debug", "online") && id?.matches(Regex("[a-zA-Z0-9_-]{1,128}")) == true &&
        origin?.scheme == "https" && origin.host != null && origin.port in 1..65535 &&
        origin.userInfo == null && origin.rawPath.isEmpty() && origin.rawQuery == null && origin.rawFragment == null) {
        "JOBS_IM_FRONTEND_BUILD_RECEIPT must contain a public deployment receipt with an explicit HTTPS port."
    }
    Triple(mode.orEmpty(), url.orEmpty(), id.orEmpty())
}

val debugPublicCA = providers.environmentVariable("JOBS_IM_FRONTEND_PUBLIC_CA_FILE").orNull
    ?.takeIf { buildReceipt?.first == "debug" && it.isNotBlank() }?.let { path ->
        val certificate = runCatching {
            val bytes = providers.fileContents(layout.projectDirectory.file(path)).asBytes.get()
            require(bytes.size in 1..65536)
            CertificateFactory.getInstance("X.509").generateCertificate(bytes.inputStream()) as X509Certificate
        }.getOrNull()
        require(certificate != null && certificate.basicConstraints >= 0) {
            "JOBS_IM_FRONTEND_PUBLIC_CA_FILE must contain the public CA certificate."
        }
        Base64.getEncoder().encodeToString(certificate.encoded)
    }.orEmpty()

val frontendBuildConfigured = buildReceipt != null ||
    providers.environmentVariable("JOBS_IM_ALLOW_UNCONFIGURED_BUILD").orNull == "1"
tasks.named("preBuild").configure {
    doFirst {
        check(frontendBuildConfigured) {
            "Deploy JobsIM first and set JOBS_IM_FRONTEND_BUILD_RECEIPT to its frontend-build.json."
        }
    }
}

android {
    namespace = "com.jobs.im"
    compileSdk = 37
    defaultConfig {
        applicationId = "com.jobs.im"
        minSdk = 26
        targetSdk = 37
        versionCode = 1
        versionName = "0.1.0"
        testInstrumentationRunner = "androidx.test.runner.AndroidJUnitRunner"
        buildConfigField("String", "JOBSIM_DEPLOYMENT_URL", JsonOutput.toJson(buildReceipt?.second.orEmpty()))
        buildConfigField("String", "JOBSIM_DEPLOYMENT_ID", JsonOutput.toJson(buildReceipt?.third.orEmpty()))
        buildConfigField("String", "JOBSIM_DEBUG_CA", "\"\"")
    }
    sourceSets {
        getByName("test").kotlin.directories.add("$rootDir/../../../../测试/前端/Android/Unit")
        getByName("androidTest").kotlin.directories.add("$rootDir/../../../../测试/前端/Android/Instrumentation")
        getByName("androidTest").assets.srcDir("$rootDir/../../../../测试/前端/Android/InstrumentationAssets")
    }
    buildFeatures { compose = true; buildConfig = true }
    compileOptions { sourceCompatibility = JavaVersion.VERSION_17; targetCompatibility = JavaVersion.VERSION_17 }
    buildTypes {
        debug {
            val chunks = debugPublicCA.chunked(8192)
            if (chunks.isNotEmpty()) {
                val javaStrings = chunks.joinToString { JsonOutput.toJson(it) }
                buildConfigField("String", "JOBSIM_DEBUG_CA", "String.join(\"\", $javaStrings)")
            }
        }
        release { isMinifyEnabled = false }
    }
}
dependencies {
    implementation(project(":jobsmobiledb"))
    implementation(project(":jobsmediagrid"))
    implementation(platform("androidx.compose:compose-bom:2026.09.00"))
    implementation("androidx.activity:activity-compose:1.12.4")
    implementation("androidx.compose.material3:material3")
    implementation("androidx.compose.material:material-icons-core")
    implementation("androidx.lifecycle:lifecycle-viewmodel-compose:2.10.0")
    implementation("androidx.room:room-runtime:2.8.5")
    implementation("com.google.zxing:core:3.5.4")
    implementation("androidx.room:room-ktx:2.8.5")
    implementation("androidx.sqlite:sqlite-bundled:2.7.1")
    ksp("androidx.room:room-compiler:2.8.5")
    implementation("org.jetbrains.kotlinx:kotlinx-coroutines-android:1.10.2")
    implementation("com.squareup.okhttp3:okhttp:4.12.0")
    implementation("androidx.webkit:webkit:1.15.0")
    testImplementation("junit:junit:4.13.2")
    androidTestImplementation("androidx.test.ext:junit:1.3.0")
    androidTestImplementation("androidx.test:runner:1.7.0")
}
ksp { arg("room.schemaLocation", "$projectDir/schemas") }
