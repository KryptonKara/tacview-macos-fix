#!/bin/bash
#
# TacviewFix — one-click installer for running Tacview on macOS with Wine 11.23
#
# What it does:
#   1. checks macOS >= 15 and Rosetta 2 (installs Rosetta if missing)
#   2. downloads Whisky's Wine Libraries v4.9.0-beta.1 (Wine 11.23), SHA-256 verified
#      and keeps only its Wine engine in ~/Library/Application Support/TacviewFix
#   3. finds an existing Tacview installation (for example inside a CrossOver bottle)
#   4. creates a separate, fresh Wine prefix for TacviewFix
#   5. installs Tacview.command + a Desktop shortcut and opens the file chooser
#
# It does NOT download or bundle Tacview, CrossOver, Steam, Whisky or any account
# data, and it does NOT touch CrossOver.app, existing bottles or Whisky's libraries.
#
# Why Wine 11.23: Tacview asks WGL for a context with WGL_CONTEXT_OPENGL_NO_ERROR_ARB
# (0x31B3). CrossOver 26.3's winemac.drv rejects that attribute and Tacview ends up
# with a blank window (Wine bug 60492). The Wine 11.23 engine accepts it.
#
# Tested: Apple M5 Pro / macOS 27.2.1 / CrossOver 26.3 / Tacview 1.9.6.200 Demo.
#
set -Eeuo pipefail

SCRIPT_VERSION="0.1.0"
MIN_MACOS_MAJOR=15
ENGINE_TAG="v4.9.0-beta.1"
ENGINE_VERSION="4.9.0"
ENGINE_WINE_VERSION="wine-11.23"
ENGINE_URL="https://github.com/frankea/Whisky/releases/download/${ENGINE_TAG}/Libraries.tar.gz"
ENGINE_SHA256="bf9808ec714ee516a0265dd5cf9f82a39291ca246b331e5ad39022e20c97e4ec"

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
INSTALL_DIR="${TACVIEW_FIX_HOME:-$HOME/Library/Application Support/TacviewFix}"
ENGINE_DIR="$INSTALL_DIR/Wine"
PREFIX="$INSTALL_DIR/prefix"
CONFIG_FILE="$INSTALL_DIR/tacview-path.txt"
CACHE_DIR="${TACVIEW_FIX_CACHE:-$HOME/Library/Caches/TacviewFix}"
LOG_DIR="${TACVIEW_FIX_LOG_DIR:-$HOME/Library/Logs/TacviewFix}"

TACVIEW_ARG=""
ENGINE_LOCAL=""
NO_LAUNCH=0
NO_SHORTCUT=0

usage() {
  cat <<EOF
TacviewFix 安装器 v${SCRIPT_VERSION}

用法：./install.command [选项]

选项：
  --tacview PATH       含 Tacview64.exe 的文件夹（默认自动查找 CrossOver 瓶内的 Tacview）
  --engine-tarball P   使用本地的 Whisky Libraries.tar.gz，不联网下载
  --no-launch          安装后不立即打开文件选择框
  --no-shortcut        不在桌面创建 TacviewFix.command 快捷方式
  -h, --help           显示本帮助

环境变量：
  TACVIEW_FIX_HOME     安装目录（默认 ~/Library/Application Support/TacviewFix）
  TACVIEW_FIX_CACHE    引擎下载缓存（默认 ~/Library/Caches/TacviewFix）
  TACVIEW_FIX_NO_PAUSE=1  出错后不等待回车（脚本/自动化使用）

要求：Apple Silicon Mac、macOS 15 或更新、约 4.5 GB 可用磁盘；
      需要已安装的 Tacview（本仓库不包含 Tacview 本身）。
EOF
}

while [ "$#" -gt 0 ]; do
  case "$1" in
    --tacview)       [ "$#" -ge 2 ] || { usage; exit 64; }; TACVIEW_ARG="$2"; shift 2 ;;
    --engine-tarball)[ "$#" -ge 2 ] || { usage; exit 64; }; ENGINE_LOCAL="$2"; shift 2 ;;
    --no-launch)     NO_LAUNCH=1; shift ;;
    --no-shortcut)   NO_SHORTCUT=1; shift ;;
    -h|--help)       usage; exit 0 ;;
    *) echo "未知选项：$1" >&2; usage >&2; exit 64 ;;
  esac
done

# ---------------------------------------------------------------------------
# Output, logging and bail-out helpers
# ---------------------------------------------------------------------------

mkdir -p "$LOG_DIR"
LOG_FILE="$LOG_DIR/install-$(date +%Y%m%d-%H%M%S).log"
exec > >(tee -a "$LOG_FILE") 2>&1

log()  { printf '\n\033[1;36m==>\033[0m %s\n' "$*"; }
info() { printf '    %s\n' "$*"; }
warn() { printf '\033[1;33mWARN:\033[0m %s\n' "$*" >&2; }

pause_before_exit() {
  if [ -t 0 ] && [ -t 1 ] && [ "${TACVIEW_FIX_NO_PAUSE:-0}" != "1" ] && [ -r /dev/tty ]; then
    printf '\n按回车键关闭窗口...'
    read -r _ </dev/tty || true
  fi
}

fail() {
  printf '\n\033[1;31mERROR:\033[0m %s\n' "$*" >&2
  printf '日志：%s\n' "$LOG_FILE" >&2
  pause_before_exit
  exit 1
}

on_error() {
  local rc=$?
  printf '\n\033[1;31m安装中断\033[0m（第 %s 行，退出码 %s）\n' "${1:-?}" "$rc" >&2
  printf '日志：%s\n' "$LOG_FILE" >&2
  pause_before_exit
  exit "$rc"
}
trap 'on_error "$LINENO"' ERR
trap 'printf "\n已取消。\n"; exit 130' INT TERM

if [ "$(id -u)" -eq 0 ]; then
  echo "请用普通用户身份运行本脚本；脚本在需要时会单独请求管理员密码。"
  exit 1
fi

sha256_of() {
  /usr/bin/shasum -a 256 "$1" | awk '{print $1}' | tr '[:upper:]' '[:lower:]'
}

# GitHub direct first, then the two mirrors that frankea/Whisky documents for
# users in mainland China. SHA-256 is verified no matter which source answers.
download_sources() {
  local url="$1"
  printf '%s\n' "$url" "https://gh-proxy.com/${url}" "https://ghfast.top/${url}"
}

download_verified() {
  # download_verified URL DEST SHA256 LABEL
  local url="$1" dest="$2" expected="$3" label="$4"
  local src part="$dest.part" digest
  mkdir -p "$(dirname "$dest")"

  if [ -f "$dest" ]; then
    digest=$(sha256_of "$dest")
    if [ "$digest" = "$expected" ]; then
      log "$label 已缓存，SHA-256 校验通过"
      return 0
    fi
    warn "缓存文件校验失败，重新下载：$dest"
    rm -f "$dest"
  fi

  while IFS= read -r src; do
    log "下载 $label"
    info "$src"
    rm -f "$part"
    if /usr/bin/curl -fL --retry 3 --retry-delay 2 --connect-timeout 20 \
        --progress-bar --proto '=https' --tlsv1.2 -o "$part" "$src"; then
      digest=$(sha256_of "$part")
      if [ "$digest" = "$expected" ]; then
        mv "$part" "$dest"
        log "$label SHA-256 校验通过"
        return 0
      fi
      warn "SHA-256 不匹配（${digest}），丢弃本次下载"
      rm -f "$part"
    else
      warn "下载失败：$src"
      rm -f "$part"
    fi
  done < <(download_sources "$url")

  fail "无法下载或校验 ${label}。请检查网络，或用 --engine-tarball 指定本地的 Libraries.tar.gz。"
}

# ---------------------------------------------------------------------------
# 1. Preamble checks
# ---------------------------------------------------------------------------

log "TacviewFix 安装器 v${SCRIPT_VERSION}"
info "日志：$LOG_FILE"
info "安装目录：$INSTALL_DIR"

# A zip received via AirDrop / browser carries com.apple.quarantine. If the Wine
# binary is still quarantined, macOS kills it on launch (Killed: 9, exit 137).
/usr/bin/xattr -dr com.apple.quarantine "$SCRIPT_DIR" 2>/dev/null || true
mkdir -p "$INSTALL_DIR"
/usr/bin/xattr -dr com.apple.quarantine "$INSTALL_DIR" 2>/dev/null || true

MACOS_VERSION="$(/usr/bin/sw_vers -productVersion)"
MACOS_MAJOR="${MACOS_VERSION%%.*}"
log "检查 macOS 版本"
info "macOS $MACOS_VERSION / $(uname -m)"
case "$MACOS_MAJOR" in ''|*[!0-9]*) fail "无法识别 macOS 版本：$MACOS_VERSION" ;; esac
if [ "$MACOS_MAJOR" -lt "$MIN_MACOS_MAJOR" ]; then
  fail "这个包里的 Wine 11.23 最低要求 macOS 15.0，当前是 ${MACOS_VERSION}。请先升级 macOS。"
fi

if [ "$(uname -m)" = "arm64" ]; then
  log "检查 Rosetta 2"
  if /usr/bin/arch -x86_64 /usr/bin/true >/dev/null 2>&1; then
    info "Rosetta 2 已安装"
  else
    info "Rosetta 2 未安装，正在安装（可能会请求管理员密码）..."
    if ! /usr/bin/sudo /usr/sbin/softwareupdate --install-rosetta --agree-to-license; then
      fail "Rosetta 2 安装失败。请手动执行：sudo softwareupdate --install-rosetta --agree-to-license"
    fi
    /usr/bin/arch -x86_64 /usr/bin/true >/dev/null 2>&1 || fail "Rosetta 2 安装后仍不可用。"
    info "Rosetta 2 安装成功"
  fi
fi

AVAILABLE_KB="$(df -Pk "$HOME" | awk 'NR==2 {print $4}')"
if [ "${AVAILABLE_KB:-0}" -lt 4500000 ]; then
  fail "磁盘空间不足：需要约 4.5 GB，当前可用约 $((AVAILABLE_KB / 1024)) MB。"
fi

# ---------------------------------------------------------------------------
# 2. Locate Tacview (the user's existing installation; Tacview is not bundled)
# ---------------------------------------------------------------------------

find_tacview_dir() {
  local cand="" exe=""

  if [ -n "$TACVIEW_ARG" ]; then
    cand="$TACVIEW_ARG"
    if [ -f "$cand" ] && [ "$(basename "$cand")" = "Tacview64.exe" ]; then
      cand="$(dirname "$cand")"
    fi
    if [ -f "$cand/Tacview64.exe" ]; then
      (cd "$cand" && pwd)
      return 0
    fi
    return 1
  fi

  # A folder copied next to the installer/launcher, e.g. from another Mac.
  if [ -f "$SCRIPT_DIR/Tacview/Tacview64.exe" ]; then
    (cd "$SCRIPT_DIR/Tacview" && pwd)
    return 0
  fi

  # Any CrossOver bottle that has the Windows Steam edition of Tacview.
  if [ -d "$HOME/Library/Application Support/CrossOver/Bottles" ]; then
    exe="$(/usr/bin/find "$HOME/Library/Application Support/CrossOver/Bottles" \
      -maxdepth 9 -type f -path '*/steamapps/common/Tacview/Tacview64.exe' \
      -print -quit 2>/dev/null || true)"
    if [ -n "$exe" ] && [ -f "$exe" ]; then
      dirname "$exe"
      return 0
    fi
  fi

  for exe in \
    "$HOME/Library/Application Support/Steam/steamapps/common/Tacview/Tacview64.exe" \
    "$HOME/Applications/Tacview/Tacview64.exe"; do
    if [ -f "$exe" ]; then
      dirname "$exe"
      return 0
    fi
  done
  return 1
}

log "查找 Tacview"
if ! TACVIEW_DIR="$(find_tacview_dir)"; then
  fail "找不到 Tacview64.exe。Tacview 是商业软件，本仓库不包含它。

  请先在 Mac 上装好 Tacview（例如通过 CrossOver 瓶内的 Steam，AppID 1174860），
  或把已安装的 Tacview 文件夹放到此脚本旁的 Tacview/ 目录，
  或重新运行并指定路径：
      ./install.command --tacview \"/path/to/Tacview\"

  然后重试。"
fi
info "Tacview：$TACVIEW_DIR"

# ---------------------------------------------------------------------------
# 3. Wine engine (from Whisky's Wine Libraries v4.9.0-beta.1)
# ---------------------------------------------------------------------------

log "检查 Wine 引擎"
CURRENT_WINE=""
if [ -x "$ENGINE_DIR/bin/wine" ] && [ -f "$ENGINE_DIR/share/wine/wine.inf" ]; then
  CURRENT_WINE="$("$ENGINE_DIR/bin/wine" --version 2>/dev/null | head -1 || true)"
fi

if [ "$CURRENT_WINE" = "$ENGINE_WINE_VERSION" ]; then
  log "已安装所需引擎：${ENGINE_WINE_VERSION}，跳过下载"
else
  if [ -n "$CURRENT_WINE" ]; then
    info "当前引擎：${CURRENT_WINE}，将替换为 $ENGINE_WINE_VERSION"
  fi

  if [ -n "$ENGINE_LOCAL" ]; then
    TARBALL="$ENGINE_LOCAL"
    [ -f "$TARBALL" ] || fail "找不到本地引擎压缩包：$TARBALL"
    [ "$(sha256_of "$TARBALL")" = "$ENGINE_SHA256" ] || fail "本地引擎压缩包的 SHA-256 不匹配。"
  else
    TARBALL="$CACHE_DIR/Libraries-${ENGINE_TAG}.tar.gz"
    download_verified "$ENGINE_URL" "$TARBALL" "$ENGINE_SHA256" "Wine Libraries ${ENGINE_TAG}（Wine 11.23）"
  fi

  log "解压并校验 Wine 11.23"
  STAGING="$INSTALL_DIR/.staging-$(date +%Y%m%d-%H%M%S)-$$"
  /bin/rm -rf "$STAGING"
  mkdir -p "$STAGING"
  if ! /usr/bin/tar -xzf "$TARBALL" -C "$STAGING"; then
    /bin/rm -rf "$STAGING"
    fail "解压引擎失败。请确认压缩包完整（SHA-256 已校验）。"
  fi
  if [ ! -x "$STAGING/Libraries/Wine/bin/wine" ]; then
    /bin/rm -rf "$STAGING"
    fail "引擎压缩包里缺少 Libraries/Wine/bin/wine，压缩包结构与预期不符。"
  fi
  STAGED_VERSION="$("$STAGING/Libraries/Wine/bin/wine" --version 2>/dev/null | head -1 || true)"
  if [ "$STAGED_VERSION" != "$ENGINE_WINE_VERSION" ]; then
    info "解压出的 Wine 版本：${STAGED_VERSION:-无法读取}"
    # Don't fail on a cosmetic version string; the SHA-256 already matched.
    warn "Wine 版本字符串不是预期的 ${ENGINE_WINE_VERSION}。"
  fi
  /bin/rm -rf "$ENGINE_DIR"
  mv "$STAGING/Libraries/Wine" "$ENGINE_DIR"
  /bin/rm -rf "$STAGING"
  /usr/bin/xattr -dr com.apple.quarantine "$ENGINE_DIR" 2>/dev/null || true
  info "引擎：$("$ENGINE_DIR/bin/wine" --version | head -1)"
fi

# ---------------------------------------------------------------------------
# 4. Separate Wine prefix for TacviewFix (never reuses CrossOver's Steam bottle)
# ---------------------------------------------------------------------------

if [ -f "$PREFIX/system.reg" ]; then
  log "复用已存在的 TacviewFix 前缀"
  info "$PREFIX"
else
  log "创建独立的 Wine 前缀（首次约 10–30 秒）"
  info "$PREFIX"
  WINEBOOT_LOG="$LOG_DIR/wineboot-$(date +%Y%m%d-%H%M%S).log"
  if WINEPREFIX="$PREFIX" WINEDEBUG=-all "$ENGINE_DIR/bin/wine" wineboot.exe --init >"$WINEBOOT_LOG" 2>&1; then
    # wineboot can return a few seconds before the registry is flushed and the
    # prefix is usable. Wait until system.reg exists, then give it a moment.
    PREFIX_READY=0
    for _i in $(seq 1 60); do
      if [ -f "$PREFIX/system.reg" ]; then PREFIX_READY=1; break; fi
      sleep 1
    done
    if [ "$PREFIX_READY" -ne 1 ]; then
      fail "wineboot 返回成功，但 60 秒内没有生成 $PREFIX/system.reg。请检查 ~/Library/Logs/TacviewFix/wineboot-*.log。"
    fi
    sleep 2
    info "Wine 前缀初始化完成"
  else
    rc=$?
    echo "Wine 初始化失败（退出码 ${rc}）。Wine 输出：$WINEBOOT_LOG" >&2
    tail -n 20 "$WINEBOOT_LOG" >&2 || true
    case "$rc" in
      137) echo "退出码 137 表示 macOS 直接终止了 Wine 进程。通常是隔离属性/安全软件拦截。可尝试：xattr -dr com.apple.quarantine \"$INSTALL_DIR\" \"$SCRIPT_DIR\"" >&2 ;;
      126|127) echo "Wine 可执行文件没能启动：检查解压后的 Wine/bin/wine 是否可执行、macOS 是否为 15.0 以上。" >&2 ;;
    esac
    echo "修复后可重试：rm -rf \"$PREFIX\" && \"$0\"" >&2
    fail "Wine 前缀初始化失败。"
  fi
fi

printf '%s\n' "$TACVIEW_DIR" > "$CONFIG_FILE"

# ---------------------------------------------------------------------------
# 5. Launcher + Desktop shortcut
# ---------------------------------------------------------------------------

if [ ! -f "$SCRIPT_DIR/Tacview.command" ]; then
  fail "找不到启动脚本 $SCRIPT_DIR/Tacview.command。请完整解压 TacviewFix 发布包（不要只取出 install.command）。"
fi
/bin/cp "$SCRIPT_DIR/Tacview.command" "$INSTALL_DIR/Tacview.command"
/bin/chmod 755 "$INSTALL_DIR/Tacview.command"
info "启动脚本：$INSTALL_DIR/Tacview.command"

if [ "$NO_SHORTCUT" -eq 0 ] && [ -d "$HOME/Desktop" ]; then
  SHORTCUT="$HOME/Desktop/TacviewFix.command"
  if [ ! -e "$SHORTCUT" ] && [ ! -L "$SHORTCUT" ]; then
    if ln -s "$INSTALL_DIR/Tacview.command" "$SHORTCUT"; then
      info "桌面快捷方式：$SHORTCUT"
    else
      warn "未能创建桌面快捷方式；可以直接双击 $INSTALL_DIR/Tacview.command"
    fi
  else
    info "桌面已有 TacviewFix.command，保持不动"
  fi
fi

log "安装完成"
info "Wine：$ENGINE_DIR"
info "前缀：$PREFIX"
info "Tacview：$TACVIEW_DIR"
info "以后每次：双击桌面 TacviewFix.command（或 $INSTALL_DIR/Tacview.command）"

if [ "$NO_LAUNCH" -eq 0 ]; then
  info "正在启动 Tacview…（安装后的第一次可能需要 30–60 秒，请稍候）"
  exec "$INSTALL_DIR/Tacview.command"
fi
