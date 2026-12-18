#!/bin/bash
#
# TacviewFix launcher (macOS).
# Runs the user's Tacview 64-bit with Whisky's Wine 11.23 in a separate prefix,
# avoiding CrossOver 26.3's winemac WGL_CONTEXT_OPENGL_NO_ERROR_ARB bug.
#
# Usage:
#   double-click -> choose an .acmi file
#   or: ./Tacview.command "/path/to/file.acmi"
#
# Installed by install.command into ~/Library/Application Support/TacviewFix.
#
set -u

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
INSTALL_DIR="${TACVIEW_FIX_HOME:-$HOME/Library/Application Support/TacviewFix}"
ENGINE_DIR="$INSTALL_DIR/Wine"
PREFIX="$INSTALL_DIR/prefix"
CONFIG_FILE="$INSTALL_DIR/tacview-path.txt"

# If this launcher is somehow run from inside a portable copy that carries its
# own Wine/ and Tacview/ folders next to it, use those instead.
if [ -d "$SCRIPT_DIR/Wine" ] && [ -d "$SCRIPT_DIR/Tacview" ] && [ -d "$SCRIPT_DIR/prefix" ]; then
  INSTALL_DIR="$SCRIPT_DIR"
  ENGINE_DIR="$SCRIPT_DIR/Wine"
  PREFIX="$SCRIPT_DIR/prefix"
  TACVIEW_DIR="$SCRIPT_DIR/Tacview"
else
  TACVIEW_DIR=""
  if [ -f "$CONFIG_FILE" ]; then
    TACVIEW_DIR="$(/usr/bin/head -n 1 "$CONFIG_FILE" 2>/dev/null || true)"
  fi
fi

if [ ! -x "$ENGINE_DIR/bin/wine" ]; then
  echo "还没有安装 TacviewFix 的 Wine 引擎：$ENGINE_DIR" >&2
  echo "请先双击同目录的 install.command 完成一次安装。" >&2
  exit 1
fi
if [ -z "${TACVIEW_DIR:-}" ] || [ ! -f "$TACVIEW_DIR/Tacview64.exe" ]; then
  echo "找不到已配置的 Tacview64.exe。" >&2
  echo "请重新运行 install.command；必要时加 --tacview \"/path/to/Tacview\"。" >&2
  exit 1
fi
if [ ! -f "$PREFIX/system.reg" ]; then
  # wineboot may still be flushing the registry right after install.command ends.
  echo "等待 Wine 前缀初始化完成…"
  for _i in $(seq 1 30); do
    [ -f "$PREFIX/system.reg" ] && break
    sleep 1
  done
fi
if [ ! -f "$PREFIX/system.reg" ]; then
  echo "Wine 前缀尚未初始化：$PREFIX" >&2
  echo "请先双击 install.command 完成安装（或重新运行它）。" >&2
  exit 1
fi

# AirDrop / browser quarantines are inherited by extracted files; macOS kills
# quarantined, unsigned Wine binaries. Clear the flag on the directories we use.
/usr/bin/xattr -dr com.apple.quarantine "$ENGINE_DIR" 2>/dev/null || true
/usr/bin/xattr -dr com.apple.quarantine "$TACVIEW_DIR" 2>/dev/null || true

if [ "$(uname -m)" = "arm64" ]; then
  if ! /usr/bin/arch -x86_64 /usr/bin/true >/dev/null 2>&1; then
    echo "这台 Mac 还没装 Rosetta 2。请在“终端”执行下面一行后再试：" >&2
    echo "  softwareupdate --install-rosetta --agree-to-license" >&2
    exit 1
  fi
fi

if [ $# -ge 1 ]; then
  FILE="$1"
else
  FILE=$(/usr/bin/osascript -e 'POSIX path of (choose file with prompt "选择 Tacview ACMI 文件" default location (path to desktop))' 2>/dev/null)
  if [ -z "${FILE:-}" ]; then
    echo "没有选择文件。"
    exit 0
  fi
fi

if [ ! -f "$FILE" ]; then
  echo "文件不存在：$FILE" >&2
  exit 1
fi
if /usr/bin/file -b "$FILE" | grep -q 'MacOS Alias file'; then
  echo "这是 macOS 的“替身”(alias)，不是 ACMI 文件：$FILE" >&2
  echo "请在访达里到废纸篓把原文件拖回桌面后再试。" >&2
  exit 1
fi

to_win_path() { printf 'Z:%s' "$1" | sed 's#/#\\#g'; }
WIN_EXE="$(to_win_path "$TACVIEW_DIR/Tacview64.exe")"
WIN_FILE="$(to_win_path "$FILE")"

echo "正在启动 Tacview…（安装后的第一次可能需要 30–60 秒，请稍候）"
export WINEPREFIX="$PREFIX"
export WINEDEBUG="${WINEDEBUG:--all}"
cd "$TACVIEW_DIR" || exit 1
exec "$ENGINE_DIR/bin/wine" "$WIN_EXE" -steam:true "$WIN_FILE"
