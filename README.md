# 王旗归来 | Codex 开发交付包

版本：策划基线 v1.1（云端开发交付修订） · 2026-12-09

《王旗归来》（Return of the Royal Banner）是一款供个人游玩的 Windows 单人 2D 中世纪守城策略游戏。以《要塞围城》的即时指挥体验为参考，采用独立的历史改编剧情与美术资源。

## 阅读顺序

1. [AGENTS.md](AGENTS.md)：开发代理必须遵循的项目规则。
2. [游戏设计总纲](docs/GAME_DESIGN.md)：产品范围、核心循环、正式机制。
3. [战役与剧情](docs/CAMPAIGN.md)：五章二十关、兵力和任务草案。
4. [战斗](docs/COMBAT.md)、[兵种](docs/UNITS.md)、[经济](docs/ECONOMY.md)、[建筑](docs/BUILDINGS.md)：详细机制。
5. [美术规范](docs/ART_DIRECTION.md)、[历史说明](docs/HISTORY.md)：内容制作依据。
6. [工程架构](docs/ARCHITECTURE.md)、[开发路线](docs/ROADMAP.md)、[验收测试](docs/TESTING.md)：实施与交付。
7. [云端构建与试玩交付](docs/CLOUD_DELIVERY.md)：环境、CI、Windows下载与验收。
8. [START_CODEX.md](START_CODEX.md)：首次交给 Codex 的任务指令。

## 状态说明

**正式规则**是已经确定的玩法范围；**初始参数**是策划方提出的首轮测试值，不代表已经平衡。工程结构、关卡兵力、价格、经验阈值等为实施建议，可依据测试有记录地调整。当前阶段及已验证结果见 [PROGRESS.md](PROGRESS.md)。

当前提供 V0.1.3 四种规模的地图与指挥练习，最大支持 200 人。

## 开发与试玩方式
源码由云端 Codex 开发，GitHub 私有仓库作为事实来源。自 V0.1 起，每个里程碑提供 Windows x64 可试玩 ZIP，通过 GitHub Actions 构建；详见 [云端交付规范](docs/CLOUD_DELIVERY.md)。用户无需本地安装 Godot，下载解压后试玩。

## 云端复现

在 Linux x86_64 环境使用 Bash、curl、unzip、zip、file、Python 3 和 coreutils。在允许访问 GitHub 官方发行文件的设置阶段或 CI 执行：

```bash
./tools/setup-godot.sh
./tools/verify.sh
./tools/package-windows.sh
./tools/package-standalone.sh
```

使用 `.tools/godot --path .` 启动开发版。构建 ZIP、单文件 EXE 和验证日志写入 `build/`。Windows 玩家见[试玩说明](docs/PLAYTEST_V0.1.3.md)。
