#!/bin/bash
set -e

clear
echo "======================================================"
echo "    TuneDrop v3.0.0 — macOS 首次启动一键修复工具"
echo "======================================================"
echo ""

APP_PATH="/Applications/TuneDrop.app"

if [ ! -d "$APP_PATH" ]; then
  if [ -d "$HOME/Applications/TuneDrop.app" ]; then
    APP_PATH="$HOME/Applications/TuneDrop.app"
  else
    echo "⚠️  未在「应用程序 (Applications)」文件夹中找到 TuneDrop.app！"
    echo ""
    echo "请先完成第 1 步："
    echo "  1. 双击打开 TuneDrop-3.0.0-Universal.dmg"
    echo "  2. 将 TuneDrop 图标拖到右侧 Applications（应用程序）文件夹中"
    echo "  3. 拖动完成后，再次运行本修复脚本即可。"
    echo ""
    read -n 1 -s -r -p "按任意键关闭窗口..."
    exit 1
  fi
fi

echo "正在为 $APP_PATH 解除网盘下载隔离属性（Gatekeeper Quarantine）..."
if xattr -cr "$APP_PATH" 2>/dev/null; then
  echo "✅ 隔离属性已成功清除！"
else
  echo "需要输入一次电脑开机密码以完成授权（输入时屏幕不会显示字符，输完回车即可）："
  sudo xattr -cr "$APP_PATH"
  echo "✅ 隔离属性已成功清除！"
fi

# Ensure bundled engines remain executable
if [ -d "$APP_PATH/Contents/Resources/bin" ]; then
  chmod +x "$APP_PATH/Contents/Resources/bin/"* 2>/dev/null || true
  chmod +x "$APP_PATH/Contents/Resources/bin/yt-dlp-dir/yt-dlp_macos" 2>/dev/null || true
fi

echo ""
echo "🎵 正在为你启动 TuneDrop..."
open "$APP_PATH"
sleep 1
echo ""
echo "🎉 修复完成！以后直接从「应用程序」或程序坞点击 TuneDrop 图标即可打开。"
echo ""
read -n 1 -s -r -p "按任意键关闭窗口..."
