#!/usr/bin/env bash
# ホスト (macOS) から、稼働中の Dev Container の中で ./gradlew を実行する。
#
# ■ なぜ必要か
#
# このリポジトリの JDK と Gradle はコンテナの中にしか無い。ホストで ./gradlew を
# 叩くと "Unable to locate a Java Runtime" で落ちる。
#
# VSCode の統合ターミナルはコンテナの中なのでそのまま ./gradlew が使えるが、
# ホスト側で動かしているツール (Claude Code、ホストの Terminal.app、エディタ外の
# スクリプトなど) からはビルドやテストを実行できない。その差を埋めるのがこれ。
#
# ■ 使い方
#
#   ./scripts/gradlew-in-container.sh build
#   ./scripts/gradlew-in-container.sh test --tests "MainTest"
#   ./scripts/gradlew-in-container.sh ktlintFormat
#
# 引数はそのまま ./gradlew に渡る。終了コードも透過するので、CI 的に使える。
#
# ■ 前提
#
# VSCode でコンテナに接続済み (= コンテナが起動している) こと。
# 起動していなければ VSCode で開き直すか、Dev Containers CLI で起動する。
set -euo pipefail

# このスクリプトの位置からリポジトリのルートを求める (どこから呼ばれてもよいように)。
REPO_ROOT=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)

# Dev Containers が付けるラベルでコンテナを引く。コンテナ名は自動生成で
# Rebuild のたびに変わるが、このラベルはワークスペースのパスなので変わらない。
CONTAINER=$(docker ps -q --filter "label=devcontainer.local_folder=${REPO_ROOT}" | head -1)

if [ -z "${CONTAINER}" ]; then
  cat >&2 <<EOS
error: ${REPO_ROOT} の Dev Container が起動していません。

VSCode でこのフォルダを開き、"Reopen in Container" で接続してから
もう一度実行してください。
EOS
  exit 1
fi

# コンテナ内でのワークスペースのパス。devcontainer の既定は
# /workspaces/<フォルダ名> なので、そこから組み立てる。
WORKDIR="/workspaces/$(basename "${REPO_ROOT}")"

# -u vscode: remoteUser と揃える。root で走らせると build/ や .gradle/ が
#            root 所有になり、あとで VSCode 側から書けなくなる。
exec docker exec -u vscode -w "${WORKDIR}" "${CONTAINER}" ./gradlew "$@"
