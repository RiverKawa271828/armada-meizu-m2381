# 本机只做静态检查。镜像构建在 GitHub Actions 运行。
default:
    @just --list

check:
    bash tests/check.sh

# 在已推送的当前分支上手动启动候选构建，不发 Release。
candidate:
    gh workflow run build-release.yml --ref "$(git branch --show-current)"
