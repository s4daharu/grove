import java.util.Properties

plugins {
    id("com.android.application")
    id("kotlin-android")
    id("dev.flutter.flutter-gradle-plugin")
}

dependencies {
    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.4")
}

val keyProperties = Properties()
val keyPropertiesFile = rootProject.file("key.properties")
if (keyPropertiesFile.exists()) {
    keyPropertiesFile.inputStream().use { keyProperties.load(it) }
}

val releaseStoreFile = System.getenv("RELEASE_STORE_FILE")
    ?: (keyProperties["storeFile"] as String?)
val releaseStorePassword = System.getenv("RELEASE_STORE_PASSWORD")
    ?: (keyProperties["storePassword"] as String?)
val releaseKeyAlias = System.getenv("RELEASE_KEY_ALIAS")
    ?: (keyProperties["keyAlias"] as String?)
val releaseKeyPassword = System.getenv("RELEASE_KEY_PASSWORD")
    ?: (keyProperties["keyPassword"] as String?)

val hasReleaseKeystore = !releaseStoreFile.isNullOrBlank() && (
    rootProject.file(releaseStoreFile).exists() || file(releaseStoreFile).exists()
)

android {
    namespace = "com.worktracker.app"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
        isCoreLibraryDesugaringEnabled = true
    }

    kotlinOptions {
        jvmTarget = JavaVersion.VERSION_17.toString()
    }

    signingConfigs {
        create("release") {
            if (hasReleaseKeystore) {
                val resolvedStoreFile = if (rootProject.file(releaseStoreFile!!).exists()) {
                    rootProject.file(releaseStoreFile)
                } else {
                    file(releaseStoreFile)
                }
                storeFile = resolvedStoreFile
                storePassword = releaseStorePassword
                keyAlias = releaseKeyAlias
                keyPassword = releaseKeyPassword
            }
        }
    }

    defaultConfig {
        applicationId = "com.worktracker.app"
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    buildTypes {
        release {
            if (hasReleaseKeystore) {
                signingConfig = signingConfigs.getByName("release")
            }
        }
    }
}

flutter {
    source = "../.."
}
