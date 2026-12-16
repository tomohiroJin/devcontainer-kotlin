#!/usr/bin/env bash
# ローカル(ホスト)側の VSCode にリモート開発用の拡張を一括インストールする。
#
# コンテナ内に入る拡張は .devcontainer/devcontainer.json が自動で入れるので、
# このスクリプトが扱うのは「コンテナに接続する前に必要な」ローカル側の拡張だけ。
#
# 使い方: ./scripts/install-host-extensions.sh
set -euo pipefail

EXTENSIONS=(
  ms-vscode-remote.vscode-remote-extensionpack # Dev Containers / Remote-SSH / WSL / Tunnels
  ms-vscode.remote-explorer                    # リモート接続先の一覧 UI
  ms-azuretools.vscode-containers              # コンテナ / イメージ管理 (旧 vscode-docker)
)

if ! command -v code >/dev/null 2>&1; then
  cat >&2 <<'EOS'
error: `code` コマンドが見つかりません。

VSCode を開き、Cmd+Shift+P → "Shell Command: Install 'code' command in PATH"
を実行してから、もう一度このスクリプトを走らせてください。
EOS
  exit 1
fi

if [ -n "${REMOTE_CONTAINERS:-}${CODESPACES:-}" ]; then
  cat >&2 <<'EOS'
error: このスクリプトはコンテナの中ではなく、ローカルのターミナルで実行してください。
EOS
  exit 1
fi

for ext in "${EXTENSIONS[@]}"; do
  echo "==> installing ${ext}"
  code --install-extension "${ext}" --force
done

echo
echo "完了しました。VSCode を再読み込み (Cmd+Shift+P → Developer: Reload Window) してください。"
