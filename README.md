# 苍穹突击 · Sky Assault

## V1.9.1 · YouTube Playables 鼠标、触控和传统按键

使用 Godot 4.5.1 制作的第三人称像素空战游戏。网页与 Android 共用战役、飞行物理和 Ply2D 资源。Playables、独立网页与 Android 版均已更新至 V1.9.1。

[网页构建脚本](dev/web17/build.py) · [独立网页版构建](dev/web17/standalone.py) · [操作说明](release/Playables-v1.9.1/试玩与提审.md) · [验收记录](release/Playables-v1.9.1/验收记录.md)

首页点「驾驶员」头像，选择男驾驶员凌风（Gale）或女驾驶员云雀（Lark），再点「选用」。电脑也可按 I 打开，用 ← / → 预览，Enter 确认，Esc 返回。两位驾驶员基础性能相同，等级、经验和天赋各自保存。战役、涂装和改装进度共用。

- 每击落 1 架获得 10 XP。轻松、简单、困难、现实每次通关分别再得 50、60、90、120 XP，首领关通关额外再得 50 XP。失败、重飞和从暂停菜单退出保留本局击落经验。无尽空域按击落计算。自由飞行不计经验。
- 1 级升 2 级需要 120 XP，以后每级多需 40 XP，最高 20 级。1、5、10、15、20 级的称号依次是学员、飞行员、长机、精英和王牌。
- 只有本次出战的驾驶员获得经验。已有存档继续保留进度。新玩家默认选中凌风，两位驾驶员从 1 级开始。

## V1.9.1 飞行操作

不需要先选设备。鼠标、触摸和键盘可以交替使用，操作区会随输入方式切换。点「战役出击」开始。第一次试玩建议选择「轻松」，让追击辅助带机头转向目标，准星变绿后再开火。

| 动作 | 仅用鼠标 | 仅用触屏 | 默认键盘 |
| --- | --- | --- | --- |
| 转弯、俯仰 | 移动空心方向环，回中停止手动操纵。关闭鼠标指向后拖动左侧摇杆 | 拖动左侧摇杆 | A / D、W / S |
| 加力、减速 | 按住屏幕按钮，或上滚、下滚短时调整 | 按住加力、减速 | E / Q |
| 机炮 | 按住左键或点住机炮按钮 | 按住机炮 | J |
| 导弹 | 锁定后按右键或用左键点导弹按钮 | 锁定后点导弹 | K |
| 翻滚规避 | 点翻滚或按鼠标中键 | 点翻滚 | 空格 |
| 追击、换目标 | 点追击、换目标或雷达 | 点追击、换目标或雷达 | T / Tab |
| 仪表、摄影 | 点 HUD 或相机，点画面恢复 | 点 HUD 或相机，点画面或恢复按钮 | H / C |
| 暂停、继续 | 点暂停、继续飞行 | 点暂停、继续飞行 | P / Esc |
| 战斗中重飞 | 暂停后点重新出击 | 暂停后点重新出击 | R |

机炮沿机头方向发射。空心方向环控制飞行，机头准星负责瞄准。方向键位优先，松开后下次移动鼠标再接管。从仪表按钮移回中央可以继续追击。轻松档松杆约 0.8 秒后恢复原有追击，困难档需要主动开启，现实档全程手动驾驶。竖屏在画面下方显示操作区，横屏把按钮放回画面内。触屏可一指转向、另一指开火。

在首页设置或暂停菜单打开「键鼠设置」，选「飞行」或「作战」，点要修改的动作。可直接按实体键，也可翻页点选屏幕按键。重复键位自动互换，P 保留给暂停。点取消或按 Esc 退出录入。支持纵向反转、关闭鼠标指向、互换鼠标左右键、恢复默认和保存自定义键位。关闭指向后无需键盘也能用鼠标拖动摇杆飞行。

## V1.8.2 画面更新

- 1280×720 下，场景和战机的像素网格由 320×180 提高到 640×360。翼展、镜头位置与操作方式保持不变。
- 飞近海岸能看见礁石、浅滩和树冠层次。远山增加受光和雾色变化，重绘晚霞、雪峰和月夜的倒影。
- 机翼蒙皮、座舱、尾喷口和排气焰重新刻画，机身会随天空光色变化。想看清地景，可从首页点「自由飞行」。

## V1.8.1 操作与存档变化

- **追击**　轻松档推杆后松开 0.8 秒，恢复之前的自动追击。主动关闭追击会保持手动。简单档偏离目标后会出现提示，点「追击」或按 T 恢复。困难档需要手动开启追击，现实档全程手动。
- **翻滚**　按空格或点「翻滚」可以摆脱来袭导弹。动作持续 0.9 秒，轻松档前 0.50 秒免伤，其他档前 0.35 秒免伤。按钮下方进度条变为金色代表免伤结束。
- **首页**　点「飞行生涯」查看档案。旁边的快捷入口优先展示可领的每日奖励，其次是可用天赋点，没有奖励和天赋点时打开每日挑战。网页竖屏保存失败时，这个位置优先显示重试按钮。
- **战役**　最后一击即确认通关和奖励，爆炸动画期间可以暂停、回首页或重飞。游戏会在此时发起保存。Playables 需等到云存档已同步再关闭页面。
- **无尽空域**　每波结束和暂停时保存新增的击落、驾驶员经验及生涯数据，离场时只结算余下部分。保留历史总纪录，另存各难度最高击落数。没有难度信息的旧纪录只计入总纪录。

## 飞行生涯

点击首页「飞行生涯」或按 B。← / → 切换页签，天赋页用 ↑ / ↓ 选择分支，Enter 学习，连续按两次 R 免费重置。返回使用 Esc。结算页底部可以直接打开生涯或领取每日奖励。

- **个人档案** 显示两位驾驶员共享的累计击落、总飞行时间、战役胜利、首领战胜利、单局最高击落和战斗架次。飞行时间包含自由飞行，排除暂停和胜利后的展示动画。生涯统计从 V1.8 开始，仅继承旧档中已有依据的成绩。
- **天赋技能** 每位驾驶员在 2 至 19 级每级获得 1 点，旧档按等级补齐。冷却气流每级降低 4% 机炮产热，快速装填每级缩短 0.1 秒导弹装填时间，强化防护每级增加 4 点耐久。每条分支依次消耗 1、2、3 点，20 级自动增加 1 点波间修复。加点与重置在下次战斗生效。
- **勋章墙** 共 8 枚像素勋章。首次击落、累计三星、无伤通关、导弹击落 10 架、机炮击落 50 架、击败两位首领、任一驾驶员达到 5 级、累计击落 100 架各解锁一枚。无伤按整场受击记录计算，修复耐久不会抹去受击。
- **每日挑战** 每天 UTC 00:00（北京时间 08:00）刷新。击落 5 架、通关 1 次及一项轮换任务分别奖励 30、40、60 改装点。任务按结算日统计，无尽空域按每次保存新增进度时的日期计入，可分次领取。未领取的奖励在刷新时失效。刷新依据设备的 UTC 时间，设备时钟异常可能影响日期。
- **存档** 安卓和独立网页版分别使用本机存档。独立网页版默认使用浏览器本地数据库，另在同一来源保存一份带版本号的即时副本，刷新时读取较新的进度。清除站点数据会丢失本机进度。Playables 包使用平台 SDK 读写。写入失败会自动重试两次，仍未保存可点「重试保存」。看到云存档已同步再关闭。读档失败时禁止覆盖旧档，请重新加载。测试套件中的存档只用于联调。

![个人档案](docs/career.png)

![天赋技能](docs/talents.png)

## 从源码运行

使用 Godot 4.5.1 标准版导入 [game/project.godot](game/project.godot)，等资源导入完成，按 F5 即可运行。模型、地形、声音和字体已包含在仓库中。

在 Windows 下构建网页版需要 Python 3.10 或更新版、Node.js 22 和 Godot 4.5.1。以下路径均相对于仓库根目录。可从 [Godot 4.5.1 发行页](https://github.com/godotengine/godot-builds/releases/tag/4.5.1-stable) 获取对应编辑器和导出模板。

| 路径 | 所需内容 |
| --- | --- |
| `tools/godot/` | Windows x64 编辑器压缩包中的两个 exe，包括 `Godot_v4.5.1-stable_win64_console.exe`。在此目录创建空文件 `_sc_` 可使用独立编辑器配置 |
| `tools/web_nothreads_release.zip` | 从同版本导出模板包中提取的 Web 单线程模板，保留 ZIP 格式 |
| `tools/android_release.apk` | 仅构建安卓版本时需要，从同一模板包提取 |

本机工具、签名文件、测试存档、导出包与录屏保存在工作区，Git 仅跟踪源码、项目资源、启动脚本及发布所需的说明和素材。

## 网页视角与构建

在桌面画布上，跟拍距离系数从 1.21 调整到 1.42，沿镜头局部上方向抬升 1.40 个场景单位。视场角仍由油门控制。玩家战机、背景和瞄准标记共用相机变换。非网页版和小屏保留原始构图。缩放、暂停和横竖屏切换不会重置战局。

![同一飞行动作前后对比](docs/web-camera.png)

专用导出预设为Playables，游戏与安卓共享战役和美术，独立接入YouTube SDK。浏览器试玩通过回环地址提供，发布包由平台托管。取得权限前仅在本机与Google官方测试套件验证。

在仓库根目录运行以下 PowerShell 命令。最后一行启动 Playables 本机模拟器，在终端按 Ctrl+C 停止。独立网页版构建完成后可双击 `release/启动网页版.cmd`。

```powershell
& .\tools\godot\Godot_v4.5.1-stable_win64_console.exe --headless --path game --editor --import --quit
python dev/web17/build.py
python dev/web17/standalone.py
python dev/web17/regression.py
node dev/framing17/check.cjs
python dev/framing17/routes.py
python dev/web17/preview.py --open
```

构建会检查固定模板版本的接口、压缩还原、包体和SDK模拟测试。只改网页壳时可使用 `python dev/web17/build.py --reuse`。正式联调使用 `http://127.0.0.1:18763/hosted/`，这个入口从发行ZIP逐文件返回原件。默认根路径加载本机模拟器。旧版本的发行产物和验收数据分别保留。

Playables 构建将压缩后的引擎和场景分别拆成最大 500 KiB 的二进制分片，浏览器并行预加载、按顺序解压。构建会检查分片丢失和截断，校验解压后的引擎和场景与原始导出逐字节相同。独立网页版继续使用原来的两个 gzip 资源。

在已安装 Chrome 且 Node 能解析 `playwright` 模块的环境下，以下脚本逐项启动仅监听回环地址的预览服务，并使用临时浏览器记录。首关从空白存档开始，最终关使用前五关已通关的独立测试进度。截图和带发行包哈希的输入记录保存在 `artifacts/v191/output/playwright/`。

```powershell
foreach ($case in 'mouse','touch','portrait','mouseprobe','touchprobe','portraitprobe','mousekeys','mouseboss','touchboss','portraitboss') {
    node dev/web17/test_inputs.cjs $case
    if ($LASTEXITCODE) { throw "Input test failed for $case" }
}
```

驾驶员与生涯专项回归由 `dev/pilots_test.gd`、`dev/pilot_deck_test.gd`、`dev/career_test.gd` 和 `dev/career_deck_test.gd` 覆盖。使用带显示输出的 Godot 运行 `--path game --resolution 320x144 --audio-driver Dummy --fixed-fps 60 --disable-vsync --script ../dev/pilots_gallery.gd`，可在 `artifacts/v191/` 重现独立存档的两场战役及中英文界面截图。

如需重新测量视角，在项目根目录执行下面的命令。在窗口中渲染，画面取自独立的 1280 × 720 游戏视口。对照图使用本版代码的近景和远景参数。

```powershell
$proof = New-Item -ItemType Directory -Force artifacts/v191/framing
foreach ($name in 'verify','pair171') {
    $log = Join-Path $proof.FullName "$name.log"
    & .\tools\godot\Godot_v4.5.1-stable_win64_console.exe --path game --log-file $log --resolution 320x144 --audio-driver Dummy --disable-vsync --fixed-fps 60 --quit-after 900 --script "../dev/framing17/$name.gd"
}
```

在完成画面对比、战役验证和 SDK 测试后，把本轮包的 SHA-256 及检测结果写入本版验收记录，再运行 `python dev/web17/package.py`。这一步校验两个发行包并单独归档源码和本机模拟器。

构建输出位于 `release/Playables-v1.9.1/` 和 `release/Web-v1.9.1/`。本机模拟器可直接使用 `dev/web17/preview.py`，归档脚本完成后也可双击 `release/Playables-v1.9.1/本机试玩.cmd`。

## V1.9.1 · 安卓和独立网页

安卓与HTML5横屏第三人称像素空战，半拟真街机操作。独立单机项目，使用Godot 4.5.1兼容渲染器。包名 `com.chen.skyassault`，版本号1.9.1，versionCode为17。

安卓安装包由 `build.ps1` 生成在 `release/SkyAssault-v1.9.1.apk`。旧版网页脚本位于 `dev/web16/`，当前开发使用 `dev/web17/`。

首页左上角选择EN或中文。已存在的中文档案保留中文。新安装的安卓包按系统语言选择，独立网页新存档跟随浏览器语言，中文环境默认中文，其余环境默认英文。旧存档保留原选择。英文词典在 `game/ui/english.gd`。连接键盘时，飞行中按C隐藏整套仪表，再按C或H恢复。触屏可点 HUD 切换简洁模式，点相机进入摄影模式，点画面即可恢复。

### 历史版本的构建和验证

- 使用 Godot 4.5.1 单线程模板。导入游戏资源后，按上文「网页视角与构建」运行 `dev/web17/` 下的构建脚本。双击 `release/启动网页版.cmd` 即可在本机回环地址试玩独立网页版。网页与安卓各有独立的本地存档。
- `node dev/web16/test_host.cjs` 验证模拟SDK。运行 `python dev/web16/fixture.py` 可在本地查看独立的测试页面。模拟平台数据与按钮只出现在测试目录。Playables预览包按[官方接入说明](https://developers.google.com/youtube/gaming/playables/reference/getting_started)加载SDK，在平台环境内接收语言、暂停和音频事件，串行写入云存档。数据载入失败后禁止覆盖。临时切换的语言不写入云端。官方环境联调与认证待开通。
- 第5条Shorts基于 `artifacts/v16/qa/sortie1.mp4`，运行 `python dev/shorts16/feature.py` 可重剪，需要FFmpeg、NumPy和本机字体。前4条使用V1.5录屏和 `dev/shorts16/build_shorts.ps1`。不包含上传操作。

## 游戏内容

- 玩家战机沿用原始Stormwing轮廓，Ply2D生成36层机体，机炮吊舱、导弹挂架、空中导弹均独立建模。普通敌机、猎手、护航威胁、寒鸦、赤冕和白鹭号各有分层模型。机库、改装和战斗共用模型与涂装。
- 树林由64个Ply2D树冠变体组成，近景有分簇阔叶树和分层杉树，远处采用分级采样。新增Ply2D云簇，重调山脊、远海、反光和岸线。辅助追击时准星靠近目标后改为上下短线，手动瞄准保持原样。
- 继续提供武器和机甲两类改装，6个模块各5级。首页、机库和结算页都能进入改装。战役结算和无尽击落获得改装点，原有玩家按通关、星级和Boss进度获得一次性补发。
- 机炮、导弹、散热、装甲、加力引擎和波间修复都作用于实际飞行或战斗。购买成功立即保存，写入失败退回余额和等级。装备和涂装独立，开局读取装备数值，重飞可应用新等级。现实档雪岭封锁调整了第2波进场方向，波次和敌机数保持不变。

- 2个大关，每3小关迎战1名Boss。群岛防线包含落霞初阵、雪岭封锁、月下护航。极夜攻势包含峡湾突围、暮色猎场、极夜王牌。
- 1-3先护送白鹭号撤离，再击落冰蓝色的寒鸦。2-3迎战红金色的赤冕。Boss均在最后一波单独出现，半血后切换为急转扫射或加速反击，界面显示阶段和分段血条。
- 每关以约45秒为目标，计时截止到最后击落。轻松、简单开局自动追击，困难档手动开启追击，现实档手动驾驶并自行瞄准。每关3至5波，各档共72、71、59、49架。无尽空域继续独立计分。
- 存档沿用原路径。旧版第5关星级跟随极夜王牌转至2-3，保留已解锁的黑金涂装和无尽模式。旧版全通玩家可补玩2-2、重飞1-3。未改航线的V1.2记录沿用，其他旧用时保存在原分区。新版星级与分档用时写入`chapters`分区。
- 一张群岛地形，落霞、雪岭、极光三套天空与地景配色。保留V0.1.2的战机比例、地景抗闪烁和自由飞行，保留V0.2的机炮、追击、锁定导弹与敌机还击。
- 机库提供四套涂装，设置包含低空保护、操纵灵敏度、纵向反转、总静音和独立音乐开关。旧版 `user://pilot.cfg` 沿用，新增字段缺失时使用默认值。安卓与独立网页使用本地存档，Playables 版通过平台 SDK 存档。

## 工程入口

| 路径 | 内容 |
| --- | --- |
| `game/flight.gd` | 主场景、飞行物理、相机、分层渲染、存档和生命周期 |
| `game/combat/career.gd` | 生涯统计、天赋、勋章与每日奖励 |
| `game/ui/logbook.gd` | 生涯界面、同步状态、任务领奖与技能分配 |
| `game/combat/pilots.gd` | 驾驶员、结算、等级计算与存档字段 |
| `game/ui/roster.gd` | 头像入口、驾驶员选择和结算栏 |
| `game/combat/upgrades.gd` | 改装点、六项升级、存档补发与装备参数 |
| `game/ui/workshop.gd` | 战机预览、升级页、选项与触控 |
| `game/combat/campaign.gd` | 编队、分档波次、起点、主题、评分规则、涂装与进度 |
| `game/combat/difficulty.gd` | 每次出击读取难度、辅助范围、锁定与敌机参数 |
| `game/combat/sortie.gd` | 波次、敌机、护航航路、射击、追击、制导与碰撞 |
| `game/combat/visuals.gd` | 敌机与运输机、曳光、尾迹、命中和爆炸 |
| `game/ply/` | Ply2D分层纹理、清单、可见面缓存、透视采样材质和运行时加载器 |
| `dev/ply/` | 可复现的模型、树木和云层烘焙脚本，包含锁定的npm依赖版本 |
| `game/world/` | 战机和群岛模型、地景材质、天空、分层像素采样 |
| `game/ui/flight_input.gd`、`game/ui/bindings.gd` | 键鼠输入、桌面仪表、键位编辑及存档 |
| `game/ui/instruments.gd` | 触控、键盘、战斗仪表、雷达、菜单、机库和结算 |
| `game/audio/engine.gd` | 引擎、风声、音效、背景音乐与结算短曲 |

在 1280×720 画布上，地景先按 1280×720 渲染，再对同一帧的 2×2 像素采样并轻微增强局部对比度，合成到 640×360。战机在独立的 640×360 网格绘制并描边，两个图层使用最近邻放大。仪表单独绘制。原生版跟拍距离系数为 1.21，网页版根据画布宽度和触控条件在 1.21 至 1.42 之间调整。

## 构建和测试

此工作区可执行 `.\build.ps1`，使用 `tools/godot`、`tools/android_release.apk` 与本机CodexAndroidBuild中的JDK17、SDK35，自动导入、导出、16KB对齐、签名和校验。后续覆盖安装依赖原有签名文件，`private/` 独立于游戏资源，不随源码或APK分发。

`build.ps1` 默认查找 `%USERPROFILE%\AppData\Local\CodexAndroidBuild\` 下的 `jdk17\jdk-17.0.21.1+2` 和 `sdk\build-tools\35.0.0`。在其他安装位置使用时，可调整脚本开头的本机路径。首次签名会在 `private/` 生成密钥并保存在本机。

从项目目录执行以下 PowerShell 命令。各项检查使用项目内的独立测试配置，与玩家的安卓存档隔离。

```powershell
$godot = (Resolve-Path '.\tools\godot\Godot_v4.5.1-stable_win64_console.exe').Path
New-Item -ItemType Directory -Path .\artifacts\v191 -Force | Out-Null
foreach ($suite in 'locale_test','ply_test','flight_test','combat_test','encounter','campaign_test','boss_test','upgrade_test','workshop_test','upgrade_pace','difficulty_test','difficulty_route','pace_smoke','pace_advanced','pace_cannon','playables_test','pilots_test','pilot_deck_test','career_test','career_deck_test','experience_test','settlement_test') {
    if (!(Test-Path "./artifacts/v191/$suite.log")) { New-Item -ItemType File -Path "./artifacts/v191/$suite.log" | Out-Null }
    & $godot --headless --path game --log-file "../artifacts/v191/$suite.log" --script "../dev/$suite.gd"
    if ($LASTEXITCODE) { throw "Failed $suite" }
}
```

体验专项使用 `dev/experience_test.gd` 和 `dev/settlement_test.gd`。如需复现 99 组战斗输入，在上面 PowerShell 代码段之后运行以下命令。脚本会在独立测试目录写入 `trials.csv`。战役观察上限为 90 秒，无尽为 180 秒，包含刻意不恢复追击等情况，不能用它估算真人胜率。

```powershell
New-Item -ItemType Directory -Path .\artifacts\v191\design-review -Force | Out-Null
$trialLog = New-Item -ItemType File -Path .\artifacts\v191\design-review\replay.log -Force
& $godot --headless --path game --audio-driver Dummy --log-file $trialLog.FullName --script ../dev/experience_routes.gd
```

轻舟测试使用临时只读的 `Qingzhou_17` 实例，横屏1280×720，端口5576。`dev/device.ps1` 用于安装、截图及触摸测试，截图保存在 `artifacts/v191/qa/`。新版处于轻松档、选关页高亮第一关时，用 `python dev/record_waves.py 1 map` 启动第一关，通关后可用 `python dev/record_waves.py 2 next` 测试第二关。脚本读取当前游戏进程的锁定与射程事件，发送普通触控，并用安卓screenrecord记录。输出目录为 `artifacts/v16/qa/`。旧版录制脚本仅适用于相应历史版本。

## Ply2D渲染流程

在项目目录可用Node.js 22重新烘焙美术资源。仓库中已有生成结果，直接运行游戏或导出APK时无需安装Node.js。重新烘焙后应重新导入Godot资源。

```powershell
npm ci --prefix dev/ply --ignore-scripts --no-audit --no-fund
node dev/ply/aircraft.mjs
node dev/ply/land.mjs
node dev/ply/relief.mjs
node dev/ply/pilots.mjs
.\build.ps1 -ImportOnly
```

- `ply2d@0.1.1`的OBJ导入器读取自有机体。`createVolume`生成配色后的体素，`encodeStrip`导出PNG和`ply2d-stack/1`清单。每条带再通过`decodeStripVolume`校验。Ply2D坐标为x、前向、高度，Godot采用x、高度、负前向。
- `stack.mjs`把不透明层的外表面合并为相邻矩形，二进制只存顶点、法线和索引。Godot从摄像机投影这些面，使用`texelFetch`从Ply2D原始切片逐像素取色，支持完整的俯仰、偏航、滚转和深度遮挡。网格在同机型之间共享，受击、涂装和升级参数各自独立。
- `relief.mjs` 读取 `game/world/height.bin`，烘焙坡面受光、山谷遮蔽与近岸礁石分布。修改高度场后重新生成 `relief.png` 和 `littoral.bin`。细节只参与绘制，碰撞仍以原始高度场为准。
- 树冠和云簇用Ply2D的`drawVolumeInverse`预渲染，安卓端使用原场景的树卡和天空采样。山体和海面仍由Godot着色器绘制，继续使用原高度场、碰撞和航路。飞行、特效、仪表和安卓生命周期留在Godot。参考[Ply2D官方仓库](https://github.com/danielwh2/ply2d)，许可随包收录在`game/ply/Ply2D-LICENSE.txt`。

使用带显示输出的Godot运行`--path game --resolution 1280x720 --script ../dev/ply_gallery.gd`可生成机型展示图。`dev/compare_ply.ps1`以轻舟同航线录制的`free14.mp4`和`free15.mp4`输出左右对照视频。

## V1.8.2 画面对照复现

用带图形输出的 Godot 4.5.1 执行以下命令，输出位于 `artifacts/v182/visual/`。使用独立存档，固定输入和物理步长。录像模式需为每版预留约 260 MB。可用 `bench` 代替 `movie` 测试绘制开销，或用 `combat-only` 单独采集最后 120 帧。

```powershell
& .\tools\godot\Godot_v4.5.1-stable_win64_console.exe --path game --resolution 320x144 --audio-driver Dummy --disable-vsync --fixed-fps 30 --script ../dev/detail_replay.gd -- movie
```

如需复现前后对照，将同一采集脚本放进独立的 V1.8.1 工作副本，指定该副本的游戏目录运行一次。用 `python dev/detail_compare.py --reference 旧版帧目录 --seconds 6` 比较两组原始帧，依赖 NumPy 和 Pillow。历史对照需使用 V1.8.2 与 V1.8.1 的工作副本。详见[验收记录](release/Playables-v1.8.2/验收记录.md)。

## 资源维护

- `art/jet/build_stormwing.py` 制作原始机体，`dev/aircraft.py` 为旧版网格生成器，`dev/world.py` 生成地形与树木布局，`dev/pixel_art.py`、`dev/wordmark.py`、`dev/fireball.py` 制作像素素材。
- `dev/sound.py`、`dev/combat_audio.py`、`dev/score.py` 分别生成飞行声、战斗音效和原创配乐。修改中文文案后用 `dev/fonts.py` 更新字体子集。生成器使用NumPy、Pillow、fontTools及Windows上的Noto Sans SC可变字体。
- 引擎和字体许可见 `game/Godot-LICENSE.txt`、`game/Godot-COPYRIGHT.txt`、`game/ui/OFL.txt`。原始参考视频和其他项目文件未打入安装包。
