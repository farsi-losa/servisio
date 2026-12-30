allprojects {
    repositories {
        google()
        mavenCentral()
    }
}

val newBuildDir: Directory = rootProject.layout.buildDirectory.dir("../../build").get()
rootProject.layout.buildDirectory.value(newBuildDir)

subprojects {
    val newSubprojectBuildDir: Directory = newBuildDir.dir(project.name)
    project.layout.buildDirectory.value(newSubprojectBuildDir)
}

// Samakan NDK untuk semua subproject (termasuk plugin seperti jni) ke NDK
// yang tersedia di mesin ini, agar tidak memakai NDK 28.2 yang rusak.
subprojects {
    afterEvaluate {
        if (project.hasProperty("android")) {
            project.extensions.findByName("android")?.let { ext ->
                try {
                    (ext as com.android.build.gradle.BaseExtension).ndkVersion =
                        "29.0.14033849"
                } catch (_: Exception) {
                }
            }
        }
    }
}
// AGP 9.3.1's lint crashes on some plugin sources (CommentDetector bug),
// so disable release lint checks for all Android subprojects.
subprojects {
    afterEvaluate {
        val androidExt = extensions.findByName("android") ?: return@afterEvaluate
        try {
            val lint = androidExt.javaClass.getMethod("getLint").invoke(androidExt)
            lint.javaClass.getMethod("setCheckReleaseBuilds", Boolean::class.java)
                .invoke(lint, false)
            lint.javaClass.getMethod("setAbortOnError", Boolean::class.java)
                .invoke(lint, false)
        } catch (_: Exception) {
        }
    }
}
subprojects {
    project.evaluationDependsOn(":app")
}

tasks.register<Delete>("clean") {
    delete(rootProject.layout.buildDirectory)
}
