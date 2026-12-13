# RmtCameraY · iOS 遥控端

![iOS build](https://github.com/lzzyha/RmtCameraY/actions/workflows/ios.yml/badge.svg)

配合 [CLKCamera](https://github.com/lzzyha/CLKCamera)（Android 相机端）使用的 iPhone 遥控器：发现并配对相机、实时预览、拍照、录像、浏览相册、下载到系统相册。

> English: [README.en.md](README.en.md) · 需求与设计：[需求说明](https://github.com/lzzyha/CLKCamera/blob/main/docs/需求说明.md) / [设计说明](https://github.com/lzzyha/CLKCamera/blob/main/docs/设计说明.md)

## 功能

- **发现**：Bonjour（`_rcam._tcp`）自动发现 + 手动输入 IP + 扫描相机屏幕二维码；二维码里带热点名称密码时，会尝试用 `NEHotspotConfiguration` 自动入网。
- **配对**：6 位配对码换取 token，token 存 Keychain；启动时自动重连上次的设备。
- **预览**：自实现 MJPEG 解析（`multipart/x-mixed-replace`），按帧解码显示，断流有提示。
- **控制**：快门、录像开始/停止、录像计时、电量/剩余空间/帧率状态条。
- **相册**：网格缩略图、分页、下拉刷新、长按删除；详情页支持图片查看、视频本地播放、保存到相册、分享。
- **设置**：照片质量、视频分辨率、预览帧率、是否录音，以及设备信息。

## 环境要求

- macOS + Xcode 15 及以上（SwiftUI，iOS 16+）
- [XcodeGen](https://github.com/yonaskolb/XcodeGen)：`brew install xcodegen`
- 一个可用的 Apple 开发者签名（个人免费账号也能跑 7 天）

## 生成工程与运行

仓库里不放 `.xcodeproj`（避免二进制冲突），用 `project.yml` 生成：

```bash
cd RmtCameraY
xcodegen generate
open RmtCameraY.xcodeproj
```

然后在 Xcode 里：

1. 选中 `RmtCameraY` target → Signing & Capabilities，选择自己的 Team，改一个唯一 Bundle Identifier（默认 `com.lzzyha.rmtcameray`）。
2. 确认 Capability 里带 **Hotspot Configuration**（`RmtCameraY.entitlements` 已声明，免费账号可能无法启用；不能启用时 App 会退化为提示用户手动连 Wi-Fi，功能不受影响）。
3. 真机运行（模拟器无法扫码、也连不上相机热点）。

## 使用

1. iPhone 先连上相机热点（或在同一 Wi-Fi）。
2. 打开 App → 右上角扫码；或从"附近的相机"里点一台，再输入 6 位配对码。
3. 连接后进入三页：取景 / 相册 / 设置。
4. 相册里点开任意文件可"保存到相册"，视频会先缓存到本地再播放。

## 目录

```
RmtCameraY/
├── App/           # 入口与 Tab
├── Net/           # 协议模型、HTTP 客户端、MJPEG 解析、Bonjour、热点加入
├── Store/         # 会话状态、Keychain/设备持久化、下载器、相册写入
└── Views/         # 连接页、取景页、相册、详情、设置、扫码
docs/PROTOCOL.md   # 与 X 端共享的协议
```

## 关于验证

工程在 Windows 上编写，靠 GitHub Actions 的 macOS 机器（`macos-15`，Xcode 16.4）做真实编译：

- `xcodegen generate` + `xcodebuild -destination 'generic/platform=iOS Simulator'`：**BUILD SUCCEEDED，0 error**，只有一条 `appintentsmetadataprocessor` 的无害提示。
- 状态见仓库上方的 iOS build 徽章，workflow 在 `.github/workflows/ios.yml`。
- 协议按 `docs/PROTOCOL.md` 对齐；同一套接口在 X 端用 JVM 单元测试（真实 socket）覆盖了全部端点。

**还没做的**：装到真机/模拟器里跑起来。CI 只编模拟器目标（未签名），所以扫码、连热点、相机取景这些仍需在真机验证；签名与 Team 也要在 Xcode 里配一次。

## 已知限制

- iOS 不允许 App 自己开热点，只能加入相机的热点，或同连路由器。
- `Hotspot Configuration` 能力需要描述文件支持，否则自动入网会失败并提示手动连接。
- 明文 HTTP：`Info.plist` 里开了 `NSAllowsArbitraryLoads` 以便访问局域网 IP，正式上架前应改为 `NSAllowsLocalNetworking` 或改用 HTTPS。
- 视频播放依赖先把文件下载到本地临时目录（不支持边下边播）。
- 未做后台保活：退到后台后预览会停止（iOS 限制）。

## 路线图

- [ ] Android 版遥控端（复用 `docs/PROTOCOL.md`，UI 用 Compose）
- [ ] 边下边播 / 远程流式播放
- [ ] 手势变焦、对焦、曝光
- [ ] 多相机切换与预览画质档位
- [ ] 断线自动重连与错误重试队列

## 许可证

MIT，见 [LICENSE](LICENSE)。