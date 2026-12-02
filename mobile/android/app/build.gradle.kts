import groovy.json.JsonSlurper

plugins {
    id("com.android.application")
    id("kotlin-android")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

// Release signing reuses the existing FoodPeto key (android/foodpeto-release.jks at the project root)
// and its settings in android/keystore.json — the same files tools/build-apk.js uses. Nothing is copied.
// Same package + same key + higher versionCode = installed FoodPeto apps upgrade in place.
val legacyAndroid = rootProject.file("../../android")
val keystoreFile = File(legacyAndroid, "foodpeto-release.jks")
val keystoreJson = File(legacyAndroid, "keystore.json")
@Suppress("UNCHECKED_CAST")
val keystoreProps: Map<String, Any>? =
    if (keystoreFile.exists() && keystoreJson.exists()) JsonSlurper().parse(keystoreJson) as Map<String, Any> else null

android {
    namespace = "com.foodpeto.customer"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    kotlinOptions {
        jvmTarget = JavaVersion.VERSION_17.toString()
    }

    defaultConfig {
        // Existing customer app ID — the single FoodPeto app replaces it in place (decision A).
        applicationId = "com.foodpeto.mobileapp"
        minSdk = 26 // same as the existing APKs (Android 8+)
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    signingConfigs {
        if (keystoreProps != null) {
            create("release") {
                storeFile = keystoreFile
                storePassword = keystoreProps["storePassword"] as String
                keyAlias = keystoreProps["alias"] as String
                keyPassword = keystoreProps["storePassword"] as String
            }
        }
    }

    buildTypes {
        release {
            signingConfig = if (keystoreProps != null) signingConfigs.getByName("release") else signingConfigs.getByName("debug")
        }
    }
}

flutter {
    source = "../.."
}
