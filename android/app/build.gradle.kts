import java.util.Properties

plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

// Release signing. A private key can come from android/key.properties or
// from SHELFLIFE_* environment variables (GitHub Actions secrets). Without
// one, release builds use the shared development key in debug.keystore, so
// any build can be installed over any other.
val keyProperties =
    Properties().apply {
        val file = rootProject.file("key.properties")
        if (file.exists()) file.inputStream().use { load(it) }
    }

fun signingValue(property: String, environment: String): String? =
    (keyProperties.getProperty(property) ?: System.getenv(environment))
        ?.takeIf { it.isNotBlank() }

android {
    namespace = "com.voilalz.shelflife"
    // flutter_local_notifications 23 compiles against API 37.
    compileSdk = 37
    ndkVersion = flutter.ndkVersion

    compileOptions {
        // Needed by flutter_local_notifications for scheduled notifications.
        isCoreLibraryDesugaringEnabled = true
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        applicationId = "com.voilalz.shelflife"
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName
        multiDexEnabled = true
    }

    signingConfigs {
        getByName("debug") {
            storeFile = file("debug.keystore")
            storePassword = "android"
            keyAlias = "androiddebugkey"
            keyPassword = "android"
        }
        signingValue("storeFile", "SHELFLIFE_KEYSTORE_FILE")?.let { path ->
            create("release") {
                storeFile = file(path)
                storePassword = signingValue("storePassword", "SHELFLIFE_KEYSTORE_PASSWORD")
                keyAlias = signingValue("keyAlias", "SHELFLIFE_KEY_ALIAS")
                keyPassword = signingValue("keyPassword", "SHELFLIFE_KEY_PASSWORD")
            }
        }
    }

    buildTypes {
        release {
            signingConfig =
                signingConfigs.findByName("release") ?: signingConfigs.getByName("debug")
        }
    }

    packaging {
        jniLibs {
            // Store native libraries compressed. The Flutter engine and the
            // OCR pipeline are large, and this roughly halves the APK; only
            // the phone's own ABI is unpacked when it is installed.
            useLegacyPackaging = true
        }
    }

    lint {
        // Android Lint from AGP 9.3 crashes while analysing image_picker's
        // Java sources (NoSuchMethodError in its doc-comment parser). Lint is
        // not needed to produce the APK, so skip the release-time check.
        checkReleaseBuilds = false
    }
}

// Release builds target ARM phones only (see --target-platform in CI). The
// Flutter Gradle plugin resets the ABI filters to include x86_64, so plugins
// would still ship x86_64 libraries without the Flutter engine, and an x86_64
// device would pick that folder and fail to start. Leave x86_64 out of release
// APKs so such devices refuse the install cleanly instead. Debug builds keep
// every ABI so emulators work.
androidComponents {
    onVariants(selector().withBuildType("release")) { variant ->
        variant.packaging.jniLibs.excludes.addAll(listOf("lib/x86_64/**", "**/x86_64/*.so"))
    }
}

kotlin {
    compilerOptions {
        jvmTarget = org.jetbrains.kotlin.gradle.dsl.JvmTarget.JVM_17
    }
}

dependencies {
    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.4")
    // ML Kit's Chinese model also reads Latin script, so one model covers
    // English, European and Chinese labels. It is bundled, so scanning works
    // offline and without Google Play services.
    implementation("com.google.mlkit:text-recognition-chinese:16.0.1")
}

flutter {
    source = "../.."
}
