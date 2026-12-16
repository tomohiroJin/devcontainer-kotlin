# CLAUDE.md

Claude Code がこのリポジトリで作業するときの前提と手順。

## このリポジトリは何か

VSCode + Dev Container で Kotlin (JVM) を書くための環境そのものが主題のリポジトリ。
`src/` の中身は環境が正しく動いているかを確かめるための題材であって、
アプリケーションとしての完成が目的ではない。

つまり **変更の多くは `.devcontainer/` `.vscode/` `build.gradle.kts` `README.md` に入る**。
環境まわりを変えたら、README の該当箇所も併せて直すこと。

## 技術スタック

| 要素 | バージョン | 決まっている場所 |
| --- | --- | --- |
| Kotlin | 2.5.0 | `gradle/libs.versions.toml` |
| JDK | 21 (`jvmToolchain(21)`) | `build.gradle.kts` |
| Gradle | 9.9.4 (wrapper) | `gradle/wrapper/gradle-wrapper.properties` |
| ktlint | 1.8.0 | `gradle/libs.versions.toml` / ルールは `.editorconfig` |
| detekt | 1.23.8 | `gradle/libs.versions.toml` / ルールは `config/detekt/detekt.yml` |
| テスト | `kotlin("test")` + JUnit Platform | `build.gradle.kts` |

バージョンは必ず `gradle/libs.versions.toml` (version catalog) 経由で参照する。
`build.gradle.kts` に直接バージョン文字列を書かないこと。

依存の解決結果は `gradle.lockfile` / `buildscript-gradle.lockfile` に固定してある (dependency locking)。
バージョンや依存を変えたら `./gradlew build dependencies buildEnvironment --write-locks` で
ロックファイルを書き直し、一緒にコミットする。CI の Trivy はこのロックファイルを監査する。

JDK 25 へは上げていない (detekt 1.23.8 が JDK 25 上で動かない)。理由は `docs/toolchain.md`。

## ビルドとテストの実行方法（重要）

**ホストの macOS には JDK が入っていない。** ホストで直接 `./gradlew` を叩くと
`Unable to locate a Java Runtime` で落ちる。JDK と Gradle はコンテナの中にしか無い。

Claude Code がホスト側で動いている場合は、必ずラッパ経由で実行する:

```bash
./scripts/gradlew-in-container.sh build                          # 全部 (ktlint + detekt + test)
./scripts/gradlew-in-container.sh test                           # テストだけ
./scripts/gradlew-in-container.sh test --tests "MainTest"         # 絞り込み
./scripts/gradlew-in-container.sh ktlintFormat                   # 整形
./scripts/gradlew-in-container.sh ktlintCheck                    # 書式検査
./scripts/gradlew-in-container.sh detekt                         # 静的解析
```

引数と終了コードはそのまま `./gradlew` に渡る/返る。
コンテナが起動していない場合はその旨のエラーを出して止まるので、
その時は VSCode でフォルダを開いて "Reopen in Container" するようユーザーに促す。

コンテナ内 (VSCode 統合ターミナル) から動かしている場合は、素の `./gradlew` でよい。

### 変更後は必ず検証する

Kotlin は静的型付けなので、コンパイラとテストの出力が最も確度の高いフィードバックになる。
**コードを変更したら推測で終わらせず、必ず上のコマンドを走らせて結果を確認すること。**
最低限:

- ロジックを変えた → `test`
- コミット前 → `build` (CI と同じ内容が走る)

## コーディング規約

### 書式は ktlint に一本化されている

- 整形は `ktlintFormat`。手で空白を合わせにいかない。
- ルールの実体は `.editorconfig`。`ktlint_official` スタイル、`max_line_length = 140`。
- **保存時の自動整形は意図的に無効**にしてある (`editor.formatOnSave: false` for `[kotlin]`)。
  LSP は IntelliJ のコードスタイルで整形するので、有効にすると ktlintCheck と衝突する。
  詳細は README の「保存時の自動整形について」。

### テストの命名

`ktlint_standard_function-naming` と detekt の `FunctionNaming` をテストで無効化してあるので、
バッククォート付きの日本語のテスト名を使ってよい。既存のテストがその書き方をしている:

```kotlin
@Test
fun `引数にKotlinを渡すとHello, Kotlin!が返ることを確認する`() { ... }
```

### パッケージ構成

```
src/main/kotlin/com/example/app/        エントリポイント (Main.kt)
src/main/kotlin/com/example/app/<題材>/  題材ごとに 1 パッケージ
src/test/kotlin/...                     main と同じ構成で対応させる
```

新しい題材を足すときは `com.example.app.<題材名>` を切り、対応するテストを同じ階層に置く。

### import

`.editorconfig` で `ij_kotlin_packages_to_use_import_on_demand = unset` にしてあるので、
ワイルドカード import (`import foo.*`) は使わない。

## Git 規約

- コミットメッセージは Conventional Commits の prefix + 日本語の本文。
  実例: `fix: 言語サーバがクラスパスを解決できず全ファイルが赤くなる問題を修正`
- 主に使う prefix: `feat:` `fix:` `docs:` `ci:` `chore:` `refactor:` `test:`
- `main` に直接コミットしない。ブランチを切ってから作業する。
- コミット・push はユーザーに頼まれたときだけ行う。

## 触らないもの

- `build/` `.gradle/` `.kotlin/` — 生成物。gitignore 済み。
- `.vscode/settings.json` — gitignore 済み。個人設定なのでリポジトリに入れない。
  共有したい設定は `.devcontainer/devcontainer.json` の `customizations.vscode.settings` に書く。
- `gradle/wrapper/` — wrapper の更新は `./gradlew wrapper --gradle-version=X` で行う。

## 環境まわりで踏みやすい落とし穴

- **設定キャッシュが有効** (`org.gradle.configuration-cache=true`)。
  ビルドスクリプトを変えると entry が作り直されるので初回だけ遅い。
  挙動を切り分けたいときは `--no-configuration-cache` を付ける。
- **拡張は名前付きボリュームに残る**。`devcontainer.json` から拡張を消しても
  コンテナからは消えない。掃除は `./scripts/prune-container-extensions.sh`。
- **Kotlin LSP は Alpha**。エディタに出ている診断が実際のビルド結果と食い違うことがある。
  食い違いを疑ったら `build` を走らせて、Gradle 側の出力を正とする。
