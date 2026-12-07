#!/bin/sh
# Dashu Web 终端安装入口（公开 Release，无需 GitHub 认证）
set -eu

REPO="dinner3000/dashu-installer"
DEFAULT_TARGET_DIR="${HOME}/AshareDashu-web"
WEB_DEFAULT_VERSION="web-v0.2.3"

log() { printf '[installer-web] %s\n' "$1" >&2; }
fail() { printf '错误 [%s]: %s\n' "$1" "$2" >&2; exit 1; }

require_cmd() {
  command -v "$1" >/dev/null 2>&1 || fail "CMD_MISSING" "未检测到 $1"
}

sha256_file() {
  python3 - "$1" <<'PY'
import hashlib, sys
h = hashlib.sha256()
with open(sys.argv[1], "rb") as f:
    for chunk in iter(lambda: f.read(1024 * 1024), b""):
        h.update(chunk)
print(h.hexdigest())
PY
}

main() {
  TARGET_DIR="$DEFAULT_TARGET_DIR"
  VERSION="$WEB_DEFAULT_VERSION"
  BUNDLE_FILE=""
  CLI_VERSION=""
  CLI_BUNDLE=""
  INNER_SKIP_DATA=0
  INNER_RAW_MODE=""
  INNER_RAW_TAG=""
  INNER_ARCHIVE=""
  INNER_ENV=""

  n=$#
  while [ $n -gt 0 ]; do
    arg="$1"; shift; n=$((n - 1))
    case "$arg" in
      --dir) [ $n -gt 0 ] || fail "ARG_MISSING" "--dir 缺少参数"; TARGET_DIR="$1"; shift; n=$((n - 1)) ;;
      --dir=*) TARGET_DIR="${arg#*=}" ;;
      --version) [ $n -gt 0 ] || fail "ARG_MISSING" "--version 缺少参数"; VERSION="$1"; shift; n=$((n - 1)) ;;
      --version=*) VERSION="${arg#*=}" ;;
      --bundle) [ $n -gt 0 ] || fail "ARG_MISSING" "--bundle 缺少参数"; BUNDLE_FILE="$1"; shift; n=$((n - 1)) ;;
      --bundle=*) BUNDLE_FILE="${arg#*=}" ;;
      --cli-version) [ $n -gt 0 ] || fail "ARG_MISSING" "--cli-version 缺少参数"; CLI_VERSION="$1"; shift; n=$((n - 1)) ;;
      --cli-version=*) CLI_VERSION="${arg#*=}" ;;
      --cli-bundle) [ $n -gt 0 ] || fail "ARG_MISSING" "--cli-bundle 缺少参数"; CLI_BUNDLE="$1"; shift; n=$((n - 1)) ;;
      --cli-bundle=*) CLI_BUNDLE="${arg#*=}" ;;
      --skip-data) INNER_SKIP_DATA=1 ;;
      --skip-raw-update) INNER_RAW_MODE="--skip-raw-update" ;;
      --update-raw) INNER_RAW_MODE="--update-raw" ;;
      --raw-tag) [ $n -gt 0 ] || fail "ARG_MISSING" "--raw-tag 缺少参数"; INNER_RAW_TAG="$1"; shift; n=$((n - 1)) ;;
      --raw-tag=*) INNER_RAW_TAG="${arg#*=}" ;;
      --archive) [ $n -gt 0 ] || fail "ARG_MISSING" "--archive 缺少参数"; INNER_ARCHIVE="$1"; shift; n=$((n - 1)) ;;
      --archive=*) INNER_ARCHIVE="${arg#*=}" ;;
      --env) [ $n -gt 0 ] || fail "ARG_MISSING" "--env 缺少参数"; INNER_ENV="$1"; shift; n=$((n - 1)) ;;
      --env=*) INNER_ENV="${arg#*=}" ;;
      --non-interactive) ;;
      *) fail "ARG_UNSUPPORTED" "未知参数: $arg" ;;
    esac
  done

  require_cmd python3
  require_cmd tar
  [ -n "$BUNDLE_FILE" ] || require_cmd curl
  [ "$(uname -s)" = "Linux" ] || [ "$(uname -s)" = "Darwin" ] || fail "PLATFORM_UNSUPPORTED" "仅支持 Linux/macOS"

  if [ -n "$BUNDLE_FILE" ]; then
    [ -f "$BUNDLE_FILE" ] || fail "BUNDLE_NOT_FOUND" "Web 包不存在: $BUNDLE_FILE"
  fi
  if [ -n "$CLI_BUNDLE" ]; then
    [ -f "$CLI_BUNDLE" ] || fail "CLI_BUNDLE_NOT_FOUND" "CLI 包不存在: $CLI_BUNDLE"
  fi

  TMP_DIR="$(mktemp -d 2>/dev/null || mktemp -d -t 'dashu-web')"
  trap 'rm -rf "$TMP_DIR"' EXIT INT TERM

  if [ -n "$BUNDLE_FILE" ]; then
    WEB_ARCHIVE="$BUNDLE_FILE"
  else
    case "$VERSION" in web-*) ;; *) VERSION="web-${VERSION}" ;; esac
    WEB_ASSET="dashu-web-${VERSION#web-}.tar.gz"
    WEB_URL="https://github.com/${REPO}/releases/download/${VERSION}/${WEB_ASSET}"
    WEB_ARCHIVE="$TMP_DIR/$WEB_ASSET"
    log "下载 Web 包 ${VERSION}…"
    curl -fL "$WEB_URL" -o "$WEB_ARCHIVE" || fail "DOWNLOAD_FAILED" "下载 Web 包失败"
  fi

  mkdir -p "$TMP_DIR/web"
  tar -xzf "$WEB_ARCHIVE" -C "$TMP_DIR/web" || fail "EXTRACT_FAILED" "Web 包解压失败"
  META="$TMP_DIR/web/web-release.json"
  [ -f "$META" ] || fail "BUNDLE_CORRUPTED" "缺少 web-release.json"

  MANIFEST_CLI_VERSION=$(python3 -c 'import json,sys; print(json.load(open(sys.argv[1]))["cli_version"])' "$META")
  MANIFEST_CLI_ASSET=$(python3 -c 'import json,sys; print(json.load(open(sys.argv[1]))["cli_asset"])' "$META")
  MANIFEST_CLI_SHA=$(python3 -c 'import json,sys; print(json.load(open(sys.argv[1]))["cli_sha256"])' "$META")
  [ -n "$CLI_VERSION" ] || CLI_VERSION="$MANIFEST_CLI_VERSION"

  if [ -n "$CLI_BUNDLE" ]; then
    CLI_ARCHIVE="$CLI_BUNDLE"
  else
    CLI_URL="https://github.com/${REPO}/releases/download/${CLI_VERSION}/${MANIFEST_CLI_ASSET}"
    CLI_ARCHIVE="$TMP_DIR/$MANIFEST_CLI_ASSET"
    log "下载固定 CLI 运行时 ${CLI_VERSION}…"
    curl -fL "$CLI_URL" -o "$CLI_ARCHIVE" || fail "CLI_DOWNLOAD_FAILED" "下载 CLI 包失败"
  fi
  ACTUAL=$(sha256_file "$CLI_ARCHIVE")
  [ "$ACTUAL" = "$MANIFEST_CLI_SHA" ] || fail "CLI_SHA_MISMATCH" "CLI 包 SHA256 不匹配"

  mkdir -p "$TARGET_DIR"
  log "解压 CLI 运行时…"
  tar -xzf "$CLI_ARCHIVE" -C "$TARGET_DIR"
  log "解压 Web 包…"
  tar -xzf "$WEB_ARCHIVE" -C "$TARGET_DIR"

  INNER="$TARGET_DIR/DashuWeb/deploy/install-web.sh"
  [ -f "$INNER" ] || fail "BUNDLE_CORRUPTED" "缺少 $INNER"
  chmod +x "$INNER" 2>/dev/null || true
  set --
  [ "$INNER_SKIP_DATA" -eq 1 ] && set -- "$@" --skip-data
  [ -n "$INNER_RAW_MODE" ] && set -- "$@" "$INNER_RAW_MODE"
  [ -n "$INNER_RAW_TAG" ] && set -- "$@" --raw-tag "$INNER_RAW_TAG"
  [ -n "$INNER_ARCHIVE" ] && set -- "$@" --archive "$INNER_ARCHIVE"
  [ -n "$INNER_ENV" ] && set -- "$@" --env "$INNER_ENV"

  log "移交内层安装脚本…"
  cd "$TARGET_DIR"
  if (: > /dev/tty) 2>/dev/null; then
    exec "$INNER" "$@" < /dev/tty
  else
    exec "$INNER" "$@"
  fi
}

main "$@"
