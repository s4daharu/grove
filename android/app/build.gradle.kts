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
val ciFastRelease = (System.getenv("CI_FAST_RELEASE") ?: "false").toBoolean()
val ciUniversalApk = (System.getenv("CI_UNIVERSAL_APK") ?: "false").toBoolean()
val isCiBuild = (System.getenv("CI") ?: "false").toBoolean()
val localFullRelease = (System.getenv("LOCAL_FULL_RELEASE") ?: "false").toBoolean()
val enableReleaseOptimizations = if (isCiBuild) !ciFastRelease else localFullRelease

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
        // Android update identity. The namespace above intentionally stays
        // com.worktracker.app — it is the internal class package only.
        applicationId = "com.grove.app"
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    packaging {
        jniLibs {
            useLegacyPackaging = true
            if (isCiBuild && !ciUniversalApk) {
                excludes += setOf(
                    "lib/armeabi-v7a/**",
                    "lib/x86/**",
                    "lib/x86_64/**",
                )
            }
        }
    }

    buildTypes {
        release {
            if (hasReleaseKeystore) {
                signingConfig = signingConfigs.getByName("release")
            }
            isMinifyEnabled = enableReleaseOptimizations
            isShrinkResources = enableReleaseOptimizations
            proguardFiles(getDefaultProguardFile("proguard-android-optimize.txt"), "proguard-rules.pro")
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
