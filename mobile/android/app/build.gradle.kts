import java.util.Base64

plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

// Opt-in exclusivo del target manual; ausente en builds normales.
val f2ProbeRun = providers.gradleProperty("f2ProbeRun").orNull
val f2Defines = providers.gradleProperty("dart-defines").orNull.orEmpty()
    .split(",").filter { it.isNotEmpty() }.map {
        String(Base64.getDecoder().decode(it), Charsets.UTF_8)
    }
if (f2ProbeRun != null) {
    require(Regex("f2_09_probe_[1-9][0-9]{12,19}").matches(f2ProbeRun)) {
        "Identificador de diagnostico no valido."
    }
    require(providers.gradleProperty("target").orNull.orEmpty().replace('\\', '/')
        .endsWith("tool/f2_09_minimal_probe.dart") &&
        f2Defines.filter { it.startsWith("F2_09_MINIMAL_RUN=") } == listOf("F2_09_MINIMAL_RUN=$f2ProbeRun") &&
        f2Defines.filter { it.startsWith("F2_09_NATIVE_DIAGNOSTICS=") } == listOf("F2_09_NATIVE_DIAGNOSTICS=true")) {
        "El diagnostico requiere el target manual y defines coincidentes."
    }
    require(gradle.startParameter.taskNames.isNotEmpty() && gradle.startParameter.taskNames.all {
        it.substringAfterLast(':') in setOf("assembleDebug", "checkF2Probe", "compileDebugUnitTestKotlin")
    }) { "El diagnostico solo admite tareas debug explicitas." }
} else {
    require("F2_09_NATIVE_DIAGNOSTICS=true" !in f2Defines) { "Falta el opt-in f2ProbeRun." }
}

android {
    namespace = "com.example.alertafood"
    // Requisito de flutter_local_notifications 23.0.4; target/min no cambian.
    compileSdk = 37
    ndkVersion = flutter.ndkVersion

    compileOptions {
        isCoreLibraryDesugaringEnabled = true
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        // TODO: Specify your own unique Application ID (https://developer.android.com/studio/build/application-id.html).
        applicationId = "com.example.alertafood"
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        minSdk = 26
        targetSdk = flutter.targetSdkVersion
        // Uses the version code from pubspec.yaml. When using split APKs, 1000 * ABI_VERSION
        // is added automatically by Flutter. (https://developer.android.com/studio/build/configure-apk-splits#configure-APK-versions)
        // You can force using the value of versionCode by specifying the `-P force-version-code-ignoring-abi=true`
        // flag during build.
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    buildTypes {
        debug {
            if (f2ProbeRun != null) {
                manifestPlaceholders["applicationName"] = "com.example.alertafood.f2probe.F2ProbeApplication"
                buildConfigField("String", "F2_PROBE_RUN", "\"$f2ProbeRun\"")
            }
        }
        release {
            // Provisional: no publicar una versión release con esta configuración.
            // TODO: Add your own signing config for the release build.
            // Signing with the debug keys for now, so `flutter run --release` works.
            signingConfig = signingConfigs.getByName("debug")
        }
    }
}

if (f2ProbeRun != null) {
    // API ya presente en runtime por el plugin; referencia de compilacion opt-in.
    dependencies.add("debugCompileOnly", "androidx.work:work-runtime:2.11.2")
    android.buildFeatures.buildConfig = true
    android.sourceSets.getByName("debug").java.srcDir("src/f2Probe/kotlin")
    // Variante opt-in: conserva INTERNET de src/debug y retira SOLO el initializer WM.
    android.sourceSets.getByName("debug").manifest.srcFile("src/f2Probe/AndroidManifest.xml")
    android.sourceSets.getByName("testDebug").java.srcDir("src/f2ProbeTest/kotlin")
    tasks.register<JavaExec>("checkF2Probe") {
        dependsOn("compileDebugUnitTestKotlin")
        classpath(files(layout.buildDirectory.dir("tmp/kotlin-classes/debug"),
            layout.buildDirectory.dir("tmp/kotlin-classes/debugUnitTest")))
        // El check puro solo necesita stdlib, no variantes AAR/recursos Android.
        classpath(configurations.named("debugUnitTestRuntimeClasspath").map { config ->
            config.incoming.artifactView {
                attributes.attribute(org.gradle.api.artifacts.type.ArtifactTypeDefinition.ARTIFACT_TYPE_ATTRIBUTE, "jar")
                componentFilter { id ->
                    id is org.gradle.api.artifacts.component.ModuleComponentIdentifier && id.group == "org.jetbrains.kotlin"
                }
            }.files
        })
        mainClass.set("com.example.alertafood.f2probe.F2ProbeChecksKt")
        val temp = layout.buildDirectory.dir("f2-probe-jvm-temp").get().asFile
        systemProperty("java.io.tmpdir", temp.absolutePath)
        doFirst { temp.mkdirs() }
    }
}

kotlin {
    compilerOptions {
        jvmTarget = org.jetbrains.kotlin.gradle.dsl.JvmTarget.JVM_17
    }
}

flutter {
    source = "../.."
}

dependencies {
    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.4")
}
