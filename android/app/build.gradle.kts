// SPDX-License-Identifier: MPL-2.0

import groovy.json.JsonOutput
import groovy.json.JsonSlurper
import org.jetbrains.kotlin.gradle.dsl.JvmTarget

plugins {
    alias(libs.plugins.android.application)
    alias(libs.plugins.kotlin.compose)
}

// One version for both apps, by the same rule as tools/version.py.
val appVersion = providers
    .fileContents(rootProject.layout.projectDirectory.file("../VERSION"))
    .asText.get().trim()
require(Regex("""(0|[1-9][0-9]*)(\.(0|[1-9][0-9]*)){2}""").matches(appVersion)) {
    "VERSION must be MAJOR.MINOR.PATCH, not '$appVersion'"
}
val appCode = appVersion.replace(".", "").toBigInteger().also {
    require(it >= 1.toBigInteger() && it <= 2_100_000_000.toBigInteger()) {
        "Build number $it is out of range"
    }
}.toInt()

android {
    namespace = "dev.veeso.meirihanzi"
    compileSdk {
        version = release(37)
    }

    defaultConfig {
        applicationId = "dev.veeso.meirihanzi"
        minSdk = 29
        targetSdk = 37
        versionCode = appCode
        versionName = appVersion
        testInstrumentationRunner = "androidx.test.runner.AndroidJUnitRunner"
        // Every test starts from a first launch.
        testInstrumentationRunnerArguments["clearPackageData"] = "true"
    }
    buildTypes {
        release {
            isMinifyEnabled = true
            isShrinkResources = true
            proguardFiles(getDefaultProguardFile("proguard-android-optimize.txt"), "proguard-rules.pro")
        }
    }
    testOptions {
        execution = "ANDROIDX_TEST_ORCHESTRATOR"
        animationsDisabled = true
    }

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_11
        targetCompatibility = JavaVersion.VERSION_11
    }
    buildFeatures {
        compose = true
    }
}

kotlin {
    compilerOptions { jvmTarget = JvmTarget.JVM_11 }
}

// data/runtime goes in whole. These files sit beside curation data, so they are copied by name.
abstract class SyncAssets : DefaultTask() {
    @get:InputFiles
    abstract val sources: ConfigurableFileCollection

    @get:OutputDirectory
    abstract val output: DirectoryProperty

    @get:Inject
    abstract val files: FileSystemOperations

    @TaskAction
    fun sync() {
        files.sync {
            from(sources)
            into(output)
        }
    }
}

val repository = rootProject.layout.projectDirectory.dir("..")
val syncAssets = tasks.register<SyncAssets>("syncAssets") {
    sources.from(
        listOf(
            "data/words/catalog.json",
            "data/licenses/ARPHICPL.TXT",
            "data/licenses/CC-BY-SA-4.0.txt",
            "data/everyday/LICENSE-Unicode.txt",
            "data/hsk/LICENSE-ofou-hsk.txt",
        ).map(repository::file),
    )
    output = layout.buildDirectory.dir("generated/shared-assets")
}

// Cuts strokes.json into small files of the same format, one per 64 code points, for StrokeData to look up.
// Each keeps the notice. The whole file still ships for the export in Settings.
abstract class SplitStrokes : DefaultTask() {
    @get:InputFile
    abstract val source: RegularFileProperty

    @get:OutputDirectory
    abstract val output: DirectoryProperty

    @TaskAction
    fun split() {
        val all = JsonSlurper().parse(source.get().asFile, "UTF-8") as Map<*, *>
        val sections = listOf("strokes", "medians")
        val folder = output.get().dir("strokes").asFile
        folder.deleteRecursively()
        folder.mkdirs()
        val blocks = sections.map { section ->
            (all[section] as Map<*, *>).entries.groupBy { (it.key as String).codePointAt(0) shr 6 }
        }
        blocks.flatMap { it.keys }.toSet().forEach { block ->
            val content = mapOf("notice" to all["notice"], "source" to all["source"]) +
                sections.zip(blocks) { section, entries ->
                    section to entries[block].orEmpty().associate { it.key to it.value }
                }
            folder.resolve("${block.toString(16)}.json").writeText(JsonOutput.toJson(content))
        }
    }
}

val splitStrokes = tasks.register<SplitStrokes>("splitStrokes") {
    source = repository.file("data/runtime/strokes.json")
    output = layout.buildDirectory.dir("generated/stroke-assets")
}

// Compares what each variant ships with what `just version_check` read from VERSION.
val checkVersion = tasks.register("checkVersion")

androidComponents {
    onVariants { variant ->
        variant.sources.assets?.run {
            addStaticSourceDirectory(repository.dir("data/runtime").asFile.path)
            addGeneratedSourceDirectory(syncAssets, SyncAssets::output)
            addGeneratedSourceDirectory(splitStrokes, SplitStrokes::output)
        }
        val names = variant.outputs.map { it.versionName }
        val codes = variant.outputs.map { it.versionCode }
        val expectedName = providers.gradleProperty("expectedVersionName")
        val expectedCode = providers.gradleProperty("expectedVersionCode")
        val variantName = variant.name
        checkVersion.configure {
            doLast {
                val actual = names.map { it.get() } to codes.map { it.get().toString() }
                val expected = names.map { expectedName.get() } to codes.map { expectedCode.get() }
                check(actual == expected) { "$variantName ships $actual, expected $expected" }
            }
        }
    }
}

dependencies {
    implementation(project(":core"))
    implementation(platform(libs.androidx.compose.bom))
    implementation(libs.androidx.activity.compose)
    implementation(libs.androidx.compose.material3)
    implementation(libs.androidx.compose.ui)
    implementation(libs.androidx.compose.icons)
    implementation(libs.androidx.datastore.preferences)
    implementation(libs.androidx.glance.appwidget)
    implementation(libs.androidx.work.runtime)
    implementation(libs.androidx.lifecycle.runtime.compose)
    implementation(libs.androidx.lifecycle.viewmodel.compose)
    implementation(libs.play.review)
    debugImplementation(libs.androidx.compose.ui.test.manifest)

    testImplementation(libs.junit)
    androidTestImplementation(libs.androidx.junit)
    androidTestImplementation(libs.androidx.test.runner)
    androidTestImplementation(libs.androidx.test.rules)
    androidTestImplementation(libs.junit)
    androidTestImplementation(platform(libs.androidx.compose.bom))
    androidTestImplementation(libs.androidx.compose.ui.test.junit4)
    androidTestImplementation(libs.androidx.espresso.core)
    androidTestImplementation(libs.androidx.work.testing)
    androidTestUtil(libs.androidx.test.orchestrator)
}
