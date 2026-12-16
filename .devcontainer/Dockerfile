# syntax=docker/dockerfile:1
# Microsoft 公式の Java 開発用イメージ (JDK 21 / Debian 13 trixie)。
#
# タグとダイジェストの両方で固定している。タグだけだと同じ名前のまま中身が
# 差し替わり、昨日通ったビルドが今日は別物になるため。更新は Dependabot
# (.github/dependabot.yml の docker) が PR で提案する。
# JDK 25 へ上げない理由は docs/toolchain.md の「JDK」を参照。
FROM mcr.microsoft.com/devcontainers/java:3.1.10-21-trixie@sha256:3e2d83a877f352ba1a70f2af49d81c903a48ee0cd0aeacc94e13acac6009bf94

# 基本ツール (git / openssh-client / curl / jq / less / nano / make / unzip /
# bash-completion) と Live Share が要求するネイティブライブラリ (libssl3t64 /
# libkrb5-3 / libgssapi-krb5-2 / zlib1g / libicu76 / libstdc++6) はベースイメージに
# 含まれていることを確認済みなので、追加するのは GitHub CLI だけ。
#
# gh は GitHub 公式の apt リポジトリから入れる (Debian 版は更新が遅い)。
# apt はこの鍵で署名されたリポジトリしか受け付けない。鍵ファイルはリポジトリに
# 含めてあり (取得元: https://cli.github.com/packages/githubcli-archive-keyring.gpg)、
# CI が .devcontainer/apt/SHA256SUMS と SHA-256 を照合する。
COPY --chmod=644 apt/githubcli-archive-keyring.gpg /usr/share/keyrings/githubcli-archive-keyring.gpg
RUN echo "deb [arch=$(dpkg --print-architecture) signed-by=/usr/share/keyrings/githubcli-archive-keyring.gpg] https://cli.github.com/packages stable main" \
        > /etc/apt/sources.list.d/github-cli.list \
    && apt-get update \
    && apt-get install -y --no-install-recommends gh \
    && apt-get clean \
    && rm -rf /var/lib/apt/lists/*

# Git のシステム設定。このイメージの git (/usr/local/bin/git) も /etc/gitconfig を読む。
COPY --chmod=644 shell/gitconfig /etc/gitconfig
COPY --chmod=644 shell/bashrc /etc/devcontainer/bashrc
# github.com のホスト鍵。初回接続の確認を省き、別の鍵を黙って受け入れない。
# ほかのホストの鍵はユーザーの ~/.ssh/known_hosts に入る。
COPY --chmod=644 ssh/ssh_known_hosts /etc/ssh/ssh_known_hosts

# /commandhistory はシェル履歴用の名前付きボリュームのマウント先。新しい名前付き
# ボリュームはこのディレクトリのモードを引き継ぐ。Dev Containers はホストに合わせて
# vscode ユーザーの UID を変えることがあり、そのとき所有者が付け替わるのはホーム
# ディレクトリだけなので、/tmp と同じく誰でも書けてスティッキービット付きにしておく。
# gitconfig-ssh は /etc/gitconfig から「github.com の SSH を HTTPS に読み替える」設定だけを
# 除いたもの。GIT_CONFIG_SYSTEM で指すと、コンテナ内でも SSH のまま使える。
# COPY --chmod は作成したディレクトリにも同じモードを付けるので chmod で戻す。
RUN install -d -m 1777 /commandhistory \
    && chmod 755 /etc/devcontainer \
    && printf '\n# Dev Container shell additions (history volume, git aliases).\n[ -r /etc/devcontainer/bashrc ] && . /etc/devcontainer/bashrc\n' >> /home/vscode/.bashrc \
    && cp /etc/gitconfig /etc/devcontainer/gitconfig-ssh \
    && git config --file /etc/devcontainer/gitconfig-ssh --remove-section url.https://github.com/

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
