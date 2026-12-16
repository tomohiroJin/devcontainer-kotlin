import io.gitlab.arturbosch.detekt.Detekt
import io.gitlab.arturbosch.detekt.DetektCreateBaselineTask
import org.jlleitschuh.gradle.ktlint.reporter.ReporterType

// プラグイン (Kotlin Gradle Plugin / ktlint-gradle / detekt) 自身の依存も
// buildscript-gradle.lockfile に固定し、CI の Trivy の検査対象にする。
buildscript {
    configurations.classpath {
        resolutionStrategy.activateDependencyLocking()
    }
}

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

    // ktlint 1.8.0 は logback 1.3.16 に依存しており、Trivy が修正済みの脆弱性 (LOW 3 件:
    // CVE-2026-1225 / CVE-2026-9828 / CVE-2026-10532) を報告する。ktlint の実行時だけに
    // 使われる依存なので、ktlint の configuration に限って修正版へ引き上げる。
    // ktlint が修正版に追従したら、この constraints と libs.versions.toml の logback を消す。
    constraints {
        val logback = listOf(libs.logback.classic, libs.logback.core).map { it.get().toString() }
        for (configuration in listOf("ktlint", "ktlintRuleset")) {
            for (module in logback) {
                add(configuration, module) {
                    because("logback 1.3.16 の既知の脆弱性を避けるため")
                }
            }
        }
    }
}

// --- 依存の固定: gradle.lockfile ------------------------------------------
// 推移的な依存を含め、解決結果をすべて gradle.lockfile に固定する。
// コンパイル・テストの依存だけでなく、ktlint / detekt / Kotlin コンパイラが
// 使う configuration も対象になるので、CI の Trivy がツール側の依存まで検査できる。
// 依存を更新したら `./gradlew build dependencies --write-locks` で書き直してコミットする。
dependencyLocking {
    lockAllConfigurations()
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
