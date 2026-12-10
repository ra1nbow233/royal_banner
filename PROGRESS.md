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

## V0.1.1 · Windows 试玩反馈与地图规模

Windows 人工试玩反馈显示原边境地图容纳 200 人时过密。边境试炼保留 36×30 的基础布置和 21 人开场。新增 60×48 河谷哨堡、96×76 双桥石堡和 132×104 山口要塞。实际地图尺寸增加，投影仍为 64×32 像素/格，人物模型和移动速度沿用 V0.1。

容量取有效战术区域每 11 个可通行格支持一人、两格间隔的实际部署位，以及 200 人硬上限中的最小值。有效区域包括驻军庭院、敌军集结地、机动区和后勤预留地。计算结果依次为 28、66、200、200。该系数是当前演练的人群密度预留，可随人工反馈调整。双桥石堡支持 100 人驻防、100 人在外集结；亦可布置 200 人全员可控演练。地形和远景障碍图形按地图生成，复用于镜头运动期间。

`./tools/verify.sh` 全部 43 项通过。覆盖四图满额部署、人数输入与地图独立选择、小地图超额拦截及原 21 人开场、大地图双阵营 100+100 分区、80 格以上寻路、100 人强制通过同一三格宽城门和桥梁、两格到位间距，以及超大型地图 200 人命令完成和全图镜头。全局上限仍由人物登记统一执行。

窄门通行阶段可能发生瞬时重叠。目前双阵营中的敌军用于集结占位。Windows 实机性能及新版人工验收待确认。[试玩说明](docs/PLAYTEST_V0.1.1.md)

Linux Xvfb / Mesa llvmpipe 图形实测。通过 `.tools/godot --path . --audio-driver Dummy --resolution 1366x768 --script res://scripts/tests/visual_map_scale.gd` 运行，并以 1920×1080 重复。大型双阵营开场截图已检查；超大型全图视角测量 200 人移动的 180 帧。1366×768 平均 20.5 FPS、P95 帧时 112.6 ms，1920×1080 平均 20.8 FPS、P95 帧时 71.2 ms；两次采样结束时寻路队列均为零。软件渲染帧率未达 60 FPS 目标，Windows 硬件渲染表现待测。全图使用批量绘制的阵营标记，放大后显示原有人物模型。

V0.1.1 Windows 试玩包对应提交 `c45daf302cef098e3c7d76552f001d1cf2dcb28e`。GitHub Actions 已通过 43 项检查、Windows x64 导出和 PCK 启动验证。[构建记录](https://github.com/ra1nbow233/royal_banner/actions/runs/48280022857) · [试玩包](https://github.com/ra1nbow233/royal_banner/actions/runs/48280022857/artifacts/16270044054) · [构建日志](https://github.com/ra1nbow233/royal_banner/actions/runs/48280022857/artifacts/16272115167)

## V0.1.2 · 林地通行

根据 V0.1.1 Windows 试玩反馈，树木从地面导航障碍中移出，并继续绘制在原位置。单人和群体命令均可指定林内带树的格子。城墙、河水、岩地和仓房保留阻挡，桥梁仍可通过。

Godot 4.6.1 下共 48 项自动检查通过，新增覆盖四图树格通行、既有障碍、穿过连续树格的直行路线，以及 21 人队伍进入树林后分开到位。Windows 复验待确认。[试玩说明](docs/PLAYTEST_V0.1.2.md)

## V0.1.3 · 林地绘制稳定性与 200 人渲染

树木在地图加载时建成静态背景网格，士兵始终绘制于树木之上。近景人物和城防使用共享纹理的保留精灵，沿用原有投影、尺寸与移动速度。城防与人物按脚底位置排序。群体命令仍使用原来的导航和到位间距。

Linux Xvfb/Mesa llvmpipe、1366×768，双桥石堡近景 200 人向树林下令后的 120 帧对照。V0.1.2 平均 6.6 FPS、P95 帧时 196.6 ms；V0.1.3 平均 16.8 FPS、P95 101.5 ms；两次采样均清空寻路队列。复现入口为 `.tools/godot --path . --audio-driver Dummy --resolution 1366x768 --script res://scripts/tests/visual_near.gd`。软件渲染帧率仍低于 60 FPS，Windows 实机需复验。

新增单文件 Windows x64 导出预设和 CI 产物。打包时校验 PE 架构，并抽出内嵌资源包启动验证。Windows 玩家可直接运行 EXE。[试玩说明](docs/PLAYTEST_V0.1.3.md)

V0.1.3 提交 `49284c8` 的 50 项自动检查全部通过，已发布并验证公开 EXE 下载。[CI 构建](https://github.com/ra1nbow233/royal_banner/actions/runs/48464308341) · [Windows EXE](https://github.com/ra1nbow233/royal_banner/releases/download/v0.1.3/RoyalBanner-v0.1.3-Windows-x64.exe)
