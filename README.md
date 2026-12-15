# PrismMusic (iOS 5.0+ 32-bit Spotify 风格轻量音乐播放器)

专为 **iPhone 4 / 4S / iPod touch 4 / iPod touch 5 / iPhone 5** 等 32 位老设备（iOS 5.0 ~ iOS 10.3.4）打造的原生 Objective-C 音乐客户端。

## 核心特性

- **Spotify 深色设计语言**：主页时间问候 + 封面氛围渐变 + 双列快捷卡片 + 底部常驻迷你播放条 + 全屏动态封面取色播放器 + 底部折叠歌词卡片。
- **老设备与小电池深度优化**：
  - 专为 **320×480 (3.5 寸)** 与 **320×568 (4.0 寸)** 动态适配，单手无遮挡操作。
  - **16×16 位图主色提取**：A4/A5 处理器耗时 `< 2ms`，自动约束亮度确保文字高对比度。
  - **2Hz 省电定时器**：锁屏或进入后台立即停止 UI 定时器零唤醒；支持后台音频与锁屏控制 (`MPNowPlayingInfoCenter`)。
  - **内存防杀 (Jetsam 防护)**：列表封面后台线程降采样 + 有界 `NSCache`，收到内存警告自动释放图片缓存；MP3 离线缓存采用流式写入磁盘，仅占极少内存。
  - **强制 HTTP 模式**：默认将 `https://` 转为 `http://`，绕过 iOS 5/6 缺失 TLS 1.2/1.3 根证书的问题并降低 CPU 加密开销。
- **多源聚合 + 主播放 API 自动桥接（中国大陆直连友好）**：
  - **主播放桥接**：内置 `http://kuwo.bfmzdx.cn` 酷我接口（支持设置页自定义地址与 128k/320k 码率），从网易云、酷狗、iTunes 发现的歌曲会自动按歌名+歌手评分桥接到主接口播放。
  - **全维度搜索**：支持切换 **单曲 / 歌手 / 专辑**，并在 **酷我 / 网易云 / 酷狗 / iTunes (中国区)** 之间一键切换。
  - **双语同步歌词**：默认优先使用网易云原生双语歌词 (`lrc` + `tlyric`)，支持译文开关与点击歌词跳转进度，并支持酷我/酷狗兜底及离线缓存。
  - **歌手作品主页 & 专辑页**：查看歌手热门单曲与专辑列表，点击一键播放全部。
  - **离线缓存**：支持缓存 MP3 音频、双语歌词和封面至本地，离线零流量播放。

## 一键挂载 GitHub 自动生成 IPA

1. 在 GitHub 上新建一个仓库（例如 `PrismMusic-iOS5`）。
2. 将本项目解压后的全部文件上传/推送到仓库的 `main` 分支：
   ```bash
   git init
   git add .
   git commit -m "Initial PrismMusic iOS 5+ project"
   git branch -M main
   git remote add origin https://github.com/<你的用户名>/PrismMusic-iOS5.git
   git push -u origin main
   ```
3. 打开仓库顶部的 **Actions** 页面，等待 `Build iOS 5+ (armv7) IPA` 运行完成（约 1~2 分钟，使用免费 `ubuntu-latest` 环境自动拉取 Theos + armv7 工具链 + iOS 9.3 SDK 编译并 `ldid -S` 伪签名）。
4. 点击构建记录底部的 **Artifacts -> PrismMusic-iOS5-armv7-IPA** 下载编译好的 `.ipa` 文件。
5. （可选）推送 tag（如 `git tag v1.0.0 && git push --tags`）会自动在 **Releases** 页面发布 IPA。

## 越狱设备安装说明（AppSync）

1. 在老设备的 Cydia 中安装 **AppSync Unified**（Karen's Repo 或对应 iOS 5/6 的 AppSync 补丁）。
2. 使用 **爱思助手 / 3uTools / Filza / iFile / `appinst`** 将 `PrismMusic-iOS5-armv7.ipa` 直接安装到设备即可运行。
