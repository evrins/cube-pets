# 方块宠物 · CubePets

[English](README.en.md) | 简体中文

一只住在 macOS 桌面上的 3D 方块宠物。使用 **Kenney Cube Pets 3.0** 的全部 45 个模型，原生 AppKit + SceneKit 渲染，透明无边框悬浮窗，不占 Dock，只在菜单栏留一个小图标。

![方块宠物：宠物选择器、桌面宠物与菜单栏菜单](docs/hero.png)

## 快速开始

从 [Releases](https://github.com/evrins/cube-pets/releases/latest) 下载最新版安装包（当前为 v1.2.0）：

```bash
curl -L -O https://github.com/evrins/cube-pets/releases/download/v1.2.0/CubePets-1.2.0.dmg
open CubePets-1.2.0.dmg
```

打开 DMG 后把 `CubePets.app` 拖进「应用程序」。

要求 macOS 14+、Apple Silicon。App 为 ad-hoc 签名，首次启动若被 Gatekeeper 拦截，请右键 `CubePets.app` 选择「打开」，或在「系统设置 → 隐私与安全性」里点「仍要打开」。首次启动会出现在鼠标所在屏幕的右下角，菜单栏会出现一个方块小脸图标。

也可以直接从源码运行：

```bash
swift run
```

## 能做什么

| 操作 | 效果 |
| --- | --- |
| 单击宠物 | 摸摸头：开心蹦跳、冒爱心、说句话，心情 +9 |
| 双击宠物 | 陪它玩：小球弹跳、宠物跟着蹦、冒星星，心情 +14、精力 −7 |
| 拖动宠物 | 拎起来（小腿晃悠），可拖到任意屏幕，松手后落到所在屏幕底部并回弹一下 |
| 右键宠物 | 弹出与菜单栏一致的功能菜单 |
| 菜单栏图标 | 状态面板、摸摸头、喂食、陪它玩、哄睡/叫醒、更换宠物、回到桌面底部、大小（小/中/大）、始终置顶、全屏应用中隐藏、隐藏/显示、退出 |

宠物自己也会生活：

- **待机 / 散步 / 打盹**：空闲时随机在屏幕底部左右散步、东张西望，眼睛跟着鼠标，偶尔眨眼、说句话；相邻的多个屏幕之间也会自己走过去（走到较低的屏幕会掉下去，再走回去会迈上来）。
- **喂食**：出现一只装着方块粮的红色小碗，宠物低头咀嚼，饱食 +32。
- **精力与睡觉**：精力太低会自己睡着，冒 `Zzz`，睡饱后醒来；也可以手动哄睡或叫醒。
- **状态会变化**：心情、饱食、精力随时间缓慢变化，并在菜单面板里用三条状态条显示；关掉 App 期间宠物会休息，但会稍微饿一点。
- **会记住你**：宠物种类、三项状态、位置、大小、置顶设置保存在 `UserDefaults`，下次打开接着陪。
- **气泡贴着宠物**：气泡按当前模型的实际最高点定位，并跟随跳跃/换宠/大小变化移动，不会悬在窗口顶部。
- **45 位小伙伴**：在「更换宠物…」里按中文名、英文名或拼音搜索，点一下立即换装。每只宠物都有独立渲染，腿、尾巴、翅膀、眼睛都是独立部件。
- **多语言**：界面、菜单、宠物说话与命令行帮助支持简体中文 / English，默认跟随系统语言，可在菜单「语言」里切换。

| 摸摸头 | 喂食 |
| --- | --- |
| ![摸摸头](docs/pet-happy.png) | ![喂食](docs/pet-feed.png) |

| 陪它玩 | 睡觉 |
| --- | --- |
| ![陪它玩](docs/pet-play.png) | ![睡觉](docs/pet-sleep.png) |

![更换宠物](docs/picker.png)

## 构建

要求：macOS 14+、Xcode 15+（Swift 5.10+）。无第三方依赖。

```bash
# 调试运行
swift run

# 运行 21 个行为/资源/本地化单元测试
swift test

# 生成 dist/CubePets.app（release、拷贝资源、ad-hoc 签名）
./scripts/build_app.sh release

# 生成 dist/CubePets-<版本>.dmg 安装包（内部先执行 build_app.sh release）
mise run dmg

# 重新渲染应用图标（SceneKit 离屏渲染 -> AppIcon.icns）
./scripts/make_icon.sh
```

开发用命令行参数：

```bash
CubePets --render-icon out.png            # 1024×1024 应用图标
CubePets --render-snapshots out-dir       # 各状态与多只宠物的透明底截图
CubePets --help
```

`docs/states/` 里是用 `--render-snapshots` 生成的示例输出。

## 实现说明

```
Sources/
  PetCore/                 纯逻辑，可单测
    PetCatalog.swift       45 只宠物的中文名、英文名、拼音与资源定位
    PetBrain.swift         行为状态机（待机/散步/睡觉/开心/进食/玩耍/拖拽/下落）+ 数值衰减
    ScreenLayout.swift     多屏幕几何：相邻屏幕链、散步边界、跨屏落点
    Localization.swift     中/英文文案表、语言偏好与系统语言解析
    Resources/             45 个 OBJ + MTL、共享贴图、45 张预览图、Kenney 许可
  CubePets/                桌面端
    Rendering/OBJLoader.swift   解析 OBJ 的 g 分组，把每组合并为独立 SCNGeometry
    Rendering/PetScene.swift    相机、灯光、阴影、食盆、小球与全程序化动画
    PetWindowController.swift   透明悬浮窗、拖拽/下落物理、鼠标交互、状态持久化
    UI/Overlay.swift            气泡、爱心/星星/zzz 粒子
    UI/StatusMenuController.swift 菜单栏图标、状态面板与菜单
    UI/PetPickerView.swift      SwiftUI 宠物选择器（按预览图取色做糖果色积木卡片）
    main.swift / AppDelegate.swift 入口、离屏渲染与 App 生命周期
Tests/PetCoreTests/         21 个 XCTest 用例
Resources/Info.plist        LSUIElement（无 Dock 图标）、App 图标配置
scripts/                    构建与图标脚本
```

几个实现取舍：

- **用 OBJ 而不是 GLB**：Kenney 的 OBJ 保留了 `g` 分组（`body`、`tail`、`eyes`、`eyes-closed`、`pupil-*`、`leg-*`、`wing-*`），因此可以按部件做眨眼、迈腿、摇尾巴、扇翅膀等程序化动画；GLB 在本项目里没有额外收益。OBJ 解析器是项目内一个无依赖的小文件，直接构建 `SCNGeometry`，并修正了 OBJ（左下原点）到 SceneKit 纹理坐标的 V 轴翻转。
- **透明窗口**：`NSWindow` 无边框、`isOpaque = false`、背景透明，`SCNView` 同样透明；阴影用径向渐变贴图做软阴影，避免实时阴影在透明背景上的合成问题。
- **进食/玩耍时微调相机**：稍微下移视线目标，让食盆和小球始终完整落在透明窗口内；脚底仍对齐窗口底部的地面线。
- **无 Dock 图标**：`LSUIElement = true` + `NSApp.setActivationPolicy(.accessory)`；宠物选择器打开时才临时激活 App。
- **自绘状态栏图标、气泡与粒子**：不依赖额外图片资源；宠物缩略图与模型全部来自 Kenney 素材包。

## 素材与许可

- 模型与预览图：**Kenney — Cube Pets 3.0**（<https://kenney.nl/assets/cube-pets>），许可 **CC0 1.0**，可个人/教育/商业使用；许可全文见 `Sources/PetCore/Resources/Kenney-License.txt` 与原始目录 `kenney_cube-pets_3.0/License.txt`。原始素材包未被修改。
- 感谢原作者 **Kenney**（<https://kenney.nl>）免费分享这套 Cube Pets 素材，本项目仅在其基础上做了桌面化与动画实现。
- 使用到的素材：`Models/OBJ format/` 下全部 45 个 `.obj`、`.mtl` 与 `Textures/colormap.png`，以及 `Previews/` 下 45 张预览图（已复制进 `Sources/PetCore/Resources/`，打包时随 App 一起分发）。
- App 图标由本项目用 SceneKit 实时渲染 `animal-cat.obj` 生成。
