import java.util.Properties

plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

val releaseKeys = Properties()
val keyFile = rootProject.file("key.properties")
if (keyFile.isFile) keyFile.inputStream().use { releaseKeys.load(it) }
val ciKeystore = providers.environmentVariable("ANDROID_KEYSTORE_PATH").orNull

fun releaseProperty(name: String, environment: String): String {
    val value = if (ciKeystore == null) {
        releaseKeys.getProperty(name)
    } else {
        providers.environmentVariable(environment).orNull
    }
    return value ?: error("Missing Android release signing property: $name")
}

android {
    namespace = "dev.bitanon.authenticator"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        applicationId = "dev.bitanon.authenticator.v2"
        // Biometrics (local_auth), mobile_scanner and flutter_secure_storage
        // require API 23+.
        minSdk = maxOf(flutter.minSdkVersion, 23)
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    if (ciKeystore != null || keyFile.isFile) {
        signingConfigs {
            create("release") {
                storeFile = file(releaseProperty("storeFile", "ANDROID_KEYSTORE_PATH"))
                storePassword = releaseProperty("storePassword", "ANDROID_STORE_PASSWORD")
                keyAlias = releaseProperty("keyAlias", "ANDROID_KEY_ALIAS")
                keyPassword = releaseProperty("keyPassword", "ANDROID_KEY_PASSWORD")
            }
        }
    }

    buildTypes {
        release {
            signingConfig = signingConfigs.findByName("release")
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
