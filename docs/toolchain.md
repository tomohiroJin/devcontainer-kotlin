# 開発環境の選定と検証

Issue [#2](https://github.com/tomohiroJin/devcontainer-kotlin/issues/2) の対応。調査日: 2026-12-16。
[devcontainer-typescript](https://github.com/tomohiroJin/devcontainer-typescript) と
[devcontainer-python](https://github.com/tomohiroJin/devcontainer-python) で行った対応（Codespaces / Live Share のホスト構成、
GitHub CLI、Git の既定設定、macOS / Windows 対応）を当てはめ、あわせて未実施だった最新化
（バージョンとイメージの固定、Actions の SHA 固定と最小権限、Dependabot、依存の監査）を行った。
PR #1（JetBrains の Kotlin LSP への移行など）の上に積んでいる。

## 採用判断

| 対象 | 判断と理由 |
| --- | --- |
| Kotlin | 2.2.21 → **2.5.0**（2026-12-02 公開の最新の安定版）。ktlint / detekt はそれぞれ自前の Kotlin コンパイラでソースを解析するので、プロジェクトの Kotlin のバージョンとは独立に動く。`./gradlew build` で互換を確認 |
| Gradle | 9.7.1 → **9.9.4**（2026-12-16 時点の current）。`distributionSha256Sum` を設定し、配布 ZIP の SHA-256 を Wrapper が検証する。Wrapper の JAR は公式の SHA-256（`621008af…`）と一致することを確認し、CI でも照合する |
| ktlint | 1.8.0 のまま（最新）。ktlint-gradle は 14.2.0 → **15.0.1**（最新） |
| detekt | **1.23.8** のまま。1.x の最新で、後継の 2.0 は 2026-12 時点で `2.0.0-alpha.8` までしか出ていない。alpha は採らない |
| logback（ktlint の依存） | ktlint 1.8.0 が依存する logback 1.3.16 に修正済みの脆弱性（LOW 3 件: CVE-2026-1225 / CVE-2026-9828 / CVE-2026-10532）があり、ktlint の configuration に限って **1.5.38** へ引き上げ（`build.gradle.kts` の `constraints`）。logback 1.5 は slf4j 2.0 系と JDK 11 以上が前提で、ktlint 1.8.0 の slf4j 2.0 と合う。引き上げ後も ktlint が違反を検出・出力することを確認 |
| テスト | `kotlin("test")` + JUnit Platform のまま。バージョンは Kotlin に連動する |
| JDK | **21 のまま**。次節を参照 |
| コンテナ | `mcr.microsoft.com/devcontainers/java:1-21-bookworm` → **`3.1.10-21-trixie`**（Debian 13）をタグとダイジェストで固定。amd64 / arm64 の両方のイメージがあることを確認。JDK は同梱の Microsoft Build of OpenJDK 21（`/usr/lib/jvm/msopenjdk-current`、Kotlin LSP の `intellij.jdkForSymbolResolution` と同じパス） |
| Dev Container Features | **廃止**。java feature で `gradle` コマンドを `gradleVersion: latest` で入れていたが、ビルドは常に Wrapper を使うので不要で、`latest` はビルドのたびに中身が変わる。`devcontainer-lock.json` も削除 |
| CI | Actions をすべてコミット SHA で固定（バージョンはコメント）、権限は `contents: read`。`actions/checkout` v7.0.1、`actions/setup-java` v6.3.0、`gradle/actions/setup-gradle` v6.5.0、`actions/upload-artifact` v7.0.2、`devcontainers/ci` v0.3、`aquasecurity/setup-trivy` v0.3.1（Trivy v0.77.0） |
| 更新 | Dependabot で Gradle（バージョンカタログと Wrapper）/ GitHub Actions / Dockerfile を毎週確認 |
| 依存の監査 | Gradle の dependency locking でロックファイルを作り、CI で Trivy が検査する（下記） |

### JDK

現行の LTS は Java 25 だが、21 のままにした。

| ツール | JDK 25 への対応（2026-12-16 時点） |
| --- | --- |
| Kotlin 2.5.0 | 対応。`jvmToolchain(25)` でのコンパイル・テストが通り、クラスファイルのメジャーバージョンが 69 になることを確認 |
| Gradle 9.9.4 | 対応。JDK 25 上でデーモンが動作 |
| detekt 1.23.8 | **非対応**。`jvmTarget = "25"` は `Invalid value (25) passed to --jvm-target, must be one of [1.6, 1.8, 9, …, 22]` で失敗する。`jvmTarget` を 22 にしても、Gradle を JDK 25 で動かすと `detekt` タスクが `25.0.5`（JDK のバージョン文字列を解釈できない）で失敗する |
| ktlint 1.8.0 | detekt の失敗で到達しなかったため未確認 |
| Kotlin LSP | JBR を同梱しており、解析対象の JDK は `intellij.jdkForSymbolResolution` で指定する。JDK 25 での動作は未確認 |

detekt を外す（検査の削除）か、alpha の detekt 2.0 に移るか、コンテナに JDK を 2 つ入れて Gradle は 21・
ツールチェインは 25 で動かす、のいずれかが必要になる。どれも今回の範囲では見合わないため見送った。
detekt 2.0 の安定版が出た時点で、detekt の移行と JDK 25 化をあわせて検討する。
detekt 1.23.8 は Gradle 10 で削除される API（`ReportingExtension.file(String)` /
`Configuration.setVisible(boolean)`）も使っているので、Gradle 10 へ上げる前にも detekt 2.x への移行が必要になる。

### 依存の監査

[devcontainer-java](https://github.com/tomohiroJin/devcontainer-java) と同じく、Gradle の
[dependency locking](https://docs.gradle.org/current/userguide/dependency_locking.html) でロックファイルを作り、
[Trivy](https://trivy.dev/) の `trivy fs` で検査する。

- `gradle.lockfile`: `lockAllConfigurations()` で、コンパイル・テストの依存に加えて ktlint・detekt・
  Kotlin コンパイラの configuration も固定する。ツールの依存も監査の対象になる
- `buildscript-gradle.lockfile`: Gradle プラグイン（Kotlin Gradle Plugin / ktlint-gradle / detekt）の依存
- `settings-gradle.lockfile`: Gradle が生成する空のファイル（バージョンカタログ用）

CI はすべての深刻度を表示し、HIGH / CRITICAL があれば失敗する（devcontainer-java と同じ基準）。
週 1 回の定期実行で、依存を変えていなくても新しく公開された脆弱性を拾う。
Gradle 依存のチェックサム検証（`verification-metadata.xml`）と、コンテナイメージ（Debian のパッケージ）の
脆弱性スキャンは、運用の手間に見合わないため取り込んでいない。
Dependabot が Gradle の PR でロックファイルを更新するかは未確認。更新されていなければ
`./gradlew build dependencies buildEnvironment --write-locks` を実行してコミットする
（ロックファイルと食い違うと、ビルドが失敗して検出される）。

## Codespaces と Live Share のホスト構成

| 設定 | 場所 | 内容と理由 |
| --- | --- | --- |
| `ms-vsliveshare.vsliveshare` | `devcontainer.json` の extensions | ホストのコンテナに Live Share を自動導入。ゲストはホスト側の言語サービスを使うため、Kotlin LSP などの言語拡張はホストのコンテナに入っていることが前提（入っている） |
| `liveshare.guestApprovalRequired` | `devcontainer.json` の settings | true。リンクを知っているだけでは参加できず、ホストが参加を承認する |
| `hostRequirements` | `devcontainer.json` | 2 コア / 8GB / 32GB。Kotlin LSP（IntelliJ ベース）・Gradle デーモン・Kotlin デーモンがそれぞれ JVM を立てるため、メモリは devcontainer-typescript（4GB）より多くしている |
| `customizations.codespaces.openFiles` | `devcontainer.json` | Codespace 作成時に README を開く |
| `.vsls.json` | リポジトリ直下 | `.gitignore` の対象はツリーから隠す。`.env` / `.env.*` は完全に除外（`.env.example` を除く） |

Live Share のエージェントが必要とするネイティブライブラリ（libssl3t64 / libkrb5-3 / libgssapi-krb5-2 / zlib1g /
libicu76 / libstdc++6）は採用イメージに含まれていることを確認した（Dockerfile への追加なし）。CI でも
`dpkg -s` で確認しているので、ベースイメージの更新で外れた場合は検出できる。
ゲストによるデバッグ・タスク・コマンド実行の許可は、ホストのコンテナで任意の処理を実行できる権限になるため
既定（無効）のまま。

## GitHub CLI・基本ツールとローカルホスト（macOS / Windows）対応

| 項目 | 内容と理由 |
| --- | --- |
| GitHub CLI | GitHub 公式の apt リポジトリ（`https://cli.github.com/packages`）から導入。署名鍵（`.devcontainer/apt/githubcli-archive-keyring.gpg`、取得元 `https://cli.github.com/packages/githubcli-archive-keyring.gpg`）はリポジトリに含め、CI が SHA-256（`6084d5d7…`）を照合する。Debian の `gh` は更新が遅いため使わない |
| 基本ツール | git（`/usr/local/bin/git`）・openssh-client・curl・jq・less・nano・make・unzip・bash-completion・tzdata はベースイメージに含まれることを確認。追加はしていない |
| `/etc/gitconfig` | このイメージの git もシステム設定に `/etc/gitconfig` を読むことを確認。github.com の SSH の URL を HTTPS に読み替える（ホストに SSH エージェントがなくても push できる）。`GIT_CONFIG_SYSTEM=/etc/devcontainer/gitconfig-ssh` で解除できる。日本語ファイル名の表示などの既定値も設定 |
| github.com のホスト鍵 | `/etc/ssh/ssh_known_hosts` に登録。指紋は CI が[公式の値](https://docs.github.com/en/authentication/keeping-your-account-and-data-secure/githubs-ssh-key-fingerprints)と照合 |
| シェルの履歴 | 名前付きボリューム `/commandhistory`（Dev Container ごと）。コンテナを作り直しても残る |
| タイムゾーン | ホストの `TZ`、なければ `Asia/Tokyo` |
| 改行コード | `.gitattributes` の `* text=auto eol=lf` で LF に固定（`*.bat` は CRLF、`*.jar` / `*.gpg` はバイナリ）。CI の Windows / macOS ジョブでも LF でチェックアウトされることを確認 |
| ファイル名 | Windows でチェックアウトできない名前（末尾の空白・ドット、`<>:"|?*`、予約名、大文字小文字だけが違う名前）がないことを確認 |
| arm64 | Apple シリコンの Mac は arm64 のイメージを使う。ベースイメージ、GitHub CLI の apt リポジトリ、Kotlin LSP（[リリース一覧](https://github.com/Kotlin/kotlin-lsp/blob/main/RELEASES.md) に Linux-arm64 版の VSIX あり。調査時点 v271.3588.0 / 拡張 0.0.162）は arm64 に対応。CI で amd64 と arm64 の両方をビルドして同じ検査をする |
| ホストの OS | CI の `build` ジョブを Linux / Windows / macOS で実行し、`./gradlew build` まで通す |

devcontainer-python の `make doctor`（環境の診断）とコミット前フックは取り込んでいない。

## 検証状況

2026-12-16、Linux x64 で確認。

| 検証 | 結果 |
| --- | --- |
| `./gradlew build`（OpenJDK 21） | 成功（ktlint / detekt / テスト）。`--warning-mode all` で出る非推奨警告は detekt 1.23.8 由来の 2 件のみ |
| JDK 25（Temurin 25.0.5）での試行 | 上記のとおり detekt が失敗。Kotlin のコンパイルは成功 |
| Wrapper | 配布 ZIP の SHA-256 を `services.gradle.org` の公式値で設定。Wrapper の JAR の SHA-256 が公式値と一致 |
| 監査 | Trivy 0.76.2 でロックファイル 2 つを検査し 0 件（logback の引き上げ前は LOW 3 件） |
| ベースイメージ | `3.1.10-21-trixie` を取得し、OS・JDK のパス・基本ツール・Live Share の前提ライブラリ・`/etc/gitconfig` の扱いを確認 |
| Dockerfile | 検証環境から `cli.github.com` と Debian のミラーに到達できないため、`gh` の導入を除いた近似イメージをビルドし、Git の読み替えと `GIT_CONFIG_SYSTEM` による解除、ホスト鍵の指紋 3 件、`vscode` ユーザーの履歴ファイルの場所、拡張機能ディレクトリの所有者を確認。実際の Dockerfile のビルドと `gh` の導入は CI（amd64 / arm64）で確認する |
| JSON / CI 構文 | `devcontainer.json`・`.vsls.json`・`.vscode/*.json` を JSONC として解析。`ci.yml` は actionlint 1.7.12 で成功 |
| Windows / macOS / arm64 | 検証環境では実行できないため CI（windows-latest / macos-latest / ubuntu-24.04-arm）で確認する |
| Docker Desktop 上での起動 | **未検証**（macOS / Windows とも） |
| Codespaces / Live Share の実機 | **未検証**。Codespace の作成、Live Share のセッション開始、ゲストの参加と承認、`.env` が見えないこと |
| Kotlin LSP のゲストへの言語機能 | **未検証**。Kotlin LSP（Alpha）がゲストに補完・診断を提供できるかは実機でしか確認できない |
| Windows で `C:\` 上のフォルダを開いたときの `watch:` タスク | **未検証**（README の注意は Docker Desktop の一般的な制約に基づく） |
| Dependabot によるロックファイルの更新 | **未検証**（マージ後の Dependabot の PR で確認する） |

### 手動確認手順

1. 最新安定版 VS Code で **Dev Containers: Rebuild and Reopen in Container** を実行し、`postCreateCommand` の
   `./gradlew --version` が Gradle 9.9.4 / JVM 21 を表示することを確認する
2. コンテナのターミナルで `gh --version`、`git config --system --list`、`echo $TZ` を確認する
3. Kotlin LSP のインポート完了後、補完と意図的な型エラーの表示を確認して変更を戻す
4. GitHub でこのリポジトリの Codespace を作成し、Live Share 拡張が導入済みであることを確認する
5. **Live Share: Start Collaboration Session** で共有を開始し、別アカウントのゲストが参加時に承認を求められること、
   ゲスト側で Kotlin の補完・診断が出るか、`.env` が見えないことを確認する
