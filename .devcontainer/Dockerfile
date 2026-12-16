# Microsoft 公式の Java 開発用イメージ (JDK 21 / Debian bookworm)
FROM mcr.microsoft.com/devcontainers/java:1-21-bookworm

# 拡張機能の展開先を名前付きボリュームに逃がすための下ごしらえ。
#
# JetBrains の Kotlin LSP (JetBrains.kotlin-server) は IntelliJ の解析エンジンと
# JBR を丸ごと同梱しているため展開後で 400MB 近くある。VSCode Server は拡張を
# ~/.vscode-server/extensions に入れるが、ここはコンテナを作り直すたびに消えるので、
# 何もしないと Rebuild のたびに 400MB を落とし直すことになる。
#
# そこで devcontainer.json の mounts でこのディレクトリに名前付きボリュームを被せる。
# ただし「空の名前付きボリュームを既存パスに被せると、Docker がイメージ側の
# ディレクトリの中身と所有者をボリュームへコピーする」という挙動が前提になるので、
# イメージの中に vscode 所有で作っておく必要がある。
# これを省くとボリュームが root 所有で作られ、VSCode Server が拡張を書き込めず
# "Permission denied" でコンテナへの接続自体が失敗する。
RUN mkdir -p /home/vscode/.vscode-server/extensions \
    && chown -R vscode:vscode /home/vscode/.vscode-server
