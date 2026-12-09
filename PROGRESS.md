# 开发进度

## V0.1 · 边境试炼

2026-12-09。完成固定斜俯视地面地图、Camera2D 平移/光标锚定缩放、单选/框选/追加选择、右键移动、共享地面导航、统一人物登记及 200 人硬上限。默认编制为 12 长矛兵、8 弓箭手及独立可控的王子。压力开关补足至 200 人。下阶段为近战、远程、士气、死亡和基本波次，等待本阶段 Windows 试玩确认。

初始参数沿用 64×32 投影格及长矛兵 2.5、弓箭手和步行王子 2.6 格/秒。地面移动固定 30 Hz，每步最多处理 16 个寻路请求。同一单位的新指令替换队列里的旧请求。群体指令分配可达且不同的目的格。地形是可替换的原创功能占位。

## 验证

- Godot 4.6.1.stable.official.14d19694e。官方 Linux 编辑器和同版本 Windows x86_64 release 模板均通过官方 SHA-512 清单校验。环境为 Debian 13 x86_64，3 个逻辑 CPU，Intel Xeon Platinum 8573C。
- `./tools/setup-godot.sh` 安装固定版本。`./tools/verify.sh` 运行 headless 导入、主场景启动及 21 项检查。含混合阵营第 201 人拒绝、释放槽位、南门与桥梁避障、缩放后点选和右键坐标、反向框选、请求预算、覆盖命令、200 人到达互异目的地及压力场景清理。
- `./tools/package-windows.sh` 检查 PE32+ x86-64、PCK、ZIP 完整性，并生成 SHA-256。ZIP 内的 VERSION.txt 绑定实际构建提交，CI 日志 artifact 保留导入、启动、测试与导出记录。
- 使用 Linux Xvfb 与 Mesa llvmpipe 在 1366×768、1920×1080 启动实际图形窗口并检查截图。两种分辨率均可辨认中文说明、人物与压力测试按钮。
- Windows 人工试玩待验收。当前尚未测量真实 Windows 帧率。人物只有地形避障，经过同一窄口时可能重叠。墙层及动态城防随路线图进入 V0.3。

## 下载

首个通过 CI 的版本对应提交 `e3684fda0bfc3d64f47ee9128f84acb91cc33eab`。CI 完成官方依赖校验、21 项自动检查、Windows x64 导出、PCK 启动、ZIP 完整性检查及产物上传。[构建记录](https://github.com/ra1nbow233/royal_banner/actions/runs/48272822421) · [验证和导出日志](https://github.com/ra1nbow233/royal_banner/actions/runs/48272822421/artifacts/16267388175)

用有私有仓库权限的 GitHub 账号下载产物，保留期 30 天。解开 Actions 外层压缩包后，完整解开试玩 ZIP，运行 RoyalBanner.exe。[Windows x64 下载](https://github.com/ra1nbow233/royal_banner/actions/runs/48272822421/artifacts/16268086764) · [试玩清单](docs/PLAYTEST_V0.1.md)
