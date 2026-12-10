import java.util.Properties

plugins {
id("com.android.application")
// The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
id("dev.flutter.flutter-gradle-plugin")
}

val keyInfo = Properties().apply {
rootProject.file("signing/key.properties").inputStream().use { load(it) }
}

android {
namespace = "com.nirmaankhata.app"
compileSdk = flutter.compileSdkVersion
ndkVersion = flutter.ndkVersion

compileOptions {
sourceCompatibility = JavaVersion.VERSION_17
targetCompatibility = JavaVersion.VERSION_17
}

defaultConfig {
// Never change this: a different ID installs as a separate, empty app.
applicationId = "com.nirmaankhata.app"
minSdk = flutter.minSdkVersion
targetSdk = flutter.targetSdkVersion
versionCode = flutter.versionCode
versionName = flutter.versionName
}

// Every release uses the same key, so a new version installs over the old
// one and keeps the saved records.
signingConfigs {
create("release") {
storeFile = rootProject.file("signing/nirmaan.jks")
storePassword = keyInfo.getProperty("storePassword")
keyAlias = keyInfo.getProperty("keyAlias")
keyPassword = keyInfo.getProperty("keyPassword")
}
}

buildTypes {
release {
signingConfig = signingConfigs.getByName("release")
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
