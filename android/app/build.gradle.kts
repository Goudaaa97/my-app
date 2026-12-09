import java.io.FileInputStream
import java.util.Properties

plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
    // Firebase Cloud Messaging: بيقرا google-services.json اللي في نفس المجلد
    id("com.google.gms.google-services")
}

// Release signing is read from android/key.properties, which is NOT in the repo.
// Put it on the build machine (or write it from CI secrets) with:
//   storeFile=../rafiq-release.jks   (path relative to android/)
//   storePassword=...
//   keyAlias=...
//   keyPassword=...
// When the file is missing the release build falls back to the debug key, so a
// plain `flutter build apk` still works on a fresh checkout.
val keystorePropsFile = rootProject.file("key.properties")
val keystoreProps = Properties().apply {
    if (keystorePropsFile.exists()) FileInputStream(keystorePropsFile).use { load(it) }
}

android {
    namespace = "app.rafiq.elhadid"
    // Health Connect package (phase 2) needs compileSdk 37; Flutter 3.50 defaults to 36.
    // Pinned explicitly so a Flutter upgrade cannot silently drop it.
    compileSdk = 37
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
        // Required by flutter_local_notifications (java.time backport on API < 26).
        isCoreLibraryDesugaringEnabled = true
    }

    // Release lint crashes on the firebase_core plugin (Android lint bug in
    // JavaDocParser, NoSuchMethodError). It is a lint crash, not a code problem,
    // and it blocks the release build, so the vital check is off for releases.
    lint {
        checkReleaseBuilds = false
        abortOnError = false
    }

    defaultConfig {
        applicationId = "app.rafiq.elhadid"
        // Same floor and target as the Kotlin v0.11 build.
        // Health Connect package (health 14) declares minSdk 26; a lower app floor fails the manifest merge.
        minSdk = 26
        // Google Play requires new apps and updates to target API 36 from 31 Aug 2026.
        targetSdk = 36
        // versionCode 11 / versionName 0.11.0, from pubspec.yaml (version: 0.11.0+11).
        // Do not use --split-per-abi: it rewrites versionCode to 1000 * abi and we
        // want the same 11 as the Kotlin build so the update installs over it.
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    signingConfigs {
        if (keystorePropsFile.exists()) {
            create("release") {
                keyAlias = keystoreProps["keyAlias"] as String
                keyPassword = keystoreProps["keyPassword"] as String
                storeFile = file(keystoreProps["storeFile"] as String)
                storePassword = keystoreProps["storePassword"] as String
            }
        }
    }

    buildTypes {
        release {
            signingConfig = if (keystorePropsFile.exists()) signingConfigs.getByName("release") else signingConfigs.getByName("debug")
            isMinifyEnabled = true
            isShrinkResources = true
            proguardFiles(getDefaultProguardFile("proguard-android-optimize.txt"), "proguard-rules.pro")
        }
    }
}

kotlin {
    compilerOptions {
        jvmTarget = org.jetbrains.kotlin.gradle.dsl.JvmTarget.JVM_17
    }
}

dependencies {
    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.4")
    // FileProvider لمشاركة ملف التحديث مع مُثبّت أندرويد.
    implementation("androidx.core:core-ktx:1.13.1")
}

flutter {
    source = "../.."
}
