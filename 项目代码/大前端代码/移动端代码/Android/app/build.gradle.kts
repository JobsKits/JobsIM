import groovy.json.JsonOutput
import groovy.json.JsonSlurper
import java.net.URI
import java.nio.file.Files
import java.security.MessageDigest
import java.security.cert.CertificateFactory
import java.security.cert.X509Certificate
import java.util.Base64

plugins {
    id("com.android.application")
    id("org.jetbrains.kotlin.plugin.compose")
    id("com.google.devtools.ksp")
}

val allowUnconfigured = providers.environmentVariable("JOBS_IM_ALLOW_UNCONFIGURED_BUILD").orNull == "1"
val explicitReceipt = providers.environmentVariable("JOBS_IM_FRONTEND_BUILD_RECEIPT").orNull?.takeIf { it.isNotBlank() }
val explicitState = providers.environmentVariable("JOBS_IM_DEPLOY_STATE").orNull?.takeIf { it.isNotBlank() }
val mobileDirectory = rootProject.file("../../../../.jobsim-local/mobile")
val useMobileFiles = !allowUnconfigured && explicitReceipt == null && explicitState == null &&
    (mobileDirectory.exists() || Files.isSymbolicLink(mobileDirectory.toPath()))
val receiptFile = when {
    explicitReceipt != null -> file(explicitReceipt)
    explicitState != null -> file(explicitState).resolve("frontend-build.json")
    useMobileFiles -> mobileDirectory.resolve("部署地址.json")
    else -> null
}
val buildReceipt = receiptFile?.let { path ->
    if (useMobileFiles) {
        require(mobileDirectory.isDirectory && !Files.isSymbolicLink(mobileDirectory.toPath()) &&
            !Files.isSymbolicLink(mobileDirectory.parentFile.toPath()) &&
            path.isFile && !Files.isSymbolicLink(path.toPath()) && path.length() in 1L..4096L) {
            "Invalid JobsIM mobile deployment receipt. Deploy this workspace again."
        }
    }
    val receipt = runCatching {
        JsonSlurper().parseText(providers.fileContents(layout.projectDirectory.file(path.path)).asText.get()) as? Map<*, *>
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
    if (useMobileFiles) {
        require(id.matches(Regex("(?i)[0-9a-f]{8}(-[0-9a-f]{4}){3}-[0-9a-f]{12}"))) {
            "Invalid JobsIM mobile deployment ID."
        }
        if (mode == "debug") {
            val octets = origin.host.split('.').mapNotNull { it.toIntOrNull() }
            require(octets.size == 4 && octets.joinToString(".") == origin.host && octets.all { it in 0..255 } &&
                (octets[0] == 10 || octets[0] == 192 && octets[1] == 168 ||
                    octets[0] == 172 && octets[1] in 16..31)) {
                "JobsIM mobile debug deployments require a private IPv4 address."
            }
        }
    }
    receipt
}

val explicitCA = providers.environmentVariable("JOBS_IM_FRONTEND_PUBLIC_CA_FILE").orNull?.takeIf { it.isNotBlank() }
val debugPublicCA = if (buildReceipt?.get("mode") == "debug") {
    val caFile = when {
        explicitCA != null -> file(explicitCA)
        useMobileFiles -> mobileDirectory.resolve("信任证书.crt")
        explicitReceipt == null && explicitState != null -> file(explicitState).resolve("TLS/ca.crt")
        else -> null
    }
    caFile?.let { path ->
        val certificate = runCatching {
            require(path.isFile && path.length() in 1L..65536L)
            if (useMobileFiles) require(!Files.isSymbolicLink(path.toPath()))
            val bytes = providers.fileContents(layout.projectDirectory.file(path.path)).asBytes.get()
            val ca = CertificateFactory.getInstance("X.509").generateCertificate(bytes.inputStream()) as X509Certificate
            if (useMobileFiles) {
                // CertificateFactory 只解析第一张证书，须额外拒绝尾随证书或私钥。
                val body = Base64.getEncoder().encodeToString(ca.encoded).chunked(64).joinToString("\n")
                require(bytes.toString(Charsets.US_ASCII).replace("\r\n", "\n").trim() ==
                    "-----BEGIN CERTIFICATE-----\n$body\n-----END CERTIFICATE-----")
            }
            ca
        }.getOrNull()
        require(certificate != null && certificate.basicConstraints >= 0) {
            "JOBS_IM_FRONTEND_PUBLIC_CA_FILE must contain the public CA certificate."
        }
        if (useMobileFiles) {
            certificate.checkValidity()
            val fingerprint = MessageDigest.getInstance("SHA-256").digest(certificate.encoded)
                .joinToString("") { "%02x".format(it) }
            require(fingerprint.equals((buildReceipt["caSha256"] as? String)?.replace(":", ""), ignoreCase = true)) {
                "JobsIM mobile CA does not match the deployment receipt."
            }
        }
        Base64.getEncoder().encodeToString(certificate.encoded)
    }.orEmpty()
} else ""

val frontendBuildConfigured = buildReceipt != null || allowUnconfigured
tasks.named("preBuild").configure {
    doFirst {
        check(frontendBuildConfigured) {
            "Deploy this JobsIM workspace first or set JOBS_IM_FRONTEND_BUILD_RECEIPT."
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
        buildConfigField("String", "JOBSIM_DEPLOYMENT_URL", JsonOutput.toJson(buildReceipt?.get("url") ?: ""))
        buildConfigField("String", "JOBSIM_DEPLOYMENT_ID", JsonOutput.toJson(buildReceipt?.get("deploymentId") ?: ""))
        buildConfigField("String", "JOBSIM_DEBUG_CA", "\"\"")
    }
    sourceSets {
        getByName("test").kotlin.directories.add("$rootDir/../../../../.测试/前端/Android/Unit")
        getByName("androidTest").kotlin.directories.add("$rootDir/../../../../.测试/前端/Android/Instrumentation")
        getByName("androidTest").assets.srcDir("$rootDir/../../../../.测试/前端/Android/InstrumentationAssets")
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
        release {
            isMinifyEnabled = false
            if (buildReceipt?.get("mode") == "debug") {
                buildConfigField("String", "JOBSIM_DEPLOYMENT_URL", "\"\"")
                buildConfigField("String", "JOBSIM_DEPLOYMENT_ID", "\"\"")
            }
        }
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
    // Host tests exercise the exact Android envelope code without android.jar stubs.
    testImplementation("org.json:json:20180813")
    androidTestImplementation("androidx.test.ext:junit:1.3.0")
    androidTestImplementation("androidx.test:runner:1.7.0")
}
ksp { arg("room.schemaLocation", "$projectDir/schemas") }
