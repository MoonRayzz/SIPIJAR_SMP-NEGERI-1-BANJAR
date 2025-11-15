// File: android/app/build.gradle.kts
// VERSI 2.2 (PERBAIKAN PATH 'key.properties')
// 1. (V2.1) Menambahkan import java.util.Properties.
// 2. (V2.2) Memperbaiki path ke 'key.properties'.
//    Mengganti `rootProject.file("android/key.properties")` (yang salah)
//    menjadi `rootProject.file("key.properties")` (yang benar).

import java.util.Properties // Import ini sudah benar

plugins {
    id("com.android.application")
    // START: FlutterFire Configuration
    id("com.google.gms.google-services")
    // END: FlutterFire Configuration
    id("kotlin-android")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

// --- BLOK 1: PERBAIKAN DI SINI ---
// Path yang benar adalah 'key.properties' (relatif dari rootProject 'android/')
val keystorePropertiesFile = rootProject.file("key.properties")
val keystoreProperties = Properties()
if (keystorePropertiesFile.exists()) {
    keystorePropertiesFile.reader(Charsets.UTF_8).use { reader ->
        keystoreProperties.load(reader)
    }
}
// --- AKHIR BLOK 1 ---

android {
    namespace = "com.example.sipijar"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    signingConfigs {
        create("release") { 
            if (keystoreProperties.getProperty("storeFile") != null) {
                // Path 'upload-keystore.jks' (dari key.properties)
                // sekarang akan dicari relatif dari 'android/app/'
                // yaitu: 'android/app/upload-keystore.jks', yang mana sudah BENAR.
                storeFile = file(keystoreProperties.getProperty("storeFile"))
                storePassword = keystoreProperties.getProperty("storePassword")
                keyAlias = keystoreProperties.getProperty("keyAlias")
                keyPassword = keystoreProperties.getProperty("keyPassword")
            }
        }
    }

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_11
        targetCompatibility = JavaVersion.VERSION_11
    }

    kotlinOptions {
        jvmTarget = JavaVersion.VERSION_11.toString()
    }

    defaultConfig {
        applicationId = "com.example.sipijar"
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    buildTypes {
        getByName("release") { 
            signingConfig = signingConfigs.getByName("release") 
        }
    }
}

flutter {
    source = "../.."
}

dependencies {
    implementation(platform("com.google.firebase:firebase-bom:33.1.2"))
}