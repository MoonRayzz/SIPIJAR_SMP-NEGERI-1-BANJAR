// File: android/app/build.gradle.kts
// VERSI 2.1 (PERBAIKAN IMPORT .KTS)
// 1. (V2.0) Mengganti sintaks Groovy ke Kotlin.
// 2. (V2.1) Menambahkan `import java.util.Properties` di baris paling atas
//    untuk memperbaiki error "Unresolved reference: util".
// 3. (V2.1) Mengubah `java.util.Properties()` menjadi `Properties()`
//    karena class-nya sudah diimpor.

import java.util.Properties // <-- 1. TAMBAHKAN IMPORT INI

plugins {
    id("com.android.application")
    // START: FlutterFire Configuration
    id("com.google.gms.google-services")
    // END: FlutterFire Configuration
    id("kotlin-android")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

// --- BLOK 1: MEMBACA 'key.properties' DALAM SINTAKS KOTLIN ---
val keystorePropertiesFile = rootProject.file("android/key.properties")
val keystoreProperties = Properties() // <-- 2. UBAH BARIS INI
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

    // --- BLOK 2: 'signingConfigs' DALAM SINTAKS KOTLIN ---
    signingConfigs {
        create("release") { // Menggunakan create("release")
            if (keystoreProperties.getProperty("storeFile") != null) {
                storeFile = file(keystoreProperties.getProperty("storeFile"))
                storePassword = keystoreProperties.getProperty("storePassword")
                keyAlias = keystoreProperties.getProperty("keyAlias")
                keyPassword = keystoreProperties.getProperty("keyPassword")
            }
        }
    }
    // --- AKHIR BLOK 2 ---

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_11
        targetCompatibility = JavaVersion.VERSION_11
    }

    kotlinOptions {
        jvmTarget = JavaVersion.VERSION_11.toString()
    }

    defaultConfig {
        // TODO: Specify your own unique Application ID (https://developer.android.com/studio/build/application-id.html).
        applicationId = "com.example.sipijar"
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    buildTypes {
        // --- BLOK 3: 'buildTypes' DALAM SINTAKS KOTLIN ---
        getByName("release") { // Menggunakan getByName("release")
            // TODO: Add your own signing config for the release build.
            // Signing with the debug keys for now, so `flutter run --release` works.
            
            // Mengganti 'debug' dengan 'release'
            signingConfig = signingConfigs.getByName("release") 
        }
        // --- AKHIR BLOK 3 ---
    }
}

flutter {
    source = "../.."
}

// Tambahkan ini di bagian paling bawah jika belum ada
dependencies {
    implementation(platform("com.google.firebase:firebase-bom:33.1.2"))
}