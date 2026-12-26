// SPDX-License-Identifier: MPL-2.0

import org.jetbrains.kotlin.gradle.dsl.JvmTarget

plugins {
    alias(libs.plugins.kotlin.jvm)
    alias(libs.plugins.kotlin.serialization)
}

java {
    sourceCompatibility = JavaVersion.VERSION_11
    targetCompatibility = JavaVersion.VERSION_11
}

kotlin {
    compilerOptions { jvmTarget = JvmTarget.JVM_11 }
}

dependencies {
    implementation(libs.kotlinx.serialization.json)
    testImplementation(libs.junit)
}

// The parity tests read the shared resources where the repository keeps them.
tasks.test {
    workingDir = rootProject.projectDir.parentFile
    inputs.dir(workingDir.resolve("data/runtime"))
    inputs.file(workingDir.resolve("data/words/catalog.json"))
}
