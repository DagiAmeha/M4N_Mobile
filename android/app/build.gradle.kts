import java.util.Properties

plugins {
    id("com.android.application")
    id("kotlin-android")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
    id("com.google.gms.google-services")
}

val signingProperties = Properties().apply {
    val propertiesFile = rootProject.file("key.properties")
    if (propertiesFile.isFile) propertiesFile.inputStream().use(::load)
}

fun releaseSetting(environment: String, property: String): String? =
    System.getenv(environment)?.takeIf { it.isNotBlank() }
        ?: signingProperties.getProperty(property)?.takeIf { it.isNotBlank() }

val releaseApplicationId = releaseSetting("ANDROID_APPLICATION_ID", "applicationId")
val releaseStore = releaseSetting("CM_KEYSTORE_PATH", "storeFile")?.let(rootProject::file)
val releaseStorePassword = releaseSetting("CM_KEYSTORE_PASSWORD", "storePassword")
val releaseKeyAlias = releaseSetting("CM_KEY_ALIAS", "keyAlias")
val releaseKeyPassword = releaseSetting("CM_KEY_PASSWORD", "keyPassword")
val signingValues = listOf(releaseStore, releaseStorePassword, releaseKeyAlias, releaseKeyPassword)
val hasReleaseSigning = signingValues.all { it != null }
val allowUnsignedRelease = System.getenv("ALLOW_UNSIGNED_ANDROID_RELEASE") == "true"

android {
    namespace = "com.example.church_app"
    compileSdk = maxOf(36, flutter.compileSdkVersion)
    ndkVersion = "27.0.12077973"

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_11
        targetCompatibility = JavaVersion.VERSION_11
    }

    kotlinOptions {
        jvmTarget = JavaVersion.VERSION_11.toString()
    }

    defaultConfig {
        applicationId = "com.example.church_app"
        minSdk = flutter.minSdkVersion
        targetSdk = 36
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    signingConfigs {
        if (hasReleaseSigning) {
            create("upload") {
                storeFile = releaseStore
                storePassword = releaseStorePassword
                keyAlias = releaseKeyAlias
                keyPassword = releaseKeyPassword
            }
        }
    }

    buildTypes {
        release {
            isCrunchPngs = false
            if (hasReleaseSigning) signingConfig = signingConfigs.getByName("upload")
        }
    }
}

androidComponents {
    onVariants(selector().withBuildType("release")) { variant ->
        releaseApplicationId?.let(variant.applicationId::set)
    }
}

val checkReleaseSigning = tasks.register("checkReleaseSigning") {
    doLast {
        if (allowUnsignedRelease && signingValues.all { it == null }) return@doLast
        check(hasReleaseSigning && releaseStore?.isFile == true) {
            "Configure the upload key in android/key.properties or Codemagic before building a release."
        }
        check(!releaseApplicationId.isNullOrBlank()) {
            "Set the permanent Play package with ANDROID_APPLICATION_ID or applicationId in android/key.properties."
        }
        check(releaseKeyAlias != "androiddebugkey") {
            "Use your Play upload key for release builds."
        }
    }
}
tasks.matching { it.name == "preReleaseBuild" }.configureEach {
    dependsOn(checkReleaseSigning)
}

flutter {
    source = "../.."
}
