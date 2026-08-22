import io.gitlab.arturbosch.detekt.Detekt
import io.gitlab.arturbosch.detekt.DetektCreateBaselineTask
import org.jlleitschuh.gradle.ktlint.reporter.ReporterType

plugins {
    alias(libs.plugins.kotlin.jvm)
    alias(libs.plugins.ktlint)
    alias(libs.plugins.detekt)
    application
}

repositories {
    mavenCentral()
}

dependencies {
    testImplementation(kotlin("test"))
}

kotlin {
    // ローカルの JDK に依存せず、常に JDK 21 でコンパイル・実行する
    jvmToolchain(21)
}

application {
    mainClass = "com.example.app.MainKt"
}

tasks.test {
    useJUnitPlatform()
    testLogging {
        events("passed", "skipped", "failed")
    }
}

// --- 書式: ktlint ---------------------------------------------------------
// 整形ルールの実体は .editorconfig にある。
// 整形は `./gradlew ktlintFormat`、検査は `./gradlew ktlintCheck`（check に自動で紐づく）。
ktlint {
    version = libs.versions.ktlint
    android = false
    ignoreFailures = false
    reporters {
        reporter(ReporterType.PLAIN)
    }
}

// --- 静的解析: detekt -----------------------------------------------------
detekt {
    buildUponDefaultConfig = true
    config.setFrom(files("$rootDir/config/detekt/detekt.yml"))
}

// 既存の指摘を一括で棚上げしたくなったら `./gradlew detektBaseline` で生成する。
// 生成された時点で自動的に読み込まれる。
val detektBaselineFile = file("config/detekt/baseline.xml")
if (detektBaselineFile.exists()) {
    detekt {
        baseline = detektBaselineFile
    }
}

tasks.withType<Detekt>().configureEach {
    jvmTarget = "21"
    reports {
        html.required = true
        xml.required = false
        sarif.required = false
        md.required = false
    }
}

tasks.withType<DetektCreateBaselineTask>().configureEach {
    jvmTarget = "21"
}
