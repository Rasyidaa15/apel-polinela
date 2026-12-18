allprojects {
    repositories {
        google()
        mavenCentral()
    }
}

val newBuildDir: Directory =
    rootProject.layout.buildDirectory
        .dir("../../build")
        .get()
rootProject.layout.buildDirectory.value(newBuildDir)

subprojects {
    val newSubprojectBuildDir: Directory = newBuildDir.dir(project.name)
    project.layout.buildDirectory.value(newSubprojectBuildDir)

    // Ensure plugin subprojects (e.g. flutter_face_liveness) compile against SDK 37
    // to satisfy transitive dependencies such as google_mlkit_* and tflite_flutter.
    plugins.withId("com.android.library") {
        extensions.configure(com.android.build.api.variant.LibraryAndroidComponentsExtension::class.java) {
            finalizeDsl { extension ->
                extension.compileSdk = 37
            }
        }
    }
}
subprojects {
    project.evaluationDependsOn(":app")
}

tasks.register<Delete>("clean") {
    delete(rootProject.layout.buildDirectory)
}
