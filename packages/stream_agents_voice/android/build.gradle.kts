group = "io.getstream.agents.voice"
version = "1.0"

buildscript {
    val kotlinVersion = "2.3.0"
    repositories {
        google()
        mavenCentral()
    }

    dependencies {
        classpath("com.android.tools.build:gradle:8.13.1")
        classpath("org.jetbrains.kotlin:kotlin-gradle-plugin:$kotlinVersion")
    }
}

allprojects {
    repositories {
        google()
        mavenCentral()
    }
}

plugins {
    id("com.android.library")
}

// Said here, since otherwise two end the build in an error that names neither, and with none it is
// only a call that says so.
val webRtcPlugins =
    listOf("stream_webrtc_flutter", "stream_webrtc_flutter_audio_only").filter {
        rootProject.findProject(":$it") != null
    }
if (webRtcPlugins.isEmpty()) {
    throw GradleException(
        "The voice calls of stream_agents_voice need a WebRTC plugin, and this app has none. Add " +
            "stream_webrtc_flutter_audio_only to its pubspec.yaml, or stream_video_flutter 2, " +
            "which brings its own.",
    )
}
if (webRtcPlugins.size > 1) {
    throw GradleException(
        "This app has two WebRTC plugins, and only one can be in an app. Remove " +
            "stream_webrtc_flutter_audio_only from its pubspec.yaml: stream_webrtc_flutter, which " +
            "Stream Video 2 brings, does the voice calls of stream_agents_voice too. With an older " +
            "Stream Video, update that to 2 as well.",
    )
}

android {
    namespace = "io.getstream.agents.voice"
    compileSdk = flutter.compileSdkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        minSdk = 24
    }

    testOptions {
        unitTests.all { it.useJUnitPlatform() }
    }
}

kotlin {
    compilerOptions {
        jvmTarget = org.jetbrains.kotlin.gradle.dsl.JvmTarget.JVM_17
    }
}

dependencies {
    testImplementation("org.jetbrains.kotlin:kotlin-test")
}
