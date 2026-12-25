import java.util.Properties

plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

// Your own signing key, described in android/key.properties. That file never
// goes into git: https://docs.flutter.dev/deployment/android#sign-the-app
val ownKey = Properties()
rootProject.file("key.properties").takeIf { it.exists() }?.inputStream()?.use { ownKey.load(it) }

android {
    namespace = "com.example.ajdabiya_play"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        // The app's name for Google Play and the phone. It cannot change after the first release.
        applicationId = "ly.ajdabiyaplay.app"
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        // Uses the version code from pubspec.yaml. When using split APKs, 1000 * ABI_VERSION
        // is added automatically by Flutter. (https://developer.android.com/studio/build/configure-apk-splits#configure-APK-versions)
        // You can force using the value of versionCode by specifying the `-P force-version-code-ignoring-abi=true`
        // flag during build.
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    signingConfigs {
        // One fixed key for trial copies, wherever they are built: a new copy then
        // installs over the old one on a phone. Everyone can read this key, so it
        // is for trying only. Google Play refuses it.
        getByName("debug") {
            storeFile = file("trial.keystore")
            storePassword = "android"
            keyAlias = "androiddebugkey"
            keyPassword = "android"
        }
        if (ownKey.isNotEmpty()) {
            create("own") {
                storeFile = rootProject.file(ownKey.getProperty("storeFile"))
                storePassword = ownKey.getProperty("storePassword")
                keyAlias = ownKey.getProperty("keyAlias")
                keyPassword = ownKey.getProperty("keyPassword")
            }
        }
    }

    // Some plugins bring a file for x86 processors even when Flutter builds for
    // phones only. Android would then take the app for an x86 one, and it would
    // not start in an emulator that can run phone apps.
    val platforms = project.findProperty("target-platform") as String?
    if (platforms != null && "x64" !in platforms) {
        packaging.jniLibs.excludes.add("lib/x86*/**")
    }

    // A copy for trying on phones without a server on the internet (build_apk
    // makes it): it may also talk to one on the same Wi-Fi, which has no https.
    if (project.hasProperty("trial")) {
        sourceSets.getByName("release").manifest.srcFile("src/profile/AndroidManifest.xml")
    }

    // People pass an APK around, so it is packed small: 20 MB instead of 40. The
    // Play store packs its bundles by itself.
    if (gradle.startParameter.taskNames.none { it.contains("bundle", ignoreCase = true) }) {
        packaging.jniLibs.useLegacyPackaging = true
    }

    buildTypes {
        release {
            // Without key.properties this is a trial copy: do not hand it out.
            signingConfig = signingConfigs.findByName("own") ?: signingConfigs.getByName("debug")
        }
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
