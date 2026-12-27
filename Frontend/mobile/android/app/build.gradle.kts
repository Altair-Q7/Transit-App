import java.util.Base64

plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

// One source tree, two installable identities. The normal connected build keeps
// its existing package and manifest; demo builds cannot replace its app data.
val offlineDemo = (project.findProperty("dart-defines") as? String)
    ?.split(",")
    ?.map { String(Base64.getDecoder().decode(it), Charsets.UTF_8) }
    ?.contains("SARATHY_OFFLINE_DEMO=true") == true

android {
    namespace = "in.sarathy.schooldemo"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        // Separate identity for this fictional school frontend demonstration.
        applicationId = if (offlineDemo) "in.sarathy.schooldemo.offline" else "in.sarathy.schooldemo"
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName + if (offlineDemo) "-offline" else ""
    }

    if (offlineDemo) {
        sourceSets.getByName("main").manifest.srcFile("src/offline/AndroidManifest.xml")
    }

    buildTypes {
        release {
            // Installation-test release only. A store release needs its own
            // production signing key; this project never loads one.
            signingConfig = signingConfigs.getByName("debug")
            proguardFiles(
                getDefaultProguardFile("proguard-android-optimize.txt"),
                "proguard-rules.pro",
            )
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
