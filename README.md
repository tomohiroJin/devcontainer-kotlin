# devcontainer-kotlin

VSCode の Dev Container で Kotlin (JVM) を開発するための環境一式。
ホストに JDK や Gradle を入れる必要はなく、Docker と VSCode だけで開発できる。

## 前提

- Docker Desktop（起動しておくこと）
- VSCode
- リモート開発用の拡張（ローカル側）→ 後述のとおり自動で案内が出る

## 起動手順

1. このリポジトリを VSCode で開く
2. 「このリポジトリには推奨拡張機能があります」という通知が出るので **インストール** を押す
   （リモート開発用の拡張がローカル側に入る。通知を閉じてしまった場合は
   `./scripts/install-host-extensions.sh` で一括インストールできる）
3. コマンドパレット（`Cmd+Shift+P`）→ **Dev Containers: Reopen in Container**
4. 初回はイメージの取得とビルドで数分かかる。完了すると `postCreateCommand` が
   `./gradlew --version` を実行するので、その出力が出れば準備完了
   （Kotlin / Gradle 系の拡張はこの時点でコンテナ側に自動インストールされる）

## よく使うコマンド

コンテナ内のターミナルで実行する。

| コマンド | 内容 |
| --- | --- |
| `./gradlew build` | コンパイル + ktlint + detekt + テスト（CI と同じ内容） |
| `./gradlew test` | テストのみ実行 |
| `./gradlew run` | アプリを実行 |
| `./gradlew run --args="Alice"` | 引数付きで実行 |
| `./gradlew ktlintFormat` | 書式を自動整形 |
| `./gradlew ktlintCheck` | 書式チェックのみ |
| `./gradlew detekt` | 静的解析（レポート: `build/reports/detekt/detekt.html`） |
| `./gradlew clean` | ビルド成果物の削除 |

VSCode 側からは `Cmd+Shift+B` で build タスク、`F5` で `main` のデバッグ実行ができる。
`Cmd+Shift+P` → **Tasks: Run Task** から `ktlint: format` / `detekt` も呼べる
(`.vscode/tasks.json` / `.vscode/launch.json`)。

## 構成

```
.devcontainer/devcontainer.json       Dev Container 定義（JDK 21 / Gradle / 拡張機能）
.devcontainer/devcontainer-lock.json  Feature のバージョン固定（再現性のためコミットする）
.vscode/extensions.json               ローカル側に入れる拡張の推奨リスト
.vscode/tasks.json, launch.json       ビルドタスクとデバッグ構成
.github/workflows/ci.yml              CI（ビルド＋Dev Container の疎通確認）
scripts/install-host-extensions.sh    ローカル側拡張の一括インストール
build.gradle.kts                      ビルド定義（Kotlin DSL）
settings.gradle.kts                   プロジェクト名
gradle.properties                     Gradle の実行オプション
gradle/libs.versions.toml             バージョンカタログ（各ツールのバージョンはここ）
gradlew / gradle/wrapper/             Gradle Wrapper（ビルドは常にこれ経由）
.editorconfig                         書式ルールの実体（ktlint がここを読む）
config/detekt/detekt.yml              detekt の追加ルール設定
src/main/kotlin/                      プロダクションコード
src/test/kotlin/                      テストコード（kotlin-test + JUnit Platform）
```

### コンテナの中身

- ベースイメージ: `mcr.microsoft.com/devcontainers/java:1-21-bookworm`（JDK 21）
- Dev Container Feature `ghcr.io/devcontainers/features/java` で `gradle` コマンドも追加
  （通常のビルドは Wrapper を使うので、`gradle init` などの補助用途）
- `~/.gradle` を名前付きボリューム `devcontainer-kotlin-gradle` にマウント。
  コンテナを作り直しても依存ライブラリを再ダウンロードしない

## VSCode 拡張の自動インストール

拡張は「コンテナ側」と「ローカル側」の 2 つに分かれる。定義場所と入り方が違うので注意。

### コンテナ側（`.devcontainer/devcontainer.json`）— 完全自動

コンテナに接続した時点で VSCode が自動インストールする。確認ダイアログは出ない。
リモートの VSCode Server 側に入るので、ローカルの拡張一覧は汚さない。

| 拡張 | 用途 |
| --- | --- |
| `fwcd.kotlin` | Kotlin の言語サーバとデバッガ |
| `vscjava.vscode-gradle` | Gradle タスクの GUI 実行 |
| `redhat.java` | Java 言語サーバ（Gradle プロジェクトの読み込みに必要） |
| `vscjava.vscode-java-debug` | JVM デバッガ |
| `vscjava.vscode-java-test` | テストエクスプローラ |
| `vscjava.vscode-java-dependency` | 依存関係ツリー |
| `editorconfig.editorconfig` | `.editorconfig` の適用 |

追加したい場合は `devcontainer.json` の `customizations.vscode.extensions` に
拡張 ID を足して **Dev Containers: Rebuild Container**。

### ローカル側（`.vscode/extensions.json`）— 推奨として案内

リモート接続そのものに必要な拡張は、コンテナに入る *前* にローカルへ入っている必要がある。
そのためコンテナ側では入れられず、VSCode の「推奨拡張機能」として案内する。

| 拡張 | 用途 |
| --- | --- |
| `ms-vscode-remote.vscode-remote-extensionpack` | リモート開発一式（Dev Containers / Remote-SSH / WSL / Tunnels） |
| `ms-vscode.remote-explorer` | リモート接続先の一覧・切り替え UI |
| `ms-azuretools.vscode-docker` | コンテナ / イメージ / ボリュームの管理 |

フォルダを開くと通知が出るので **インストール** を押せばよい。通知を逃した場合は:

```sh
./scripts/install-host-extensions.sh          # ローカルのターミナルで実行
```

あるいは `Cmd+Shift+P` → **Extensions: Show Recommended Extensions** から一括インストール。

### リモートホスト上で動かす場合

Remote-SSH で別マシンに繋いでから Dev Container を開く構成でも、上の仕組みはそのまま動く。
ローカルに Remote Development 一式（＝ `vscode-remote-extensionpack`）さえ入っていれば、
接続先での Kotlin / Gradle 拡張は `devcontainer.json` によって自動で入る。
Docker が動くのはリモートホスト側なので、ローカルの Docker Desktop は不要。

## 書式と静的解析

| ツール | 役割 | 設定ファイル |
| --- | --- | --- |
| [ktlint](https://pinterest.github.io/ktlint/) 1.8.0 | 書式（インデント・空白・import 順など） | `.editorconfig` |
| [detekt](https://detekt.dev/) 1.23.8 | 静的解析（複雑度・命名・潜在バグ） | `config/detekt/detekt.yml` |

どちらも `check` に紐づいているので、`./gradlew build` を通せば両方走る。

### 保存時の自動整形について（重要）

**Kotlin の保存時整形は意図的に無効にしてある。**

`fwcd.kotlin` の言語サーバは内蔵の **ktfmt** で整形する仕様で、フォーマッタを差し替える設定がない。
一方このリポジトリは書式を **ktlint** で統一しているため、両方を有効にすると
「保存時に ktfmt が整形 → `ktlintCheck` が別ルールで落ちる」という衝突が起きる。

そのため `devcontainer.json` で以下を設定している。

- `kotlin.formatting.formatter: "none"` — 言語サーバ側の整形を止める
- `"[kotlin]": { "editor.formatOnSave": false }`

整形したいときは `./gradlew ktlintFormat`、または `Tasks: Run Task` → **ktlint: format** を使う。

> 保存時整形をどうしても使いたい場合は、ktlint をやめて ktfmt に寄せる
> （`com.ncorti.ktfmt.gradle` プラグイン）ほうが一貫する。

## CI

`.github/workflows/ci.yml` で push / PR 時に 2 ジョブ走る。

| ジョブ | 内容 |
| --- | --- |
| `build` | `actions/setup-java` + Gradle キャッシュで `./gradlew build`。速い。日常の検証はこちら |
| `devcontainer` | `devcontainers/ci` で **Dev Container と同一の環境**でビルド。環境定義自体の壊れを検知する |

`build` ジョブはテスト・detekt・ktlint のレポートを artifact として残す（保持 7 日）。

## バージョンを変えたいとき

| 対象 | 変更箇所 |
| --- | --- |
| Kotlin / ktlint / detekt | `gradle/libs.versions.toml`（**Kotlin は 2.2.x が上限**。理由は下記） |
| JDK | `.devcontainer/devcontainer.json` の `image` タグと `build.gradle.kts` の `jvmToolchain(21)` の両方 |
| Gradle | `./gradlew wrapper --gradle-version <version>` を実行 |

変更後は **Dev Containers: Rebuild Container** でコンテナを作り直す。

## トラブルシューティング

### エディタ上でコードが真っ赤になる

`Cannot access built-in declaration 'kotlin.String'.` (`MISSING_BUILT_IN_DECLARATION`) が
全ファイルに出る場合、原因は次の 2 つのどちらか。**どちらもビルド自体は成功する**ので、
「`./gradlew build` は通るのにエディタだけ赤い」という形で現れる。

#### 原因 1: Gradle の設定キャッシュ（`org.gradle.configuration-cache=true`）

Kotlin 言語サーバは、依存解決のために init スクリプトで `kotlinLSPProjectDeps` という
タスクを注入し、その `doLast` の中で `Task.project` を参照する。これは設定キャッシュが
禁止している操作なので `./gradlew` が失敗し、言語サーバはクラスパスを一切取得できない。

```
> Execution of task ':kotlinLSPProjectDeps' caused invocation of 'Task.project'
  by task ':compileJava' at execution time which is unsupported with the configuration cache.
```

そのため `gradle.properties` で設定キャッシュを**有効にしていない**。速度改善のつもりで
有効化するとエディタが壊れるので注意。

#### 原因 2: Kotlin のバージョンが新しすぎる

`fwcd.kotlin` が使う [kotlin-language-server](https://github.com/fwcd/kotlin-language-server)
は **Kotlin コンパイラ 2.1.0 を同梱**しており（最新リリース 1.3.13 / 2025-01、拡張自体も 2024-12 で更新停止）、
それより新しい stdlib のメタデータを読めない。

実測した結果は次のとおり。`String` などの組み込み型はコンパイラ内蔵の定義で解決されるため、
バージョンが高すぎる場合は `println` や `firstOrNull` といった **stdlib のトップレベル関数だけが
未解決になる**という中途半端な壊れ方をする。

| Kotlin | 言語サーバの診断結果 |
| --- | --- |
| 2.2.21 | エラー 0 件 ✅ |
| 2.2.0 | エラー 0 件 ✅ |
| 2.3.10 / 2.3.21 | `Unresolved reference: println` / `firstOrNull` ❌ |
| 2.4.10 | 同上 ❌ |

このため **Kotlin は 2.2.x に固定している**。ビルド自体は 2.4.x でも通るので、
エディタ支援より新しい言語機能を優先するなら `gradle/libs.versions.toml` を上げてよい。
その場合はエディタの赤線を諦めるか、`devcontainer.json` に
`"kotlin.diagnostics.enabled": false` を足して診断表示自体を切ることになる。

### 拡張のインストール後も補完が効かない

言語サーバがクラスパスを解決し終えるまで初回は 1 分ほどかかる。
`Output` パネルの **Kotlin** チャンネルに `Successfully resolved dependencies ... using Gradle`
が出れば成功している。出ていない場合は上記 2 つを疑う。

## メモ

- `.gradle/` `build/` `.kotlin/` は Git 管理外。Wrapper の JAR (`gradle/wrapper/gradle-wrapper.jar`)
  は意図的にコミットしている（これが無いと Wrapper が動かない）
- 依存キャッシュを完全に捨てたい場合は `docker volume rm devcontainer-kotlin-gradle`
- ビルド時に `Deprecated Gradle features were used ... incompatible with Gradle 10` が出るが、
  これは detekt 1.23.8 のプラグインが `ReportingExtension.file(String)` を使っているため。
  Gradle 9 では問題なく動く。detekt 2.x か Gradle 10 対応版で解消される見込み
- detekt の既存指摘をまとめて棚上げしたい場合は `./gradlew detektBaseline`。
  `config/detekt/baseline.xml` が生成され、以降は自動で読み込まれる
