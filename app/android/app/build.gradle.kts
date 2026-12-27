plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

// Google Play kaliti faqat GitHub Actions'da beriladi (play.yml).
val uploadKeystore: String? = System.getenv("ANDROID_KEYSTORE_PATH")

// Firebase loyihasining manzili (maxfiy emas, ilova ichida ochiq turadi).
// Berilmasa, ilova bildirishnomasiz ishlayveradi.
val firebase = mapOf(
    "google_app_id" to System.getenv("FIREBASE_APP_ID"),
    "google_api_key" to System.getenv("FIREBASE_API_KEY"),
    "project_id" to System.getenv("FIREBASE_PROJECT_ID"),
    "gcm_defaultSenderId" to System.getenv("FIREBASE_SENDER_ID"),
)

android {
    namespace = "com.patzer2gm.app"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        // TODO: Specify your own unique Application ID (https://developer.android.com/studio/build/application-id.html).
        applicationId = "com.patzer2gm.app"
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
        // Firebase ishga tushganda o'zini shu nomli matnlardan sozlaydi.
        firebase.forEach { (name, value) ->
            if (!value.isNullOrEmpty()) resValue("string", name, value)
        }
    }

    buildFeatures {
        resValues = true
    }

    // Boshqa shaxmat turlari dvijogi ishlatilmaydi, hajmni oshiradi.
    packaging {
        jniLibs {
            excludes += "**/libmultistockfish_variant.so"
        }
    }

    signingConfigs {
        if (uploadKeystore != null) {
            create("upload") {
                storeFile = file(uploadKeystore)
                storePassword = System.getenv("ANDROID_KEYSTORE_PASSWORD")
                keyAlias = "upload"
                keyPassword = System.getenv("ANDROID_KEYSTORE_PASSWORD")
            }
        }
    }

    buildTypes {
        release {
            // Kalit berilmasa debug kaliti: `flutter run --release` ishlayveradi.
            signingConfig = signingConfigs.getByName(
                if (uploadKeystore == null) "debug" else "upload"
            )
        }
    }
}

kotlin {
    compilerOptions {
        jvmTarget = org.jetbrains.kotlin.gradle.dsl.JvmTarget.JVM_17
    }
}

dependencies {
    implementation("com.google.firebase:firebase-messaging:26.0.3")
}

flutter {
    source = "../.."
}
