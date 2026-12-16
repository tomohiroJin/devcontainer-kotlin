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
5. Kotlin の拡張は **初回だけ大きなダウンロードがある**（IntelliJ の解析エンジンと
   JBR を同梱しているため。展開後で 1.2GB あった）。落とし終わるとプロジェクトの
   インポートとインデックス作成が走り、そこまで済んで初めて補完・エラー表示が効く。
   全部で数分かかると思っておくとよい。
   2 回目以降は名前付きボリュームに残るので、Rebuild しても再ダウンロードは発生しない
6. 「静的解析の指摘をすぐ出したい」なら、次節の `watch:` タスクを常駐させる

## エラーの見つけかた

出どころは **3 系統**ある。担当が違うので、どれが何を出すのかを押さえておく。

| 出どころ | 出るもの | タイミング |
| --- | --- | --- |
| **Kotlin LSP**（エディタ上に直接） | 型エラー、未解決の参照、重複宣言 | 入力中にリアルタイム |
| **`watch:` タスク**（`Problems` パネル） | ktlint / detekt の指摘、テストの失敗 | **保存するたび自動** |
| **`gradle:` タスク**（`Problems` パネル） | 上記すべて。CI と同じ内容 | 明示的に実行したとき |

LSP は ktlint / detekt / テストを見ない。逆に ktlint / detekt はコンパイルを要求しないので、
**コードが壊れていても書式と静的解析の指摘は出る**。両方を並べて初めて全体が見える。

### 保存のたびに解析させる（推奨）

`Cmd+Shift+P` → **Tasks: Run Task** → **watch: 静的解析 (ktlint + detekt)** を一度起動すると、
以後は常駐して保存のたびに ktlint と detekt が走り、結果が `Problems` に反映される。
`runOn: folderOpen` を設定してあるので、**コンテナに接続した時点で自動的に走り出す**
（初回だけ VSCode が実行の許可を聞いてくる）。

仕組みは Gradle の継続ビルド (`./gradlew -t`)。入力ファイルを監視して差分だけ再実行する。

- 実測で **1 サイクル約 0.4 秒**。設定キャッシュを有効にしてあるのが効いている
- **macOS 側で保存した変更もコンテナ内の監視に伝わる**（Docker Desktop 経由で確認済み）
- 出力を直接見たいときは、ターミナルパネルのドロップダウンから該当タスクを選ぶ

TDD で回すなら **watch: テスト**（`./gradlew -t test`）もある。保存のたびにテストが走る。
ただし 2 つの `watch:` を同時に常駐させると Gradle デーモンが 2 つ立ってメモリを取り合うので、
**どちらか一方だけ**にすること。

### コミット前

`Cmd+Shift+B`（= `./gradlew build`）を一度通す。CI と同じ内容が走り、コンパイルエラー・
ktlint・detekt・テスト失敗がすべて `Problems` に並ぶ。行をクリックすれば該当箇所へ飛べる。

`watch:` を常駐させていても、これは省かないこと。`watch: 静的解析` はテストを回さず、
`watch: テスト` は ktlint / detekt を回さない。**`build` だけが CI と同じ全体を見る。**

### エディタ側に何も出ないとき

まず本当にエラーのあるコードで試したうえで、
「トラブルシューティング → エディタにエラーが一切出ない / 補完が効かない」を見ること。

## 動作確認のしかた

すべて `Cmd+Shift+P` → **Tasks: Run Task** から選ぶ（`.vscode/tasks.json`）。
ターミナルで直に叩いてもよい。

タスクは 2 系統ある。

| 接頭辞 | 性格 |
| --- | --- |
| `watch:` | **常駐**。`./gradlew -t` がファイルを監視し、保存のたびに自動で走る |
| `gradle:` / `ktlint:` / `detekt` | **単発**。明示的に実行したときだけ走る |

### 1. テストを回す（主役はここ）

| タスク | コマンド | 用途 |
| --- | --- | --- |
| **watch: テスト** | `./gradlew -t test` | 保存のたびに自動実行（TDD ループ） |
| **gradle: test** | `./gradlew test` | 全テスト |
| **gradle: test (絞り込み)** | `./gradlew test --rerun --tests "<入力>"` | 1 クラス / 1 メソッドだけ |

絞り込みの入力例:

| 入力 | 対象 |
| --- | --- |
| `MainTest` | クラス単位 |
| `*Main*` | 部分一致 |
| `*.引数にKotlinを渡すとHello, Kotlin!が返ることを確認する` | メソッド単位（バッククォート名もそのまま書ける） |

> Kotlin LSP はテスト検出を提供していないため、VSCode のテストエクスプローラ
> （左のフラスコアイコン）には何も出ない。その代わりがこの絞り込みタスク。
> `--rerun` を付けてあるのは、同じ絞り込みだと Gradle が `UP-TO-DATE` でスキップして
> 「実行したのに何も出ない」状態になるため。

### 2. アプリを動かす

| タスク | コマンド |
| --- | --- |
| **gradle: run** | `./gradlew run` |
| **gradle: run (引数を指定)** | `./gradlew run --args="<入力>"` |

### 3. ステップ実行する

後述の「デバッグ」を参照。

## よく使うコマンド

**コンテナ内のターミナル**で実行する（VSCode の統合ターミナルはコンテナの中）。

| コマンド | 内容 |
| --- | --- |
| `./gradlew build` | コンパイル + ktlint + detekt + テスト（CI と同じ内容） |
| `./gradlew test` | テストのみ実行 |
| `./gradlew test --tests "MainTest"` | テストを絞って実行 |
| `./gradlew run` | アプリを実行 |
| `./gradlew run --args="Alice"` | 引数付きで実行 |
| `./gradlew ktlintFormat` | 書式を自動整形 |
| `./gradlew ktlintCheck` | 書式チェックのみ |
| `./gradlew detekt` | 静的解析（レポート: `build/reports/detekt/detekt.html`） |
| `./gradlew clean` | ビルド成果物の削除 |

テストのレポートは `build/reports/tests/test/index.html` に出る。

### ホスト側から実行する場合

**ホストの macOS には JDK が無い。** ホストのターミナルで `./gradlew` を叩くと
`Unable to locate a Java Runtime` で落ちる。JDK も Gradle もコンテナの中にしか無いため。

VSCode の外から（ホストのターミナルや、ホストで動かしているツールから）ビルドや
テストを走らせたいときは、稼働中のコンテナに委譲するラッパを使う。

```sh
./scripts/gradlew-in-container.sh build
./scripts/gradlew-in-container.sh test --tests "MainTest"
```

引数はそのまま `./gradlew` に渡り、終了コードも透過する。コンテナは
`devcontainer.local_folder` ラベルで引いているので、Rebuild でコンテナ名が変わっても動く。
起動していなければその旨を出して止まる。

### 設定キャッシュについて

`gradle.properties` で `org.gradle.configuration-cache=true` にしてある。
タスクグラフの計算結果を再利用するので、2 回目以降の起動が速い。

| | 実測 |
| --- | --- |
| 初回（entry stored） | 約 5 秒 |
| 2 回目以降（reused） | 約 0.9 秒 |

この差が `watch:` タスクの 1 サイクルと、コマンドラインでの待ち時間にそのまま効く。
ビルドスクリプトを変更すると entry が作り直されるので、その回だけ遅くなる。
設定キャッシュが原因かを切り分けたいときは `--no-configuration-cache` を付ける。

## デバッグ

`F5` 一発ではなく **2 手順**になる。アプリでもテストでも流れは同じで、
「ポート 5005 で待たせてから、F5 でアタッチする」だけ。

**アプリをデバッグする場合**

1. `Cmd+Shift+P` → **Tasks: Run Task** → **gradle: run (debug-jvm)**
   （`./gradlew run --debug-jvm` が走り、JVM がポート 5005 で接続を待った状態で止まる）
2. `F5` で **Kotlin: Attach (JDWP, 5005)** を選んでアタッチする

**テストをデバッグする場合**

1. `Tasks: Run Task` → **gradle: test (debug-jvm)** → 対象のテストを入力する
   （絞り込まないと全テストが順番に止まりに来るので、1 つに絞ること）
2. `F5` で **Kotlin: Attach (JDWP, 5005)** を選ぶ

なぜ 2 手順かというと、「F5 で main を直接起動する」デバッガを提供していたのが
`fwcd.kotlin` で、その拡張自体をやめたため（理由は後述）。JetBrains の Kotlin LSP にも
デバッガ（`intellij_debugger`）は載っているが Alpha かつアタッチ専用で、設定項目も
公開されていない。`launch.json` には両方の構成を入れてあるので、
`Kotlin: Attach (IntelliJ debugger / 実験的)` のほうが素直に動くならそちらでよい。

## 構成

```
.devcontainer/Dockerfile              ベースイメージ + 拡張機能ディレクトリの下ごしらえ
.devcontainer/devcontainer.json       Dev Container 定義（JDK 21 / Gradle / 拡張機能）
.devcontainer/devcontainer-lock.json  Feature のバージョン固定（再現性のためコミットする）
.vscode/extensions.json               ローカル側に入れる拡張の推奨リスト＋除外リスト
.vscode/tasks.json, launch.json       ビルドタスクとデバッグ構成
.github/workflows/ci.yml              CI（ビルド＋Dev Container の疎通確認）
CLAUDE.md                             Claude Code 向けの前提と手順
scripts/install-host-extensions.sh    ローカル側拡張の一括インストール
scripts/prune-container-extensions.sh コンテナに残った不要な拡張の掃除
scripts/gradlew-in-container.sh       ホストからコンテナ内の ./gradlew を叩く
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

`src` の中身は動作確認用のサンプル。

| パッケージ | 内容 |
| --- | --- |
| `com.example.app` | `main`（`./gradlew run` の入り口）と `greeting`、対応する `MainTest` |

題材を足すときは `com.example.app.<題材名>` としてパッケージを切り、
`src/test/kotlin/` 側に同じ階層でテストを置く。

**ディレクトリと `package` 宣言は一致させること。** Kotlin の言語仕様上はずれていても
コンパイルは通るが、LSP のシンボル解決やナビゲーションが崩れる。

### コンテナの中身

- ベースイメージ: `mcr.microsoft.com/devcontainers/java:1-21-bookworm`（JDK 21）。
  `.devcontainer/Dockerfile` で 1 枚かぶせているが、やっているのは
  `~/.vscode-server/extensions` を `vscode` 所有で作ることだけ（理由は下記）
- Dev Container Feature `ghcr.io/devcontainers/features/java` で `gradle` コマンドも追加
  （通常のビルドは Wrapper を使うので、`gradle init` などの補助用途）
- 名前付きボリューム 2 つ。どちらもコンテナを作り直しても中身が残る

| ボリューム | マウント先 | 目的 |
| --- | --- | --- |
| `devcontainer-kotlin-gradle` | `/home/vscode/.gradle` | 依存ライブラリと Gradle 本体のキャッシュ |
| `devcontainer-kotlin-extensions` | `/home/vscode/.vscode-server/extensions` | 拡張機能。Kotlin LSP だけで 1.2GB あるので毎回落とし直したくない |

後者には注意点がある。空の名前付きボリュームを既存パスに被せると、Docker は
**イメージ側のディレクトリの中身と所有者**をボリュームへコピーする。イメージに
そのパスが無いとボリュームは `root` 所有で作られ、VSCode Server が拡張を書き込めず
`Permission denied` で接続自体が失敗する。`postCreateCommand` での `chown` は
VSCode Server の起動より後なので間に合わない。そのため Dockerfile 側で先に作っている。

VSCode Server 本体 (`~/.vscode-server/bin`) はボリュームに含めていない。
あれは VSCode のバージョンに紐づくので、残しても古い版が溜まるだけになる。

## VSCode 拡張の自動インストール

拡張は「コンテナ側」と「ローカル側」の 2 つに分かれる。定義場所と入り方が違うので注意。

### コンテナ側（`.devcontainer/devcontainer.json`）— 完全自動

コンテナに接続した時点で VSCode が自動インストールする。確認ダイアログは出ない。
リモートの VSCode Server 側に入るので、ローカルの拡張一覧は汚さない。

| 拡張 | 用途 |
| --- | --- |
| `JetBrains.kotlin-server` | **Kotlin の言語サーバ（JetBrains 公式）**。補完・診断・ナビゲーション |
| `vscjava.vscode-gradle` | Gradle タスクの GUI 実行 |
| `vscjava.vscode-java-debug` | JVM デバッガ（JDWP アタッチ用） |
| `editorconfig.editorconfig` | `.editorconfig` の適用 |
| `tamasfe.even-better-toml` | `gradle/libs.versions.toml` の編集支援 |
| `github.vscode-github-actions` | `.github/workflows/` の編集支援 |
| `usernamehw.errorlens` | 診断を行内に直接表示する（見落とし防止） |

追加したい場合は `devcontainer.json` の `customizations.vscode.extensions` に
拡張 ID を足して **Dev Containers: Rebuild Container**。

**消す場合は設定から消すだけでは足りない。** 拡張の実体は名前付きボリュームに残るため、
`./scripts/prune-container-extensions.sh` などで明示的に削除する必要がある
（後述の「拡張がボリュームに残り続ける問題」）。

#### 言語サーバに JetBrains 公式を使っている理由

以前は `fwcd.kotlin` を使っていたが、2026 年時点ではこちらが実質の標準になっている。

- [`JetBrains.kotlin-server`（Kotlin by JetBrains）](https://marketplace.visualstudio.com/items?itemName=JetBrains.kotlin-server)
  は 2026 年 5 月の KotlinConf で Alpha 公開された公式拡張。
  [Kotlin LSP](https://github.com/Kotlin/kotlin-lsp) が本体で、IntelliJ IDEA と
  Kotlin プラグインの実装がそのまま土台になっている（Apache 2.0 / 無償）
- **JBR を同梱**しているので、言語サーバ用の JDK 設定が要らない。
  `kotlin.java.home` のようなパス指定で事故る余地が消えた
- Linux arm64 / amd64 の**プラットフォーム別ビルド**が Marketplace にあり、
  VSCode がコンテナ側に合うものを選んで入れる。devcontainer での利用実績もある
  （[kotlin-lsp#199](https://github.com/Kotlin/kotlin-lsp/issues/199)）
- Gradle / Maven のプロジェクトインポートに正式対応。**Kotlin のバージョン上限も無い**
  （旧構成にあった「Kotlin は 2.2.x まで」という制約はこれで消えた）

一方 `fwcd.kotlin` 側の事情:

- 拡張は 2024-12、言語サーバ本体（1.3.13）は 2025-01 で更新が止まっている
- その 1.3.13 が同梱するコンパイラは Kotlin 2.1.0 で、それより新しい stdlib の
  メタデータを読めない。実測では 2.3.x 以降で `println` などが未解決になった
- 言語サーバもデバッグアダプタも「初回起動時に GitHub Releases から自分で
  ダウンロードする」方式で、失敗しても警告 1 行しか出ない。展開先は
  `~/.vscode-server` 配下なのでコンテナ再作成のたびに消える
- 初回起動時の通知を**クリックせずに放置・消去すると、`kotlin.languageServer.enabled` と
  `kotlin.debugAdapter.enabled` を `false` にして永続化し、以後プロンプトも二度と出ない**
  ([`extension.ts`](https://github.com/fwcd/vscode-kotlin/blob/main/src/extension.ts) の
  `activate()` が `showInformationMessage` の結果を `!result` で握り潰している)。
  「コンテナを起動したのに一切エラーが出ない」が起きたときの有力な容疑者がこれで、
  しかも一度こうなると設定を手で戻すまで復旧しない

引き換えに諦めたもの:

- **`.kts` の言語支援**。公式拡張が言語登録しているのは `.kt` だけなので、
  `build.gradle.kts` の補完は効かない（`fwcd.kotlin` は効いた）
- **F5 一発のデバッグ実行**（前述のとおりアタッチ 2 手順になる）
- Kotlin Multiplatform（未対応。JVM のみ）

#### Extension Pack for Java を入れない理由

`vscjava.vscode-java-pack`（Extension Pack for Java）は入れていない。
VSCode は Gradle プロジェクトを開くとこれを勧めてくるが、入れると依存として
`redhat.java`（Eclipse JDT ベースの Java 言語サーバ）が付いてくる。

JDT は **Java 専用エンジンで `.kt` には何も提供しない**。それでいて、

- 常駐して JVM を 1 つ余計に抱える
- Kotlin LSP と同じ Gradle プロジェクトを二重にインポートする

という無駄が出る。JetBrains 自身も、自社の言語サーバと Red Hat / Oracle の Java 拡張は
機能が重複するので併用時は一方を無効化するよう案内している。

パックが連れてくるものの内訳（実際の `extensionPack` 宣言）:

```
vscjava.vscode-java-pack
  ├─ redhat.java                    ← JDT 本体。185MB。Kotlin には無力
  ├─ vscjava.vscode-java-debug      ← これだけは使う（依存ゼロで単体動作する）
  ├─ vscjava.vscode-java-test       ← redhat.java 依存。JDT は Kotlin のテストを検出しない
  ├─ vscjava.vscode-maven           ← このリポジトリは Gradle
  ├─ vscjava.vscode-gradle          ← これも使う（依存ゼロ）
  └─ vscjava.vscode-java-dependency ← Java のプロジェクトビュー
```

必要なのは `vscode-java-debug` と `vscode-gradle` の 2 つだけで、どちらも
`extensionDependencies` が空なので単体で動く。だから **パックを介さず個別に**
`devcontainer.json` に書いている。旧 README にあった「Gradle プロジェクトの読み込みに
`redhat.java` が必要」は誤り。

再発防止として `.vscode/extensions.json` の `unwantedRecommendations` にパック一式を
入れてあるので、VSCode はこれらを勧めてこなくなる。

#### 拡張がボリュームに残り続ける問題

`devcontainer.json` の `extensions` は「接続時にこれを入れる」を指示するだけで、
**「これ以外を消す」という意味は持たない**。加えてこのリポジトリは拡張の展開先を
名前付きボリュームに逃がしているため、**Rebuild Container をしても過去に入った拡張は
残り続ける**。結果として設定ファイルに書いていない拡張が積もっていく。

設定を信じて「消したはず」と思っていても、実物は動き続けている。棚卸しの方法:

```sh
code --list-extensions          # コンテナ内の統合ターミナルで実行する
```

`devcontainer.json` に書いていないものが出てきたら、掃除する:

```sh
./scripts/prune-container-extensions.sh       # 対象を表示して確認を求める
./scripts/prune-container-extensions.sh -y    # 確認なしで削除
```

実行後は `Cmd+Shift+P` → **Developer: Reload Window** で反映する。
消す対象は「Kotlin には効かないのに常駐して重いもの」に絞ってあり、
UI 言語パックのような好みの設定には触らない。

### ローカル側（`.vscode/extensions.json`）— 推奨として案内

リモート接続そのものに必要な拡張は、コンテナに入る *前* にローカルへ入っている必要がある。
そのためコンテナ側では入れられず、VSCode の「推奨拡張機能」として案内する。

| 拡張 | 用途 |
| --- | --- |
| `ms-vscode-remote.vscode-remote-extensionpack` | リモート開発一式（Dev Containers / Remote-SSH / WSL / Tunnels） |
| `ms-vscode.remote-explorer` | リモート接続先の一覧・切り替え UI |
| `ms-azuretools.vscode-containers` | コンテナ / イメージ / ボリュームの管理 |

> 3 つ目は以前 `ms-azuretools.vscode-docker` だったもの。中身が Container Tools
> (`vscode-containers`) に移り、旧 ID は薄い extension pack になったので直接こちらを入れる。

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
編集中に指摘を受け取りたい場合は **watch: 静的解析 (ktlint + detekt)** を常駐させる
（「エラーの見つけかた → 保存のたびに解析させる」を参照）。

> **detekt は型解決なしで動いている。** `detekt` タスクは単体のソース解析で、
> クラスパスを使わない。型情報を要求するルール（`UnnecessaryLet` など）は検出されない。
> 型解決ありの `detektMain` / `detektTest` も存在するが EXPERIMENTAL 扱いで、
> コンパイル済みクラスパスを要求するぶん重いので、常駐監視には使っていない。

### 保存時の自動整形について（重要）

**Kotlin の保存時整形は意図的に無効にしてある。**

Kotlin LSP は IntelliJ のコードスタイルで整形する。このリポジトリは書式を **ktlint** で
統一しているため、両方を有効にすると「保存時に LSP が整形 → `ktlintCheck` が別ルールで
落ちる」という衝突が起きる。そのため `devcontainer.json` で以下を設定している。

```jsonc
"[kotlin]": { "editor.formatOnSave": false }
```

整形したいときは `./gradlew ktlintFormat`、または `Tasks: Run Task` → **ktlint: format** を使う。
明示的に LSP の整形をかけたいときは `Shift+Option+F`（Format Document）で個別に呼べる。

> 保存時整形をどうしても使いたい場合は、ktlint をやめて ktfmt に寄せる
> （`com.ncorti.ktfmt.gradle` プラグイン）ほうが一貫する。

> **旧構成からの変更点**: 以前は `kotlin.formatting.formatter: "none"` も設定していたが、
> **これは `fwcd.kotlin` に存在しない設定名**で、実際には何も効いていなかった。
> 効いていたのは `editor.formatOnSave: false` のほうだけ。

## 採用しなかった選択肢

一般に勧められるが、この構成では意図的に採らなかったもの。
「なぜ入っていないのか」を後から掘り返さずに済むように残しておく。

| 選択肢 | 採らなかった理由 |
| --- | --- |
| **`JetBrains.intellij-server`**（Java & Kotlin by IntelliJ IDEA） | IntelliJ の実エンジンを使い、DAP デバッグと本格的なリファクタリングが付く。ただしプレビュー期間後は **IntelliJ IDEA Ultimate のサブスクリプションが必要**。JetBrains 自身が「純 Kotlin プロジェクトならサブスク不要の Kotlin LSP でよい」と案内しており、このリポジトリは純 Kotlin なので前者で足りる |
| **Extension Pack for Java** | `redhat.java`（JDT）を連れてくる。Java 専用エンジンで `.kt` には無力なうえ常駐する。詳細は「Extension Pack for Java を入れない理由」 |
| **`vscjava.vscode-java-test`**（テストエクスプローラ） | JDT ベースなので **Kotlin のテストを検出しない**。代わりに `gradle: test (絞り込み)` タスクと `watch: テスト` を用意してある |
| **Kotest / MockK** | 現状の題材は入出力の決まった純粋関数が中心で、モックの対象になる依存が無い。`kotlin("test")` + JUnit Platform で足りている。DI やインターフェースを挟む題材を書くようになったら再検討する |
| **mise / SDKMAN での JDK 管理** | JDK はコンテナイメージに同梱されており、ホストにツールチェインを置かない方針。ホストから叩きたい場合は `scripts/gradlew-in-container.sh` で委譲する |
| **JDK を Temurin に統一** | コンテナはイメージ同梱の Microsoft Build of OpenJDK 21 を使う。`jvmToolchain(21)` を指定してあるのでコンパイル結果は揃い、わざわざ別ディストリビューションを追加ダウンロードする利点が無い。CI の `build` ジョブは Temurin 21 だが、`devcontainer parity` ジョブが同一イメージでビルドを検証している |
| **保存時の LSP 整形** | ktlint と衝突する。「保存時の自動整形について」を参照 |

### IntelliJ IDEA との使い分け

VSCode 単体で完結させる必要はない。IntelliJ IDEA は 2025.3 で Community / Ultimate が
統合され、**Kotlin のコア開発機能は無料枠で使える**。同じ Gradle プロジェクトをそのまま開ける。

| 作業 | 向いている場所 |
| --- | --- |
| 日常のコード記述、AI 支援での実装 | VSCode |
| ビジュアルなステップ実行デバッグ | IntelliJ IDEA |
| 複雑なリファクタリング（メソッド抽出、型の一括変更） | IntelliJ IDEA |
| テストの反復実行（GUI ランナー） | IntelliJ IDEA |

Kotlin LSP の DAP が安定版になれば、デバッグは VSCode 側に寄せられる見込み。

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
| Kotlin / ktlint / detekt | `gradle/libs.versions.toml` |
| JDK | `.devcontainer/Dockerfile` の `FROM` タグと `build.gradle.kts` の `jvmToolchain(21)` の両方 |
| Gradle | `./gradlew wrapper --gradle-version <version>` を実行 |

Kotlin のバージョン上限は無くなった（旧構成では `fwcd.kotlin` の同梱コンパイラの都合で
2.2.x が上限だった）。上げたあとは Kotlin LSP の Output に取り込みエラーが出ていないか、
補完が効くかだけ確認すること。

変更後は **Dev Containers: Rebuild Container** でコンテナを作り直す。

## トラブルシューティング

### エディタにエラーが一切出ない / 補完が効かない

**まず「本当にエラーがあるコード」で試すこと。** `./gradlew build` が通る状態では
LSP が黙っているのが正しい。両者がズレているかどうかを先に確定させる。

```bash
./gradlew build   # ここで落ちるのにエディタが無反応なら、以下を順に確認する
```

1. **インデックスがまだ終わっていない。** 初回は拡張のダウンロード（約 400MB）→
   プロジェクトのインポート → インデックス作成、で数分かかる。
   ステータスバーの進捗表示か、`Output` パネルの **Kotlin LSP** チャンネルを見る
2. **拡張がそもそも入っていない。** コンテナ内のターミナルで確認する。
   ```bash
   ls ~/.vscode-server/extensions | grep -i kotlin   # jetbrains.kotlin-server-... が出るか
   ```
   出ない場合は Extensions ビューで `JetBrains.kotlin-server` の状態を見る。
   `Installing...` のまま固まっているなら、ボリュームの権限を疑う（次項）
3. **サーバのプロセスが動いていない。**
   ```bash
   ps aux | grep -i kotlin-lsp
   ```
4. **サーバを再起動する。** `Cmd+Shift+P` → **Kotlin: Restart LSP**
   （コマンド ID は `jetbrains.kotlin.restartLsp`）
5. **ワークスペースモデルを吐かせて中身を見る。**
   `Cmd+Shift+P` → **Export Workspace to JSON**（`jetbrains.exportWorkspaceToJson`）。
   ソースルートや依存が空なら、インポートに失敗している

### 拡張のインストールが `Installing...` のまま進まない

`~/.vscode-server/extensions` に被せた名前付きボリュームが `root` 所有になっている
可能性が高い。`.devcontainer/Dockerfile` でこのディレクトリを `vscode` 所有で作って
いるのはこれを防ぐためだが、**Dockerfile を入れる前に作られたボリュームが残っていると
そちらが優先されて再現する**。コンテナ内で確認する。

```bash
ls -ld ~/.vscode-server/extensions   # vscode vscode になっているか
```

`root` だったら、ホスト側でボリュームを捨てて作り直す。

```bash
docker volume rm devcontainer-kotlin-extensions
```

そのあと **Dev Containers: Rebuild Container**。

### Kotlin LSP のセットアップが最初の画面で固まる

`intellij.dataSharing` や `intellij.region` を `devcontainer.json` の `settings` に
書いていないか確認する。devcontainer 上で先回りして設定すると初期セットアップが
ハングして、サーバが起動しなくなる
（[kotlin-lsp#251](https://github.com/Kotlin/kotlin-lsp/issues/251)）。
このリポジトリでは意図的に設定していない。

### `build.gradle.kts` に補完も色も付かない

仕様。公式拡張が言語登録しているのは `.kt` だけで、`.kts` は対象外。
ビルドスクリプトを本格的に触るときは IntelliJ IDEA で開くのが早い。

### 「別ファイルとの重複宣言」のようなエラーの扱い

Kotlin LSP はプロジェクト全体をインデックスするので、`Redeclaration` の類も
エディタ上に出る。それでも `ktlint` / `detekt` / テスト失敗は LSP の守備範囲外なので、
`Cmd+Shift+B`（`gradle: build`）を通して Problems パネルで確認すること。
`.vscode/tasks.json` の `problemMatcher` がそれぞれの出力を拾うようにしてある。

### `watch:` タスクが保存に反応しない

継続ビルドはファイル監視 (inotify) に依存する。macOS ホストのバインドマウント越しでも
変更は伝わることを確認済みだが、疑わしい場合は切り分ける。

1. ターミナルパネルのドロップダウンから該当の `watch:` タスクを選び、出力を見る
2. 待機中なら `Waiting for changes to input files...` で止まっているはず
3. ファイルを保存して `Change detected, executing build...` が続くか確認する

2 が出ていなければタスクがそもそも起動していない。3 が出なければ監視が効いていないので、
`Tasks: Restart Running Task` でタスクを入れ直す。それでも駄目なら
`Gruntfuggly.triggertaskonsave` のような「保存時にタスクを起動する」拡張に切り替える
（VSCode タスク経由なので `problemMatcher` はそのまま使える）。

なお `watch:` を 2 つ同時に常駐させると Gradle デーモンが 2 つ立ち、
互いにメモリを取り合って両方遅くなる。どちらか一方にすること。

### コンテナは動くがビルドが遅い / OOM で落ちる

Kotlin LSP は IntelliJ の解析エンジンを丸ごと動かすので、Gradle デーモンと合わせると
それなりにメモリを食う。Docker Desktop の割り当てメモリが 4GB 程度だと苦しいので、
8GB 以上を推奨。JVM 引数を足したい場合は `devcontainer.json` に
`"intellij.additionalJvmArgs": ["-Xmx2g"]` を設定できる。

不要な言語サーバが常駐していないかも確認する。とくに `redhat.java` が入っていると
JDT が Kotlin に何も貢献しないまま JVM を 1 つ占有する。
棚卸しと掃除は「拡張がボリュームに残り続ける問題」を参照。

```sh
# コンテナ内で、どの言語サーバが動いているかを見る
ps aux | grep -iE 'redhat.java|kotlin-server' | grep -v grep
```

### 依存やインデックスを完全に捨てたい

```bash
docker volume rm devcontainer-kotlin-gradle       # Gradle の依存キャッシュ
docker volume rm devcontainer-kotlin-extensions   # 拡張機能（1.2GB 落とし直しになる）
```

拡張を丸ごと捨てるのは、残留した拡張を一掃する最も確実な手段でもある
（ただし Kotlin LSP のダウンロードからやり直しになる）。
選択的に消したいだけなら `./scripts/prune-container-extensions.sh` を使う。

## メモ

- `.gradle/` `build/` `.kotlin/` は Git 管理外。Wrapper の JAR (`gradle/wrapper/gradle-wrapper.jar`)
  は意図的にコミットしている（これが無いと Wrapper が動かない）
- キャッシュを捨てたい場合の `docker volume rm` はトラブルシューティングの項を参照
- ビルド時に `Deprecated Gradle features were used ... incompatible with Gradle 10` が出るが、
  これは detekt 1.23.8 のプラグインが `ReportingExtension.file(String)` を使っているため。
  Gradle 9 では問題なく動く。detekt 2.x か Gradle 10 対応版で解消される見込み
- detekt の既存指摘をまとめて棚上げしたい場合は `./gradlew detektBaseline`。
  `config/detekt/baseline.xml` が生成され、以降は自動で読み込まれる
