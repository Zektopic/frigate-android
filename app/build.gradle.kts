plugins {
    id("com.android.application")
    id("org.jetbrains.kotlin.android")
    id("com.google.devtools.ksp")
    id("com.google.dagger.hilt.android")
}

android {
    namespace = "com.zektopic.frigate"
    compileSdk = 36

    defaultConfig {
        applicationId = "com.zektopic.frigate"
        minSdk = 26
        targetSdk = 34
        versionCode = (project.findProperty("versionCode") as String?)?.toIntOrNull() ?: 1
        versionName = (project.findProperty("versionName") as String?)?.takeIf { it.isNotBlank() } ?: "1.0.0"

        testInstrumentationRunner = "androidx.test.runner.AndroidJUnitRunner"
        vectorDrawables {
            useSupportLibrary = true
        }
    }

    val releaseKeystorePath = System.getenv("RELEASE_KEYSTORE_PATH")?.takeIf { it.isNotBlank() }
    signingConfigs {
        if (releaseKeystorePath != null && file(releaseKeystorePath).exists()) {
            create("release") {
                storeFile = file(releaseKeystorePath)
                storePassword = System.getenv("RELEASE_KEYSTORE_PASSWORD") ?: ""
                keyAlias = System.getenv("RELEASE_KEY_ALIAS") ?: ""
                keyPassword = System.getenv("RELEASE_KEY_PASSWORD") ?: ""
            }
        }
    }

    buildTypes {
        release {
            isMinifyEnabled = false
            proguardFiles(
                getDefaultProguardFile("proguard-android-optimize.txt"),
                "proguard-rules.pro"
            )
            signingConfigs.findByName("release")?.let {
                signingConfig = it
            }
        }
    }
    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_11
        targetCompatibility = JavaVersion.VERSION_11
    }
    kotlinOptions {
        jvmTarget = "11"
    }
    buildFeatures {
        compose = true
    }
    composeOptions {
        kotlinCompilerExtensionVersion = "1.5.15"
    }
    packaging {
        resources {
            excludes += "/META-INF/{AL2.0,LGPL2.1}"
            excludes += "/META-INF/INDEX.LIST"
            excludes += "/META-INF/io.netty.versions.properties"
        }
        jniLibs {
            useLegacyPackaging = false
        }
    }
    testOptions {
        unitTests.isReturnDefaultValues = true
        // Robolectric renders the screenshot tests and needs the merged resources.
        unitTests.isIncludeAndroidResources = true
        unitTests.all { test ->
            // Screenshots are rendered on request, not on every test run:
            //   ./gradlew testDebugUnitTest -Pscreenshots
            val screenshots = project.hasProperty("screenshots")
            test.systemProperty("frigate.screenshots", screenshots.toString())
            test.systemProperty("roborazzi.test.record", screenshots.toString())
            test.systemProperty("frigate.screenshots.dir", rootProject.file("docs/screenshots").absolutePath)
            if (screenshots) {
                test.maxHeapSize = "2g"
            } else {
                // Even skipped, a Robolectric class makes the runner download its
                // Android jar (~100 MB); keep that off ordinary test runs and CI.
                test.exclude("**/ScreenshotTest*")
            }
        }
    }
    lint {
        // Lint is advisory in CI — unit tests and assembleDebug are the gates.
        abortOnError = false
        checkReleaseBuilds = false
    }
}

dependencies {
    // Core Android and Ktx
    implementation("androidx.core:core-ktx:1.20.0")
    implementation("androidx.lifecycle:lifecycle-runtime-ktx:2.7.0")
    implementation("androidx.appcompat:appcompat:1.8.0")

    // Activity and Jetpack Compose
    implementation("androidx.activity:activity-compose:1.8.2")
    implementation(platform("androidx.compose:compose-bom:2024.02.00"))
    implementation("androidx.compose.ui:ui")
    implementation("androidx.compose.ui:ui-graphics")
    implementation("androidx.compose.ui:ui-tooling-preview")
    implementation("androidx.compose.material3:material3")
    implementation("androidx.compose.material:material-icons-extended")
    implementation("androidx.navigation:navigation-compose:2.10.2")

    // CameraX for Local Camera support
    val cameraVersion = "1.4.2"
    implementation("androidx.camera:camera-core:$cameraVersion")
    implementation("androidx.camera:camera-camera2:$cameraVersion")
    implementation("androidx.camera:camera-lifecycle:$cameraVersion")
    implementation("androidx.camera:camera-view:$cameraVersion")

    // Jetpack Media3 ExoPlayer for robust RTSP decoding
    // Pinned to 1.3.1: RTSP H.265 streams never reach STATE_READY on 1.4.1
    // with these cameras (verified on-device 2026-07-17)
    val media3Version = "1.3.1"
    implementation("androidx.media3:media3-exoplayer:$media3Version")
    implementation("androidx.media3:media3-exoplayer-rtsp:$media3Version")
    // NalUnitUtil — parses the stream's real resolution out of the H.265/H.264 SPS
    // so DecoderPolicy can drop decoders that cannot handle it (see StreamProfileCache)
    implementation("androidx.media3:media3-container:$media3Version")

    // Room Database for local Events log & Settings
    val roomVersion = "2.8.5"
    implementation("androidx.room:room-runtime:$roomVersion")
    implementation("androidx.room:room-ktx:$roomVersion")
    ksp("androidx.room:room-compiler:$roomVersion")

    // Hilt for Dependency Injection
    implementation("com.google.dagger:hilt-android:2.50")
    ksp("com.google.dagger:hilt-compiler:2.50")
    implementation("androidx.hilt:hilt-navigation-compose:1.1.0")

    // Embedded Web Server - Ktor (Inside Foreground Service)
    val ktorVersion = "2.3.13"
    implementation("io.ktor:ktor-server-core:$ktorVersion")
    implementation("io.ktor:ktor-server-netty:$ktorVersion")
    implementation("io.ktor:ktor-server-content-negotiation:$ktorVersion")
    implementation("io.ktor:ktor-serialization-kotlinx-json:$ktorVersion")

    // YAML parsing
    implementation("org.yaml:snakeyaml:2.7")

    // DataStore for app preferences (notifications, etc.)
    implementation("androidx.datastore:datastore-preferences:1.1.7")

    // Testing
    testImplementation("junit:junit:4.13.2")
    testImplementation("org.mockito:mockito-core:5.25.0")
    testImplementation("org.mockito.kotlin:mockito-kotlin:5.4.0")
    testImplementation("org.jetbrains.kotlinx:kotlinx-coroutines-test:1.11.0")
    // Renders Compose screens to PNG on the JVM (see ScreenshotTest)
    // Kept at 1.11.0 / 4.11.1 until Kotlin is upgraded from 1.9.25 (Roborazzi 1.81+ uses Kotlin 2.3 metadata)
    testImplementation("org.robolectric:robolectric:4.18.1")
    testImplementation("io.github.takahirom.roborazzi:roborazzi:1.84.0")
    testImplementation("io.github.takahirom.roborazzi:roborazzi-compose:1.84.0")
    testImplementation("androidx.compose.ui:ui-test-junit4")
    debugImplementation("androidx.compose.ui:ui-test-manifest")
    androidTestImplementation("androidx.test.ext:junit:1.1.5")
    androidTestImplementation("androidx.test.espresso:espresso-core:3.5.1")
}
