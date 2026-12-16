#!/usr/bin/env bash
# コンテナ側の VSCode に残った「このプロジェクトでは要らない拡張」を取り除く。
#
# ■ なぜ必要か
#
# devcontainer.json の `extensions` は「接続時にこれを入れる」を指示するだけで、
# 「これ以外を消す」という意味は持たない。加えてこのリポジトリは拡張の展開先
# (~/.vscode-server/extensions) を名前付きボリュームに逃がしているため、
# Rebuild Container をしても過去に入った拡張はそのまま残り続ける。
# 結果として devcontainer.json に書いていない拡張が積もっていく。
#
# ■ 何が問題か
#
# とくに Extension Pack for Java (vscjava.vscode-java-pack) が入ると、
# 依存として redhat.java (Eclipse JDT ベースの Java 言語サーバ) が同時に入る。
# JDT は Java 専用エンジンなので .kt には何も提供しないのに、
#   - 常駐して JVM を 1 つ余計に抱える (実測でコンテナメモリの数 % を占有)
#   - 同じ Gradle プロジェクトを Kotlin LSP と二重にインポートする
# という無駄が出る。JetBrains 自身も、自社の拡張と Red Hat / Oracle の Java 拡張は
# 機能が重複するので併用時は一方を無効化するよう案内している。
#
# ■ 使い方
#
# コンテナ内の VSCode 統合ターミナルから実行する (ホストの Terminal.app ではない):
#   ./scripts/prune-container-extensions.sh        削除対象を表示して確認を求める
#   ./scripts/prune-container-extensions.sh -y     確認せずに削除する
#
# 実行後は Cmd+Shift+P → "Developer: Reload Window" で反映する。
set -euo pipefail

# 削除する拡張。「Kotlin には効かないのに常駐して重い」ものだけを挙げている。
#
# vscjava.vscode-java-pack を先頭に置いているのは、これが下の 4 つを引き連れる
# Extension Pack だからで、これを残したまま個別に消しても VSCode が入れ直す。
UNWANTED=(
  vscjava.vscode-java-pack       # Extension Pack for Java 本体。以下を丸ごと連れてくる
  redhat.java                    # Eclipse JDT。Java 専用エンジンで .kt には無力
  vscjava.vscode-java-test       # redhat.java 依存。JDT が Kotlin のテストを検出できない
  vscjava.vscode-java-dependency # Java のプロジェクトビュー
  vscjava.vscode-maven           # このリポジトリは Gradle
  dbaeumer.vscode-eslint         # JS/TS 用。Kotlin プロジェクトには無関係
)

# 残すもの (参考、消さないこと):
#   JetBrains.kotlin-server        Kotlin 本体の言語サーバ
#   vscjava.vscode-gradle          依存ゼロで単体動作する
#   vscjava.vscode-java-debug      依存ゼロ。JDWP アタッチに使っている
#   ms-ceintl.vscode-language-pack-ja  UI 言語の好み
#   ms-azuretools.vscode-containers    .vscode/extensions.json 由来。無害

if [ -z "${REMOTE_CONTAINERS:-}${CODESPACES:-}" ] && [ ! -d /home/vscode/.vscode-server ]; then
  cat >&2 <<'EOS'
error: このスクリプトはコンテナの中で実行してください。

VSCode でコンテナに接続し、統合ターミナル (Ctrl+`) から実行します。
EOS
  exit 1
fi

# `code` の実体を探す。
#
# PATH 上の `code` はイメージ同梱のラッパで、VSCode 統合ターミナルの外では
# "code or code-insiders is not installed" と言って落ちる。つまり「見つかるか」では
# 判定できないので、候補を順に `--list-extensions` にかけて実際に応答した方を採る。
#
# remote-cli 版は VSCode Server との通信に IPC ソケットを要求する。統合ターミナル
# なら VSCODE_IPC_HOOK_CLI が入っているが、docker exec で入った素のシェルには
# 無いので、その場合だけ一番新しいソケットを拾う。
if [ -z "${VSCODE_IPC_HOOK_CLI:-}" ]; then
  VSCODE_IPC_HOOK_CLI=$(ls -t /tmp/vscode-ipc-*.sock 2>/dev/null | head -1 || true)
  export VSCODE_IPC_HOOK_CLI
fi

CODE=""
INSTALLED=""
for candidate in \
  "$(command -v code 2>/dev/null || true)" \
  $(ls -t /home/vscode/.vscode-server/bin/*/bin/remote-cli/code 2>/dev/null || true); do
  [ -n "${candidate}" ] || continue
  if INSTALLED=$("${candidate}" --list-extensions 2>/dev/null) && [ -n "${INSTALLED}" ]; then
    CODE="${candidate}"
    break
  fi
done

if [ -z "${CODE}" ]; then
  cat >&2 <<'EOS'
error: 拡張を操作できる code コマンドが見つかりませんでした。

VSCode でコンテナに接続したうえで、統合ターミナル (Ctrl+`) から実行してください。
EOS
  exit 1
fi

TARGETS=()
for ext in "${UNWANTED[@]}"; do
  if grep -qix "${ext}" <<<"${INSTALLED}"; then
    TARGETS+=("${ext}")
  fi
done

if [ ${#TARGETS[@]} -eq 0 ]; then
  echo "削除対象の拡張はありません。"
  exit 0
fi

echo "以下の拡張をコンテナ側から削除します:"
printf '  - %s\n' "${TARGETS[@]}"
echo

if [ "${1:-}" != "-y" ]; then
  read -r -p "続行しますか? [y/N] " reply
  case "${reply}" in
    [yY] | [yY][eE][sS]) ;;
    *)
      echo "中止しました。"
      exit 0
      ;;
  esac
fi

for ext in "${TARGETS[@]}"; do
  echo "==> uninstalling ${ext}"
  "${CODE}" --uninstall-extension "${ext}"
done

echo
echo "完了しました。Cmd+Shift+P → \"Developer: Reload Window\" で反映してください。"
