<div align="center">

<h1>TuneDrop</h1>

<p><strong>高颜值桌面复古黑胶唱片机 &amp; 无损音频剪辑工作台（macOS / Windows 双端）</strong></p>

<p>
  <a href="./README.md">English</a> ·
  <a href="#下载安装">下载 v3.0.0</a> ·
  <a href="#核心功能">核心功能</a> ·
  <a href="#从源码编译">从源码编译</a>
</p>

<p>
  <img src="https://img.shields.io/badge/Version-3.0.0-18181b?style=flat-square" alt="Version 3.0.0" />
  <img src="https://img.shields.io/badge/macOS-M1--M4%20%2B%20Intel%20全通用-18181b?style=flat-square&logo=apple" alt="macOS Universal" />
  <img src="https://img.shields.io/badge/Windows-64位安装版%20%2B%20绿色版-18181b?style=flat-square&logo=windows" alt="Windows 64-bit" />
  <img src="https://img.shields.io/badge/语言-简体中文%20%7C%20English-18181b?style=flat-square" alt="Bilingual" />
  <img src="https://img.shields.io/badge/License-MIT-2bc663?style=flat-square" alt="MIT License" />
</p>

<br />

<img src="./assets/hero-zh.jpg" alt="TuneDrop 桌面黑胶播放器" width="560" />

</div>

---

## 核心功能

- **拟物复古黑胶唱机界面**：
  - 拉丝银浅色 / 曜石黑深色自适应面板，左侧 Technics 风格频闪黑胶唱盘、精细微纹反光、播放时实时旋转真实专辑封面、S 型镀铬金属唱臂随进度同步移动、暖琥珀光唱针，搭配右侧透明烟熏玻璃动态 VU 电平表。
- **离线本地无损音乐库**：
  - 支持点击导入或直接拖入本地 `MP3 / M4A / FLAC / WAV / M4R / AAC / OGG / OPUS` 歌曲或整个文件夹，自动读取内嵌封面，支持列表循环 / 单曲循环 / 随机播放。
- **无边框大字同步歌词 & `.lrc` 导出**：
  - 右侧直接印刷感呈现大字同步歌词，点击任意一句即可拖动唱针精准跳转；支持读取本地 `.lrc` 歌词，并可在下载音频时自动同目录保存 `.lrc`。
- **多源搜歌试听 & 音频剪辑 / iPhone 铃声**：
  - 支持关键词直搜与在线试听（`YouTube / B站 / SoundCloud` 随时切换，无代理自动优先 B 站直连），也支持粘贴/拖入单曲、歌单或批量链接。
  - 可视化双滑块截取副歌、**1.5 秒平滑淡入淡出**，一键导出 **MP3 / M4A / FLAC 无损 / WAV 无损 / iPhone `.m4r` 铃声（自动≤40秒） / MP4**。
- **零环境开箱即用 & 中英双语自动切换**：
  - Releases 预编译安装包已全内置高速版 `yt-dlp`、静态 `FFmpeg` 与 `FFprobe`，无需安装 Python 或 Homebrew。
  - 设置页内置 **一键在线更新引擎**、**浏览器 Cookies 登录态**、自动系统代理检测，以及 **跟随系统 / 简体中文 / English** 实时无缝切换。

---

## 下载安装

前往 **[GitHub Releases](../../releases/latest)** 下载对应系统的免环境成品包：

| 系统 | 架构说明 | 安装包 |
| --- | --- | --- |
| **macOS** (14.0+) | M1–M4 与 Intel 芯片全通用 | `TuneDrop-3.0.0-Universal.dmg` |
| **Windows** (10 / 11) | 64 位标准安装版（推荐） | `TuneDrop-3.0.0-Setup.exe` |
| **Windows** (10 / 11) | 64 位绿色免安装版 | `TuneDrop-3.0.0-Portable.exe` |

> **Mac 首次打开提示「已损坏 / 无法验证开发者」解决方法：**
> 因独立开源软件未购买苹果商业公证签名，从网络下载后会被系统添加隔离标记。拖入「应用程序」文件夹后，打开终端执行一行命令即可：
> ```bash
> xattr -cr /Applications/TuneDrop.app
> ```
> （也可直接下载 Release 里的 `Mac-First-Launch-Fix.command`，右键 → 打开一键修复。）

---

## 从源码编译

### macOS（原生 SwiftUI）
```bash
cd macos
brew install yt-dlp ffmpeg
bash Scripts/build_app.sh --universal --install --dmg
```

### Windows（Electron + React + TypeScript）
```bash
cd windows
npm install
npm run dev      # 本地开发预览
npm run pack:win # 打包 Windows 64位 Setup 与 Portable（支持在 Mac 上直接交叉打包）
```

---

## 致谢与免责声明

- 核心媒体解析与转码依赖开源项目 [yt-dlp](https://github.com/yt-dlp/yt-dlp) 与 [FFmpeg](https://ffmpeg.org/)。
- 本项目仅作为本地桌面音频播放器及个人音视频学习整理、剪辑效率工具提供，请自觉遵守相关版权法律法规与第三方平台服务条款，切勿用于任何侵权或非法用途。
