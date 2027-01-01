pluginManagement {
    repositories {
        google()
        mavenCentral()
        gradlePluginPortal()
    }
    plugins {
        id("com.android.library") version "9.5.3"
    }
    resolutionStrategy {
        eachPlugin {
            if (requested.id.id in setOf("com.android.library", "com.android.application")) {
                useModule("com.android.tools.build:gradle:9.5.3")
            }
        }
    }
}

dependencyResolutionManagement {
    repositoriesMode.set(RepositoriesMode.FAIL_ON_PROJECT_REPOS)
    repositories {
        google()
        mavenCentral()
    }
}

rootProject.name = "JobsIMKitsExample"
include(":app", ":imJava", ":imKotlin")
project(":imJava").projectDir = file("../../../项目代码/Android/Java")
project(":imKotlin").projectDir = file("../../../项目代码/Android/Kotlin")
