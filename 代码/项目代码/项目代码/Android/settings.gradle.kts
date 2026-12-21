pluginManagement { repositories { google(); mavenCentral(); gradlePluginPortal() } }
dependencyResolutionManagement { repositoriesMode.set(RepositoriesMode.FAIL_ON_PROJECT_REPOS); repositories { google(); mavenCentral() } }
rootProject.name = "JobsIMAndroid"
include(":app")
include(":jobsmediagrid")
include(":jobsmobiledb")
project(":jobsmobiledb").projectDir = file("../../../项目依赖/JobsMobileDB/代码/项目代码/Packages/Android")
