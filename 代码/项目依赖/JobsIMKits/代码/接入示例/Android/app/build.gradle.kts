plugins {
    id("com.android.application")
}

android {
    namespace = "com.jobs.im.example"
    compileSdk = 37
    defaultConfig {
        applicationId = "com.jobs.im.example"
        minSdk = 26
        targetSdk = 37
    }
    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }
    sourceSets["main"].java.srcDir("../Java")
    sourceSets["main"].kotlin.srcDir("../Kotlin")
}

dependencies {
    implementation(project(":imJava"))
    implementation(project(":imKotlin"))
}
