# HANDOFF（双工具交接状态）

- 更新时间：2026-12-29
- 最后操作：opencode（断罪钉刃三形态素材与攻击效果接入）
- 分支：feat/tyrant-gpt-model
- 本轮功能提交：`45d1661`（断罪钉刃素材与攻击效果接入）；前序三角头 / 角色模型功能已推送。
- 已推送 origin/feat/tyrant-gpt-model（包含本轮功能与交接记录）；基线 `origin/main`：`35d6e0e`
- 工作区：暴君资源位于 `art/sprites/tyrant/gpt_v2/`；主角新版行走/倒地资源位于 `art/sprites/player/gpt_v2/`，对话头像与开场立绘位于 `art/portraits/`、`art/cutscene/`。用户原始主角素材保留在 E 盘提供目录，不覆盖。
- 另外：`素材/` 被 gitignore 且授权不明；`art/furniture/README.md` 已标注「授权未确认，发布前替换」。
- **分工提醒**：第一层已完工；第二层（6~10F）与第三层（11~15F）分窗口推进，文件边界见 `协作_分文件方案.md`；跨窗口 API 一律 `has_method()` 保护。同一时间只开一个 AI，`SESSION.lock` 拦第二个。

## 最简用法（推荐）

- **用 DSH**：双击项目根目录的 `开始DSH.bat` → 打开 DSH，`Ctrl+V` 粘贴一次 → 开始开发；收工双击根目录 `结束会话.bat`。
  - `开始DSH.bat` 会自动加锁、把「开场提示 + 当前进度」放进剪贴板（`tools\start_dsh.bat` 是同一功能的副本）。
  - `结束会话.bat` 解锁；收工前仍要按 AGENTS 跑测试、更新 HANDOFF、commit + push。
- **用 opencode**：直接打开即可，不需要手动跑加锁/摘要命令。
- `git pull` 只在换电脑、或另一个工具刚推送过时执行。
- 如果加锁提示 `LOCK BUSY`：说明上一个会话没正常结束，双击根目录 `结束会话.bat` 解锁即可。

## 当前目标

**世界观已定稿**：游戏主旨是「认知污染」，三层世界分别是学校（真实的人）→ 地牢（伪人 + 怪物）→ 地狱（全是怪物）。

**当前主线（另一窗口负责）= 第二层（地牢 6~10F）**，按 P0→P7 推进（下面这组条目都是第二层的）：

- **P0 世界层骨架**（`world` / 6~10F / 存档 v4 / 世界分页选层）—— 已提交 `699f6ce`
- **P1 区域制大地图 + 13 房型**（2×2 四区 / 32 房 / 区间门 / 每层 2 间安全屋）—— 已提交 `c25148a`
- **P2 污染链**（已完成，见下方「本轮已完成」）：HUD 紫条、全屏降饱和、敌人强化、四档症状
- **下一步 P3**：学习值 50% 硬卡 + 钥匙、楼梯门禁、难度三项叠加、4 种降难度道具
- P3 学习值 50% 硬卡 + 钥匙、难度三项叠加 → P4 伪人（`student.gd` 的 corrupt / gaze / 模仿 / 同步）→ P5 三角头 → P6 背包 / 旧笔记本 / 常驻小地图 → P7 安全屋 AI 排除、被抓 4 特效、铺层

设计与音频规格：`C:\Users\43590\.opencode\plan\第二层世界_设计文档.md`（v2.0）/ `第二层世界_音频规格.md`；两个 AI 的文件分工见 `协作_分文件方案.md`。
第一层五关保持现状（不刷怪、只靠难度递进）。

**第三层（地狱 11~15F，本窗口）进度**：

- 设计 v2.0（`设计_第三层世界_11-15F.md`，区域制大地图 / 13 房型 / 污染条取消 / 残影 / 存档 v5）
- M2 美术：`hell_styles.png` 6 行灰度图案、`art/furniture/hell/` 46 腐化家具 + 30 道具、残影 `art/sprites/echo/`、怪物总览 `tests/art_hell_monsters.png`
- **M3 引擎接入（已提交 `29c3ae1`）**：`MAX_LEVEL` 10→15、楼层选择第三层页签、`TYPE_ORDER` 追加 10 房型、`HELL_ROOM_COLORS` 单开色板、地狱地板/走廊、`_pick_hell_type()`、`_hell_big_plan()`、每层 1 张原版课桌、`tests/_hell_probe` + `_hell_shot`
- 下一步见「下一步」**A 组**（三 P1 刷怪 / 三 P2 污染条取消 / 三 P3 家具加量 / 三 P4 存档 v5 / 三 P5 自问题库 / 三 P6 残影）。

第一层的大地图「Phase 1~4」已完成并提交（单张连通大地图、10 房型、死区相机、三态探索迷雾、小地图、房型家具、套间/环路）；EFG 剩余大件（E1 / E6 / F5 / F6 / G1 / G2 / G8 / G12）各自单独立项，别在第二层期间顺手插进来。

## 本轮已完成

- **章节地图楼层图标命中区校准（2026-12-26，opencode，`e6980bb`）**：
  - 鼠标悬停与点击热区改为覆盖图标实际边界；不再用更宽的整行区域触发展开。
  - 修正 Button 默认最小尺寸小于 PanelContainer 可见尺寸的问题；`flow_test` 对五层逐个断言全局命中框和图标矩形一致。
  - 四套测试通过。
- **商店移除局内临时道具（2026-12-22，opencode，`82c4331`）**：
  - 星星商店现在仅有能力升级、常驻装备两个板块；咖啡/面包/烟雾弹等临时消耗品完全不显示。
  - `flow_test` 断言两个板块、条目和购买按钮；四套测试通过。
- **星星商店分类详细列表（2026-12-22，opencode，`c180f61`）**：
  - 更正小格方案：改为道具 / 能力升级 / 常驻装备分类页；每项逐条显示详细说明及操作按钮。
  - 普通消耗品按现有规则标注关卡内拾取；能力/装备保留购买或装入操作。
  - `flow_test` 覆盖分类、项目数量和购买按钮；四套测试通过，预览目视检查。
- **装备仓库紧凑格与悬停详情（2026-12-22，opencode，`2a0351c`）**：
  - 仓库格缩为小格，仅显示徽记/暗影；装备名称、效果、状态和解锁成本用悬停/键盘焦点提示显示。
  - `flow_test` 覆盖悬停提示显示/收起；四套测试通过，截图目视检查小格布局。
- **背包改为战前配装仓库（2026-12-22，opencode，`e134969`）**：
  - 左侧用背包造型呈现三个按容量升级逐步解锁的携带槽；右侧仅管理常驻装备，拥有的装备可装入/取下，未解锁项显示灰影。
  - 局内临时消耗品明确不显示在仓库；携带装备使用现有存档装备状态，开局生效。
  - `flow_test` 覆盖临时道具隐藏、锁定槽与装备装入/取下；四套测试通过，单独预览目视通过。
- **章节地图与 HUD / 背包 UI（2026-12-22，opencode，`6053ccb`）**：
  - 章节楼层小图标已移入教学楼立面，对齐楼层梁；螺旋路线留在建筑外侧，悬停/键盘焦点展开单个详情卡。
  - 移除无目标时常驻的底部按键长提示；门/课桌/学习状态才显示主要交互，提示和重要通知均改为无实体底色的描边文字；普通进入房间、开局和拾取不再堆通知。
  - 快捷栏改为带图标、数量、快捷键和锁定态的槽卡；完整背包页改成三列物品卡，保留使用、排序和常驻装备。
  - 四套测试通过：`flow_test` / `_stalkerprobe` / `student_test`（`BAD_FRAMES=0`）/ `tutorial_test`；HUD、背包与地图单独预览目视检查。没有运行会覆盖既有截图的批量流程。
- **第二层音频：补规格 4.1~4.4 余项事件音 + 空虚心跳层（2026-12-08，opencode，`e919f60`）**：
  - 9 个素材（全 Freesound CC0，只做切片 / 叠轨 / 变速）：`dungeon/gaze_start`（0.6s 高频耳鸣）、`dungeon/alert_gasp`（0.9s 吸气 + 金属）、`pyramid/lock_on`（1.2s 低频冲击 + 刀声）、`pyramid/slash`（0.7s 风切 + 闷撞）、`dungeon/hit_dull`（0.6s 闷响 + 耳鸣）、`pickup/shard`（0.9s 玻璃 + 耳语）、`dungeon/heartbeat_fast`（0.73s 循环，1.35× 提速）、`ui/quiz_tick`（0.08s）、`ui/quiz_timeout`（1.2s 三声滴答 + 电流尾）；授权表 +9 行。
  - `audio_manager.gd`：`PICKUP_PATHS` 增 `shard`；`play_gaze_start / alert_gasp / lock_on / slash(pos) / hit_dull / quiz_tick / quiz_timeout`；新增 `_heartbeat` 层与 `_update_heartbeat()`（**第二层 + 空虚 <20 + 非安全屋**才响，音量 −18→−8dB、音高 1.0→1.3 随空虚下降递进，安全屋 / 回复后自动停）。
  - 只给素材与 API，**不接敌人 AI / 答题 / 拾取逻辑**（等对应机制落地直接调用）。
  - 验证：`_dungeon_audio_probe` + `flow_test` / `_stalkerprobe` / `student_test` / `tutorial_test` / `_d_probe` / `_dungeon_probe` / `_world_probe` 全绿。
- **第二层音频 P2：clear/gameover 短句 + 安全屋 / 宝库 / 三拾取（2026-12-08，opencode，`334fee3`）**：
  - `assets/music/dungeon_clear.ogg`（10s，「空洞的胜利」= xkeril "Airy sad drone" CC0 取稳定窗，故意不落到主和弦）、`dungeon_gameover.ogg`（10s，「下沉」= bassimat "Hollow Abyss Drone" + 7.2s 处 `door_far` −18dB，末 3.2s 淡出）；catalog 两首改 `active` + license → **在用 18 / 备用 4 / 待补 5**，第二层八条曲目全齐。
  - 新 SFX：`dungeon/safe_door`（swiftoid 门锁）、`dungeon/vault`（Vrymaa + Pixeliota 错开 0.3s 叠轨）、`pickup/{battery,water,mirror}`；安全屋持续循环交给 `dungeon_safe` BGM，不另做 `safe_loop`。
  - `audio_manager.gd`：`PICKUP_PATHS` 补三件，新增 `play_safe_door()` / `play_vault()`；`main.gd` 的 `_enter_safe_room()` 在第二层播一次门锁。
  - 验证：`_dungeon_audio_probe` + `flow_test` / `_stalkerprobe` / `student_test` / `tutorial_test` / `_d_probe` / `_dungeon_probe` / `_world_probe` 全绿。
  - 未做：幻听开门（直接复用 `door_far`，等机制接线）、混响预设微调、空虚见底心跳加速 / 答题倒计时（等对应机制）。
- **第二层音频 P1 收尾：污染跨档 / 区域切换 / 拾取 / 笔记本 / 粉笔（2026-12-08，opencode，`8d22298`）**：
  - 素材 9 个（全 Freesound CC0）：`dungeon/contam_tier_1..4`（0.8s，磁带倒带→倒放人声）、`dungeon/zone_shift`（1.6s 远处门开合）、`dungeon/chalk_snap`（0.6s）、`pickup/key`（1.2s）、`ui/notebook_open|close`；授权表追加 9 行。
  - `audio_manager.gd`：`_tick_contam_tier()` 在污染跨 25/50/75/100 时各给一声（只升不降、跳档只播最高、回落静默重新武装；档位读 `GameState.contamination`，因为平滑值到不了 1.0）；新增 `play_zone_shift / play_pickup(kind) / play_chalk_snap / play_notebook(open)`。
  - `main.gd`：`_update_audio_space()` 加 `_audio_zone`，`zone_index_at()` 变化且第二层时播 `zone_shift`；第一层无区（-1）不触发。
  - 验证：`_dungeon_audio_probe`（新增 9 素材 + P1 事件 + 污染档递进断言）/ `flow_test` / `_stalkerprobe` / `student_test` / `tutorial_test` / `_d_probe` / `_dungeon_probe` 全绿。
  - 未做（P2）：`dungeon_clear` / `dungeon_gameover`、安全屋循环、宝库、电池/净水/镜片拾取、幻听开门、混响微调。
- **UI 第六批（2026-12-07，opencode，工作区）**：
  - 3 档案位：1 号位兼容旧 `save_juangou.json`；2/3 号位独立文件；档案管理页支持读取/覆盖重开/删除（均有确认）。
  - 主菜单自动读取当前档案；继续 / 新游戏 / 章节地图 / 星星商店都绑定当前档案。
  - 章节练习隔离：重进已通关楼层标记练习，结算「再练一次」，不推进主线、不改结局旗标。
  - 游玩时间改为跨局累计；档案卡与最近档案选择使用累计时长。
  - `flow_test` 加档案位与练习断言；四套 + 三探针全绿；档案页临时截图目视通过。
  - 完整 HUD 补小地图图例；`flow_test` / `_c_ui_probe` 通过。
  - 章节地图顶部改为三张世界卡：已通关层数/星数、当前世界高亮、未解锁只显示锁与条件。
  - 主菜单背景按最近档案世界切换底色与粒子调色板（学校/地牢/地狱）。
- **设置收尾（2026-12-07，opencode，工作区）**：新增无障碍分类，将震屏与灯光故障设置移出画面页；`_settings_probe` 和截图流程验证通过。
- **主菜单视觉重设计（2026-12-07，opencode，工作区）**：左侧校园公告/标题与世界档案提示，右侧深色校务终端菜单；保留所有既有入口及功能。四套测试通过，目视 `shot_menu.png` 正常。
- **UI 第五批（2026-12-07，opencode，工作区）**：
  - 运行时手柄绑定（左摇杆/RB/X/A/B/方向键），不改 project.godot；完整 HUD 在手柄连接时显示按键提示。
  - `flow_test` 加手柄绑定断言；四套 + 三探针全绿；无实机手柄回归。
- **UI 第四批（2026-12-07，opencode，工作区）**：
  - 章节地图纵向化：高楼层在上，行内显示状态/最佳成绩/三星槽，当前主线层高亮并自动滚到焦点；未解锁世界页签加「锁 ·」。
  - 完整 HUD 详细成绩行补「已探索 N 间」。
  - `flow_test` 加章节地图冒烟断言；四套 + 三探针全绿。
  - 遗留：章节练习隔离要等 3 档案位；世界页签还没做成三张章节大卡。
- **UI 第三批（2026-12-07，opencode，工作区）**：
  - 答题选择后 0.24s 正误反馈（选项泛色 + 「✓/✗」文字），反馈期间锁按钮/ESC；被抓则丢弃本次答案。
  - `flow_test` 加反馈断言并调整通关分支测试；`tutorial_test` 三连答等待改为 0.32s。
  - 验证：四套 + 三个探针全绿；`shot_contam_quiz` 目视通过。
- **UI 第二批（2026-12-07，opencode，工作区）**：
  - 暂停：`scripts/pause_menu.gd` 新面板，冻结暗化背景 + 继续/设置/操作说明/返回主菜单；ESC 继续；返回主菜单二次确认并自动存档。
  - 主菜单：纵向列表（继续游戏主按钮 / 章节地图 / 星星商店 / 图鉴·回看 / 设置 / 退出）；无存档时主按钮为新游戏；图鉴页收进重历开场与锁定结局回看。
  - 结算：星星逐颗点亮；补答题耗时；三星未达成条件改成一句人话；世界终章默认返回章节地图；失败默认立即重试并加章节地图入口。
  - 旧暂停里的保存/读取入口暂时移除（关卡检查点 + 返回菜单自动保存兜底），等 3 档案页再接回显式存读。
  - 验证：四套 + `_c_ui_probe` / `_contam_probe` / `_settings_probe` 全绿；`shot_menu` / `shot_pausemenu` / `shot_clear_panel` 目视通过。
- **UI 架构首批落地（2026-12-07，opencode，工作区）**：
  - HUD：左上固定「楼层/时段/净答对」+ 小地图，右上横向状态卡（理智/警告/污染/火热），左下快捷道具，底部中央交互提示；删除信息卡随玩家换边。
  - 设置：画面页新增「HUD 精简/完整」（`hud_density`，默认精简）；完整模式才显示道具名称、详细成绩、闪避条。
  - 答题：约 60% 宽中央面板 + 四选项 2×2；答题时隐藏小地图，保留生存状态/道具栏；最近威胁用四边色条 + 箭头提示方向，不自动关题、不闪烁。
  - 小地图：默认显示，M 收起/展开；答题结束恢复玩家开关。
  - 修正：答题直接通关/失败时漏发 `closed`，会让 HUD 卡在答题态、小地图不恢复；已在 `quiz_ui` 补发并由 `flow_test` 断言。
  - 验证：四套回归 + `_c_ui_probe` / `_contam_probe` / `_settings_probe` 全绿；`_shot_hud_gear.png` / `shot_quiz.png` / `shot_contam_quiz.png` / `_shot_settings_video.png` 目视通过。
  - 下一批 UI：暂停菜单（继续/设置/操作说明/返回主菜单 + 确认自动保存）、主菜单纵向列表与 3 档案、章节地图纵向攀爬、结算页。
- **L5 灯光改为「危险触发的临时停电」（2026-12-02，opencode）**：
  - 新规格：常态照明恒定；怪物靠近才随机故障：亮 0.4~2s → 瞬间全黑 0.2~1.2s → 瞬间跳回；危险越高黑得越久越频繁；怪物离开 0.35s 后稳定恢复；配接触器/电流/静电音。
  - `fog.gd`：删除 `flicker` ColorRect / `FLICKER_*` / `_update_flicker()`（旧全屏频闪层）。
  - `main.gd`：新增 `_update_light_fault()` / `threat_danger()` / `fault_lit_time()` / `fault_dark_time()`；`FAULT_DARK_COLOR` 近黑硬切；`_setup_level()` 重置；`_process()` 顺序 `_update_blackout → _update_light_fault → _update_dark_mix → _update_lights`；L4 停电仍走 0.25s `_dark_mix`。
  - `settings_ui.gd`：「画面闪烁」→「灯光故障」三档（0/35/100，默认 100，键 `light_fault`）。
  - 新音效 `assets/sfx/light/{light_out,light_on}.wav` + `tools/gen_light_sfx.py`（离线合成，无外部版权）。
  - 验证：`_flicker_probe` L1 0.22 / L8 0.25 / L5 45.98（63/120 黑帧、4 次切换）/ 恢复 0.29；四套回归 + `_b_probe` + `_settings_probe` 全绿；截图目视。
  - **注意（窗口 A）**：`main.gd` 改动集中在顶部常量、`_apply_lighting_visibility()`、`_update_dark_mix()`、`_update_lights()` 后新增故障段、`_setup_level()` 重置、`_process()` 一行；合并时按这几处对齐。
- **第二层 P2：污染链（2026-12-01，opencode，`c46dd43`）**：
  - `game_state.gd`：`CONTAM_TIERS [25,50,75,100]` / `CONTAM_TIER_NAMES 清醒/错视/幻听/篡改/同化`、`contamination_tier()` / `contamination_tier_name()`；`enemy_buff() = 1 + 0.4×污染/100`、`catch_buff() = 1 + 0.2×污染/100`，`world != 2` 恒 1.0（第一/三层零改动）。
  - `hud.gd`：空虚条下方 9px 紫色污染条 + 档位文字，仅第二层、非教学显示；五档换色。
  - `main.gd` + 新 `shaders/contam_desat.gdshader`：CanvasLayer 6 全屏 ColorRect 采样 `hint_screen_texture`，`saturation = 1 - 污染/100`，≥50 起最高 14% 紫调；低于 HUD 10，界面不被染。
  - 污染来源：答对 −2 / 答错 +6 / 刑房 +2 每秒 / 祭坛 +3 每秒 / 被抓 +18；跨档 toast + 紫闪，满 100 「同化」演出（不硬失败）。
  - `student.gd` / `tyrant.gd`：基础速度/追击/视野/听觉乘 `enemy_buff()`、抓人圈乘 `catch_buff()`；污染档位变化时重算（临时增益会补回）。
  - 四档症状：≥25 小地图每 8s 刷 2~4 个假敌标记（本区域、安全屋关闭）；≥75 答题错误项紫闪 0.4s；≥50 幻听沿用音频窗口。
  - 新探针 `tests/_contam_probe.tscn`（全绿）+ `tests/_contam_shot.tscn`（`shot_contam_60/100/quiz.png`）。
  - 验证：四套回归全绿 + `_dungeon_probe` / `_world_probe` / `_fx_probe` / `_d_probe` / `_contam_probe` 全绿；截图目视 60% 半黑白 + 紫条、100% 全灰而 HUD 彩色、错项紫闪。
- **第三层 P1 刷怪：11~15F 纯怪物名单 + 楼层缩放全局封顶（2026-11-17，opencode，`f113cd4`）**：
  - `main.gd`：新增 `HELL_PATROL`（11→15F = 12/13/14/15/16，设计 §9）与 `HELL_ROLES`（设计 §7 主力/客串递进；**值是二层已有怪物角色的临时替身**，美术轮只换这张表）。`_spawn_students()` 加 `world >= 3` 分支直接走 `_spawn_bodies(_hell_roles())`，绕开 `clampi(level,1,5)`、**一个人都不刷**；刷怪循环抽成 `_spawn_bodies(roles)` 与 1~10F 共用。`_spawn_mimics()` 按层收口：13F 1 只 / 15F 2 只（11/12F 无）。
  - `student.gd`：`LEVEL_SPEED_CAP := 1.50` / `LEVEL_VISION_CAP := 1.60` **全局封顶（用户拍板连二层一起修）**——原公式 15F 速度 1.70 / 视野 2.12，骷髅追击 262 > 玩家冲刺 260；封顶后 15F 追击 231。1~5F 不受影响，二层仅 9F/10F 视野 1.72/1.80 → 1.60，速度曲线不变。
  - `game_state.gd`：`LEVEL_GOALS` 补 11~15 = **36/41/46/51/56**（不补会落默认 5.0，答 5 题就上楼）；`HELL_EMPTINESS{11:1.28…15:1.76}` + `emptiness_decay_rate()` 对 `world==3` 查表（第三层污染条取消，衰减不读 `contamination`；一、二层分支不动）。
  - `tests/_hell_probe.gd`：逐层断言 巡逻数 = `HELL_PATROL` / 零人类 / 名单全已登记 / 宝箱怪 0/0/1/1/2 / 缩放 ≤ cap / 追击 < 260 / 目标与衰减 = §9；护栏：10F 视野 1.72→1.60、5F 仍 1.20/1.32、5F/10F 衰减公式不变。
  - `tests/_world_probe.gd`：旧断言「`begin_next_level()` 挡 10F」测的是 `MAX_LEVEL=10`（M3 放开后失效，**M3 漏跑这套探针埋的雷**），改测真实门禁 `is_last_level_of_world()` + 补「15F 是全局终点」。
  - 验证：`HELL_PROBE`（逐层打印 12/13/14/15/16 怪、目标 36→56、衰减 1.28→1.76、追击 ≤231）+ 四套回归 + `_world_probe`/`_curve_probe`/`_dungeon_probe` + 11 套探针全绿；`_hell_shot` 重出图目视 11F「目标：净答对 36 题」。
  - 踩坑：`_e_probe` 时间种子**偶发**挂 e3/e4（4 次 1 挂，重跑过，非回归）；`student_test` 的 `ROOMS_VISITED` 非确定（学生选点用全局 `randf()`，10 次里 7 次 `[1,8]`、3 次 `[1,8,3]`，退出码只看 `bad==0`）。
- **第三层 M3：13 房型接进引擎 + 11F 真机出图（2026-11-17，opencode，`29c3ae1`）**：
  - `game_state.gd`：`MAX_LEVEL` 10 → **15**（`WORLD_LAST_LEVEL{3:15}` / `world_of_level(≥11)=3` 早已就位，只放开上限；判"本世界最后一层"用 `is_last_level_of_world()`，别用 `MAX_LEVEL`）。
  - `main.gd`：`_show_level_select()` 加**第三层页签**（`for w in [1,2,3]`，暗紫 `UiTheme.get_button_color(5)`），`lv_first` = 1/6/11，默认页签按"已解锁的最高层"推进，锁定提示改成按层通用文案。
  - `school_map.gd`（本轮主体）：`TYPE_ORDER` **只追加** 10 个地狱房型（`forge/jailer/ossuary/bloodpool/heart/stomach/lung/marrow/eye/womb`，图集列序靠它）；地狱色板**单开** `HELL_ROOM_COLORS`（不动第二层 `type_defs`）；`_floor_style/_floor_pat` 按 `GameState.world >= 3` 分支、`_paint_floor_tile` 换 `hell_styles.png`（独立缓存 `_hell_floor_atlas_img`）；走廊压暗 `HELL_CORRIDOR_COLOR/WALL`；`_pick_hell_type()` + `hell_stone_ratio()`（11F 0.875 → 15F 0.25）；`_big_plan()` 开分支 → `_hell_big_plan()` 13 房型家具（贴图 `_big_texture(name, use_hell)` 改取 `art/furniture/hell/`）；`_place_intact_desk()` 每层 1 张 `raw:true` 原版课桌（1.55 / 半径 1.6）；10 个新房型各自的学习点。
  - 新探针 `tests/_hell_probe.tscn` → **HELL_PROBE: ALL PASSED**：28~34 房 / 4 区 / 5 走廊、房型零学校残留、石房 11F~15F = `26/22/21/13/9`、家具贴图全在 `hell/` 下、每层恰好 1 张原版课桌、安全屋 2 间禁答、导航连通。
  - 新截图 `tests/_hell_shot.tscn`（**不要加 `--headless`**）→ `shot_hell_11f_play.png` / `shot_hell_11f_map.png` / `shot_level_select_w3.png`，已目视：走廊压暗成暗紫、房间不再是拼布色、血池房有贴地血池。
  - 踩坑两条：`study_points` 没有 `room` 字段，判断归属要用房间 Rect 包含 `sp["pos"]`；`hall`（首区中庭）第一二层起就没有学习点，探针里显式排除 `role == "hall"`，别为了探针去改一二层。
  - 回归全绿：`flow_test` / `_stalkerprobe` / `student_test`(BAD_FRAMES=0) / `tutorial_test` / **`_dungeon_probe`（第二层没被改坏）**。
- **第二层音频 P1：四首曲子入册 + 区域混响接线（2026-11-15，opencode，`c28e151`）**：
  - 新曲 4 首（全 Freesound CC0，切片 / 交叉淡化 / 叠轨）：`dungeon_alert`（looplicator 851229，23.6s/80BPM）、`dungeon_quiz`（831354，23.6s/80BPM，−3dB）、`dungeon_safe`（SLOW HEARTBEAT 249716 + 底曲 −16dB，13.8s）、`pyramid`（looplicator 845798，55.9s/34BPM）。**calm/alert/chase/quiz 同属 80 BPM 系列，互切不错拍**。
  - catalog：4 条 → `active` + `license` 块，`python tools/music_catalog.py` 通过 → **在用 16 / 备用 4 / 待补 7**（只剩 `dungeon_clear` / `dungeon_gameover` 等短句）；`CREDITS.txt` + `LICENSE_freesound_dungeon.txt` 各补 4 行。
  - `main.gd`：新增 `_update_audio_space(in_safe)`（规格 §6）——每帧判 安全屋→`safe` / 房间外→`corridor` / 房间内→`room`，**只在变化时**调 `set_reverb_preset()`。
  - 探针：曲库断言改「六首 active + 80BPM/时长/license」，回退断言改 clear/gameover 仍回退；踩坑：需 `GameState.level = 6` 才能匹配 `level_scope`。验证：`_dungeon_audio_probe` / `flow_test` / `_stalkerprobe` / `student_test` / `tutorial_test` / `_d_probe` 全绿。
- **第二层音频 P0：同 BPM BGM 对 + 拖刀 / 耳鸣 / 4 种被抓（2026-11-15，opencode，`3d54106`）**：
  - 素材全部 Freesound **CC0**，只做切片 / 交叉淡化 / 叠轨（无合成音色）：`dungeon_calm`（80 BPM Industrial Ambient）与 `dungeon_chase`（同一条底曲 −4dB + 80 BPM Industrial Drum 离线预混）→ **构造上同 BPM 同长度 23.6s**；`sfx/pyramid/blade_drag_loop`、`sfx/dungeon/{tinnitus_loop,whisper_loop,whisper_hit,door_far}`、`sfx/caught/{face_slam,dragged,vhs_tear,freeze_frame}`（0.7~0.9s）。
  - `audio_manager.gd`：`play_caught(kind, by)` / `caught_kind_for()`（学生→脸部扑屏、暴君→被拖走、三角头→VHS、其它→定格帧，同时 duck BGM）、`play_blade_drag()`；`main.gd` 的 `_punish_effect` 与 `_on_tyrant_hit` 各加一行。
  - 授权：`assets/sfx/LICENSE_freesound_dungeon.txt` + `CREDITS.txt` 第二层小节；catalog 两首补 `license` 块。
  - 验证：`_dungeon_audio_probe` ALL PASSED，13 套全绿。已知取舍：Freesound 免费预览只有 24 kHz（耳鸣 10 kHz 贴奈奎斯特、金属偏闷）；三角头节点未做，被抓类型按节点名兜底。
- **第二层 P1：区域制大地图 + 13 房型（2026-11-15，opencode，`c25148a`）**：
  - `school_map.gd`：`TYPE_ORDER` 追加 `cell` / `torture` / `altar`（`weight: 0`，只由 `_pick_dungeon_type()` 选出，eff 0.8 / 0.5 / 1.6，地板走石块行）；新增 `dungeon_stone_ratio()`（6F 30% → 10F 70%）与 `_pick_dungeon_type()`（石砌池 cell 60% / torture 25% / altar 15%，其余从 8 种校园房型抽）。
  - 新增 `_generate_dungeon()`：**2×2 四区**（中庭 / 西翼 / 东翼 / 深处），每区 4 北 + 4 南 = 8 房共 **32 房**；每区中间 6 格宽走廊，四区走廊由中央 6 格宽「主脊」串联，接口各一道 2 格门 → `doors.size() == rooms.size() + 4`。hall 固定首区北排第一间、stair 固定末区第二间。
  - `_build_nav()` 泛化为逐条 `corridor_rects` 铺导航链（`_nav_chain_for_rect()` / `_nearest_nav_side()`），门节点自动连「门两侧」；第一层单走廊 + L 形尾巴老路径保留。`_build_corridor_segments()` 拆出 `_append_corridor_segments()` 逐条切段，迷雾/小地图不用改。
  - `_pad_map` / `_reset` 处理 `corridor_rects` / `zone_rects` / `zone_names`；新增 `zone_index_at()` / `zone_name_at()` / `is_safe_room_index()`；`_compute_roles()` 第二层选 **2 间**安全屋（避开主路、彼此 ≥26 格），第一层仍 1 间且判定不变。
  - `main.gd`：安全屋改成**停留式**（`GameState.in_safe_room` 每帧写入，+6 空虚 / −6 污染 每秒），删掉 `safe_room_used`；空虚计时改读 `GameState.emptiness_decay_rate()`。
  - 新探针：`tests/_dungeon_probe.tscn`（6~10F 全量断言）/ `tests/_dungeon_shot.tscn`（`shot_dungeon_play` / `_map` / `shot_level_select_w1|w2`）。9 套测试全绿 + `_dungeon_probe` ALL PASSED，石砌房型数 6F~10F = `[12, 19, 19, 21, 23]`。
- **第二层 P0（`699f6ce`）**：`MAX_LEVEL` 10、6~10F 学习目标 16/20/24/28/32、`GameState.world` 自动推导、`contamination` / `notebook_fuel`、存档 v4 + v3 迁移、世界分页选层（第二层开发者版直开、正式版 5F 通关解锁）。详见 `开发记录.md`。
- **第三层设计 v2.0 + M2 第一版色板（2026-11-14，opencode）**：
  - `设计_第三层世界_11-15F.md` 整份重写，与第二层设计对齐：区域制大地图（28~34 房 / 3~4 区 / 宽约 3 倍）、50% 钥匙门禁、楼梯放最后区域、存档 v5、`world = 3`；污染条取消（内部基线 55→85，只靠画面表达）；10F→11F 学校断崖归零；新增残影（环境演出，非敌人）。
  - `tools/hell_art.py`：`art/sprites/floor/hell_styles.png`（6 行灰度图案 × 6 变体）、`art/furniture/hell/`（46 张腐化家具 + 10 个新道具）、两张色板样张 `tests/art_hell_dungeon.png` / `tests/art_hell_organ.png`。
  - **已知问题**：有机材质每格内部太平，平铺后能看出 20px 方格 → 下次加高频细节 / 缩小变体亮度差 / 整间房共用变体连续平铺。
  - 没改任何 `.gd`，没跑测试。
- **第一层难度曲线 P0（2026-11-14，opencode）**：1F~5F 只出人，按楼层解锁威胁 —— 1F 学生×5 / 2F +卷狗×2 / 3F +老师 / 4F +保安+老师×2 / 5F 卷狗×3+老师×2+保安×2；人数 = 名单长度 + 面积加成(0~3)，上限 14。`student.gd` 给四个人类角色补差异（学生视野 0.85/速度 0.90/听觉 0.80；卷狗听觉 1.30；老师视野 1.10/视锥 70°；保安速度 1.20/视锥 40°），并修掉「临时增益到期会覆盖角色差异」。怪物门禁改用已有的 `GameState.world`（6F 起自动恢复，不再用 `WORLD_LAYER` 常量）。新增 `tests/_curve_probe.tscn`。15 套全绿。
- **第三层世界设计文档（2026-11-08，opencode）**：本轮**只出文档**，未动代码。新增 `设计_第三层世界_11-15F.md`——第三层 = **11~15F**（接着上楼）；核心循环不变（依旧做题 + 学习值 + 上楼）；题目 = 学科题 + 自我审问按楼层渐变（11F 9:1 → 15F 1:9）；房型 = 地牢 7 种 + 器官 6 种，两类并存、比例渐变（11F 7:1 → 15F 2:6）；第三层**没有任何人类单位**；家具原生为主 + 每层随机 1 张「没塌的课桌」（效率 1.50）；色板肉色/脏紫/青绿；主角始终学生皮；美术走「腐化改色 + 素材库挑选 + 程序补器官瓦片」。文档里写清了技术落点（`MAX_LEVEL` 5→15、`WORLD_LAYER` 改按层函数、`TYPE_ORDER` 只能追加）与 5 个里程碑。搁置：大追逐者「变多」、15F 之后。
- **世界观定稿：第一层五关不刷怪（2026-11-08，opencode）**：整套游戏主旨是「认知污染」——第一层学校（真实的人）→ 第二层地牢（伪人 + 怪物）→ 第三层地狱（全是怪物）。本仓库只打磨第一层这五关，五关只靠**难度递进**区分，不改结构。`main.gd` 新增 `WORLD_LAYER := 1`，怪物名单与 `_spawn_mimics()` 只在 `WORLD_LAYER >= 2` 时生效；怪物代码/素材一行没删，留给第二层。暴君保持原样（第一层唯一裂缝）。详见 `开发记录.md` 1.1 节。
- **宝箱怪 Mimic（2026-11-08，opencode）**：`tools/mimic_frames.py` 把 4 张 Mimic 单帧图做成 4 方向 × 4 帧；`student.gd` 新增 `mimic` 角色 + `disguise` 状态（92px 内惊醒转追击）；`main` 在储物箱位置生成（2F 1 只、4F 2 只）。样张 `shot_mimic_guard/awake.png`，预览 `tests/_mimic_demo.tscn`。
- **素材库怪物第三批（2026-11-08，opencode）**：`tools/slime_frames.py` 把 MonsterGirl 的 15 只史莱姆（5 色 × 人形/混合/团状）切成 4 方向条带；`student.gd` 加 `slime` 角色（慢、视野低）；`main` 按楼层固定名单混入（2F 史莱姆、3F +骷髅/僵尸、4F +傀儡/随机怪、5F +牛头人）。样张 `tests/shot_monsters.png`，预览 `tests/_slime_demo.tscn`。`Slime__Leader`（大图且暴露）暂不接入。
- **素材库怪物第二批（2026-11-07，opencode）**：`monster_dirs.py --pack` 自动找眼睛生成 20 只随机怪物的 4 方向条带；`student.gd` 加 `grotesque` 角色（运行时按 `monster_variant` 载入）；2F 起混入，3F+ 与骷髅/僵尸/傀儡/牛头人叠加。样张 `tests/shot_monsters.png`，预览 `tests/_pack_demo.tscn`。
- **素材库怪物 4 方向帧 + 进游戏（2026-11-07，opencode）**：
  - `tools/monster_dirs.py` → `art/sprites/monsters/{skeleton,zombie,puppet,minotaur}_walk_{front,back,left,right}.png`（4 帧/方向）。
  - 背面程序化生成（脸部主色覆盖 + 明暗 + 压暗 6%），左右镜像，走路 4 帧是上抬 1px + 下半身错位。
  - `student.gd` 加怪物角色（帧数/缩放/数值差异，影子与红眼按体型重算）；`main._spawn_students()` 3F 起混入：3F 骷髅+僵尸、4F 加傀儡、5F 加牛头人。
  - 样张 `tests/shot_monsters.png`；14 套全绿。
- **修正暴君“顺拐”（2026-11-07，opencode）**：
  - 原因：`tyrant_walk_rig.py` 手臂与同侧腿共用 `sin(phase)` 符号。
  - 侧视手臂相位取反（左腿前摆→左臂后摆）；正视/背视取消手臂横向旋转，改为与抬腿相反的 1px 上下位移。
  - 重新生成 walk/idle/turnaround；flow/student/tutorial/_b/_stalker 通过。
- **暴君走路二次加强（2026-11-07，opencode）**：
  - 侧视：腿摆 22°、过腿相膝弯 16°（抬脚收腿）、手臂 16°、身体 1px 起伏 + 1px 前后重心。
  - 正视/背视：整条腿交替抬 4px + 内收 2px、手臂 ±12°、躯干 2px 左右重心 + 1px 起伏。
  - `tyrant.gd` 改非匀速：`WALK_FRAME_TIME=[0.16,0.08,0.10,0.10,0.16,0.08,0.10,0.10]`，触地帧停久、过腿帧加快。
  - 原始站姿另存 `art/sprites/tyrant/base_{front,back,left,right}.png`，rig 只从 base 派生，避免累积变形；idle/turnaround 也用 base。
  - 验证：4 方向条带目视 + flow/student/tutorial/_b/_stalker 通过。
- **暴君走路重做（2026-11-07，opencode）**：
  - 原 AI 8 帧结构逐帧漂移、双脚永远贴地；新增 `tools/tyrant_walk_rig.py`，以每个方向第 1 帧为固定设计做纸娃娃摆动。
  - 侧视：腿绕髋 ±15°、臂绕肩 ±9°（能看到跨步/交叉）；正视/背视：左右腿交替抬起 2px + 内收 1px、臂 ±6°。
  - 重新生成 4 方向 8 帧 walk、idle、turnaround；`tyrant_view.html` 同步更新。
  - 验证：4 方向条带目视 + flow/student/tutorial/_b/_stalker 通过。
- **Deep-Fold 怪物生成 + 暴君预览修复（2026-11-07，opencode）**：
  - `tyrant_view.html` 的 `background-size` 高度写成了 4 行，导致暴君条带被纵向拉伸、只剩半身；已改成 1 行。
  - 新增 `tools/deepfold_monsters.py`：按 Deep-Fold/SpriteGenerator（MIT）源码移植；保留对称随机块、4 步 CA、余弦调色板、洪水填色、眼睛/描边，增加 `--mood flesh|necro|void|all` 猎奇配色。
  - 产出 `art/sprites/monsters/`：`monster_01..30`（48px 原版色）、`grotesque_101..118`（64px 猎奇色）、两张联系表、`README.md`（来源/授权/命令）。
  - PixelDudes Maker（0x72）本机无法访问 itch、也没有本地副本，本轮未使用；拿到 zip 放 `素材/` 后可继续。
  - 验证：Godot 成功导入 50 张 PNG；联系表目视正常。
- **暴君补齐 4 方向站姿 / 转身模型图（2026-11-07，opencode）**：
  - 保留原 AI 恐怖画风，不改成 LPC；从已有 4 方向 walk 条带取第 1 帧做站姿，再生成一帧「脚底不动、身体压缩 97%」的呼吸帧。
  - 新增 `tools/tyrant_multiview.py` → `idle_{front,back,left,right}.png`（2 帧）+ `turnaround.png`（4 方向转身模型图）。
  - `tyrant.gd` 站立时播 4 方向 idle（2.4fps），移动仍播 8 帧 walk；咆哮/攻击/破门/眩晕仍是单张立绘。
  - 验证：flow / student / _b / _stalker 通过；`shot_tutorial_tyrant` 目视。
- **修正 LPC 行走行映射 + 暴君改回原形象（2026-11-07，opencode）**：
  - `data/character.anim` 是 CharGen 拼接后的导出表坐标，不是原始 LPC 图层坐标；之前把 `thrust` 当成了 `walk`（游戏里主角走路是「拳头往前」）。现按原始 universal 表取帧：walk y=512~704、slash 768、shoot 1024、hurt 1280 等，5 个角色全部重新导出。
  - 暴君按需求保留原 AI 恐怖形象：`tyrant.gd` 走路改回 `art/sprites/tyrant/walk_*.png`，删除 LPC 暴君素材；暴君肖像改为从原立绘裁头肩。
  - 十二套测试全绿；`shot_world` 走路姿态、`shot_tutorial_tyrant` 暴君形象已目视。
- **角色全动作 / 地板美化 / 像素肖像（2026-11-07，opencode）**：
  - 角色：`tools/chargen_compose.py` 直接解析 CharGen 的 `chargen.pak` + LPC 色表，6 套配方（juan/player/student/teacher/guard/tyrant）输出 4 方向 walk 8 帧 + idle 2 帧 + `actions/` 每人 29 组全动作（180 个文件）。暴君用最近邻 2 倍做「大体积」。`player.gd` / `student.gd` / `tyrant.gd` 已接入；`VISUAL_SCALE=0.78`，影子 y=23.5。
  - 地板：`tools/tilemancer_tiles.py` 复刻 Tilemancer 的节点算法，生成 6 风格 × 6 变体 20px 无缝图集；`school_map.gd` 按房型取行、乘房间基色。
  - 肖像：`tools/pck_extract.py` + `extract_portrait_layers.py` 从 Godot 3.5 PCK 解出 295 张 WEBP 图层；`make_portraits.py` 复刻原版 shader（红=暗、绿=亮、蓝=阴、灰度按明度插值）生成 6 张 96px 头肩 + 64px 头像裁切；`dialogue_db.gd` 已接说话人 → 头像。
  - 验证：12 套测试全绿（`_e_probe` 首跑有已知偶发 e3/e4，重跑通过）；`shot_world` / `shot_tutorial` / `shot_tutorial_tyrant` 目视正常；对话框 44px 头像用临时探针确认。
- **正式关不再弹窗（2026-11-06，opencode）**：`_on_level_card_pressed()` 不再调 `_maybe_show_level_dialogue()`，1~5F 进关没有任何「广播/系统」弹窗；新手关引导保留。
- **第三轮验收：圆形照明 / 房型专属物品 / 排排列列 / 效率重做（2026-11-06，opencode）**：
  - 照明改「玩家周身圆形光」：遮罩 R 通道存当前区域，着色器做圆形光照 + 羽化，**光被墙挡住**；圈外已探索压暗/未探索更暗。
  - 厕所改成一排 3×4 格隔间（带碰撞薄隔板）+ 每间一个坐便器 + 门口洗手台，**不再有课桌**；储物间/楼梯间也没有课桌。
  - 各房型按场景给物品：讲台/书架/工位/实验台/病床+帘子/主播台+机柜/货架。
  - 课桌按列距 6、行距 5 的网格摆（中间纵向过道）；同墙多件家具均分槽位对齐。
  - 效率重做：`study_points` + `study_efficiency_at()`，空地 1.0、靠近学习点线性变化，负向点（厕所 0.60 等）取 min；HUD 实时显示倍率。
  - 验证：`_map_probe` / `_big_probe` 全绿；样张 `shot_room_toilet` / `shot_room_classroom` / `shot_corridor_glow`。
- **系统说明只在新手关（2026-11-06，opencode）**：删掉 `_on_level_card_pressed` 里「首次进入弹系统说明」的分支（`story_flags["dlg_tutorial"]` 会被读档覆盖，导致每关都弹）；两条「系统」说明挪到 `tutorial.gd` 第 1 步开场对白最前面，1~5 关只保留剧情提示。
- **验收第二轮修正（2026-11-06，opencode）**：
  - 小地图改挂**左侧状态卡正下方**（`main._layout_minimap()` 每帧跟随状态卡，卡片换边也跟着换）。
  - 探索遮罩重写：整张图按「每格 1 像素」烘一张三态遮罩纹理 + `shaders/fog_mask_soft.gdshader` 3×3 帐篷模糊，房间/走廊边界变成约 2 格宽的柔和光晕，不再是硬边方块；测试改读 `fog.zone_alpha(zone)`。
  - 删除假的「视差楼体剪影」（`parallax_bg.gd` 与 `backdrop_brick` 着色器都删了）：读参考项目 `PixelGame-Public-master` 后确认他们地图外就是**纯色相机底色**（`Camera.main.backgroundColor = (24,20,37)`），没有任何视差假剪影；假剪影的视差位移会飘进房间变成「跟着主角走的黑条」。
  - 地图四周补 20 格实心砖墙（`school_map.MAP_PAD` + `_pad_map()` + 图集深色砖纹），镜头贴边时看到的是墙体；镜头边界改回 `world_rect`；小地图改用 `content_rect()` 计算比例。
  - 参考项目另外两处值得记住的写法：相机是「跟玩家 + 鼠标方向 look-ahead + `Lerp(1/damp*dt)` + `Mathf.Floor` 像素对齐 + 边界 `Clamp`」；小地图是**第二台相机**而不是 UI 手绘（本作目前仍是 Control 自绘，够用）。
- **验收反馈修正（2026-11-06，opencode）**：
  - 镜头改「房间居中」：目标 = 当前房间/走廊段中心，只在玩家偏离超过 26% 视口半宽时拉回（`zone_center_at` + `CAMERA_PLAYER_MAX_OFF`），边界放宽 16 格让最外圈房间也能居中；`DEAD_ZONE_*` 已删除。
  - 房间再放大（教室 34~46 格宽、进深 22~30，最小房型 ≥24 格），`zoom 0.85 → 0.95`，课桌上限 18；最大的房间也仍能整间入镜。
  - 迷雾配比：未探索 0.86（暗但看得出轮廓，不再死黑）、已探索 0.46、当前不遮。
  - 小地图 184×126（仍在状态卡下方），配合房间居中不再压住主角。
  - 新增 `shaders/backdrop_brick.gdshader` + 深蓝灰 clear color，地图外不再是纯色空白。
  - 十二套 + `_map_probe` 全绿；截图重拍。
- **连续卷轴大地图 Phase 1~4（2026-11-06，opencode，大工程）**：
  - `school_map.gd`：10 房型（教室/实验室/图书/医务/办公/储物/广播/厕所/楼梯/大厅），每层保底教室+厕所；房间放大 2~3 倍、走廊 10~12 格；两行地砖图集（每房型 6 种地板图案 + 16 邻接墙砖）；课桌/敌人按面积；`big_items` 房型专属大件（碰撞 + 贴墙装饰 + 地毯）从 `art/furniture/` 贴图绘制。
  - `main.gd`：相机固定 zoom 0.85（教程 1.45）+ 死区跟随（0.20/0.22）；小地图常开移到状态卡下方；敌人 7~16 按地图面积。
  - `fog.gd`：三态遮罩（未探索纯黑 / 已探索压暗 0.58 / 当前整间亮），走廊按门到门切段点亮；删除 30 秒忘记机制；手电锥只在停电时开。
  - `minimap.gd`：只画已探索房间/走廊段、按房型着色、楼梯/道具/答题点标记、敌人仅情报生效时显示。
  - 套间：大房间 65% 概率掏「里间」（1 格墙 + 2 格开口 + 门），独立探索、固定当宝箱房、额外塞一件奖励；环路：8 房以上 50% 概率在同排相邻房之间多开 2 格通道。
  - 关键坑：里间矩形在母房内部 → 所有「按点找房间」的函数必须倒序遍历；`_walkable_center` 必须传 `room_idx`；家具只能放 `_room_cell == 本房` 的格子。
  - 测试：新增 `_map_probe` / `_big_probe` / `_nested_shot`；十二套全绿 + 两个新探针全 PASS；截图目视 `shot_world` / `shot_nested_parent` / `shot_nested_inside` / `shot_loop_passage`。
- **D8 脚步材质（2026-11-06，opencode）**：
  - 素材：Kenney「Impact Sounds」（CC0）concrete/wood/carpet 各 5 条 → `assets/sfx/step/step_{tile,wood,carpet}_1..5.ogg`；峰值归一 -3dBFS、单声道 OGG，授权原件与 CREDITS 均已登记。
  - `play_footstep()` 5 变体随机；材质映射：教室/办公室/储物间=wood、安全屋(L6+)=carpet、楼梯及其余=tile。
  - `_d_probe` 断言改为「三种采样存在且能播」；D_PROBE + 四套测试全绿。
  - `main.gd` 与另一会话并发：只用 `git hash-object`+`update-index` 暂存了 `_floor_material_at` 一个 hunk，镜头死区改动仍留在工作区未提交。
- **B12 条件化 + 安全屋分层（2026-11-06）**：
  - 手电只在 `GameState.dark_vision`（停电/剧情 blackout/开发者关灯）时亮，普通关默认熄灭。
  - `fog.gdshader` 增加锥形可视区（24°/260px）；停电时圆形视野缩至 55%、雾气 alpha 提高，手电外几乎全黑。
  - 红眼只在黑暗状态亮，且仍只出现在手电/圆形视野内。
  - 第 4 关随机停电：间隔 8~16s、每次 0.3~1.0s 后恢复；停电关走廊灯、压暗世界、首次提示。
  - 安全屋改为第 6 层起启用（`SAFE_ROOM_MIN_LEVEL=6`），前五层没有安全屋。
  - 测试：`_b_probe` / `_fx_probe` / `_e_probe` 已更新；十二套全绿；`tests/_b_shot.tscn` 输出停电样张。
- **修复「黑色球状图层跟着主角跑」（2026-11-05，opencode）**：
  - 病根是 B13 视差 `parallax_bg.gd`：`off = -cam*f` 写反了（应为 `+cam*(1-f)`），树影以 1.16 倍相机速度漂移，看着就黏在主角身上；首帧 `_cam_pos = INF` 还会画出退化图形。
  - 已改公式、初始化相机位置、加 `is_nan` 保护；因窗外是纯黑，树冠/枝影用 `SHOW_TREES = false` 默认关闭（要开改 true，且窗外必须有亮部）。
- **B 组收口（2026-11-05）**：
  - B12：`torch_light.gd` 纯代码手电锥（24°/128px，随 face_dir 旋转）；`eye_glow.gd` 敌人红眼（暴君常亮、学生 chase/search/stalk，L1 白天不可见）。
  - B13：`parallax_bg.gd` 两层程序视差（窗外树冠 16%、楼体 7%），z=-7，12Hz 重绘。
  - `flow_test` 旧“玩家不能有 PointLight2D”断言改为“手电存在且有锥形贴图”；新增 `_b_probe`；十二套测试全绿。
- **E/F/G 批次（2026-11-05）**：
  - E2：入口改为离楼梯最远房间；随机出生排除入口。
  - E3：`main_path_rooms` + `is_main_path()`。
  - E4：L4+ Boss 房（暴君优先登场）、宝箱房（首件道具优先）。
  - F8：学生每层视野 +8%、移速 +5%；F1：0.3s 决策 tick。
  - G11：残页 5 张换提示符，答题可排除一个错项；G5：四档稀有度 + 加权掉落。
  - 新增 `_e_probe` / `_f_probe` / `_g_probe`；十一套测试全绿。
- **D 组音频（2026-11-05）**：
  - D5：新增 Ambience 播放器，L2~L5 循环 `broadcast_noise`（-27dB、2s 淡入），菜单/教学/过场关闭。
  - D6：新增 Pressure 播放器，`tyrant_active` 时叠 `amb_tyrant_drone`（-19dB、1.8s 淡入）；曲库改 active。
  - D8：`AudioManager.play_footstep()` + `main` 按移动距离/房间材质触发；脚步素材缺文件时静音。
  - 新增 `tests/_d_probe.tscn`；八套测试全绿。
- **C 组 UI（2026-11-05）**：
  - C6：`hud.toast()` 改队列，同屏最多 3 条、错峰淡出，通知与底部交互提示分离。
  - C1/C8：主菜单左下角版本号 `v0.9.0` + 当前 BGM 曲名/作者（读 `catalog.json`）。
  - C5：`hud.bind_tooltip()`，悬停 0.4s 显示道具名/描述，自动贴边。
  - C4：限时效果条（图标 + 竖向剩余条 + 秒数），数据走 `GameState.active_effects`。
  - C10/C13：失败界面补正确率、最近 3 道错题、随机小贴士。
  - C2：楼层卡片显示历史最佳时间/冲星分，存档新增 `level_best`。
  - C3：HUD 状态条按重要度分层（理智 18 / 净答对 12 / 闪避 7）。
  - 新增 `tests/_c_ui_probe.tscn`；七套测试全绿。
- **B 组第一批（2026-11-05）**：
  - B4：`scripts/shadow.gd` 统一椭圆影子（三层柔边），player/student/tyrant 已挂；主角按走路条带脚底 y=62 定位（y+21.5），暴君按 `offset=-h/2` 对齐到原点。
  - B9：`tools/repack_icons.py` 把 17 个 UI 图标统一成 32×32（内容 ≤24×24），未重画。
  - B14：`interactable.gd` 课桌双层暖色呼吸描边（~10Hz）。
  - B11：`school_map.gd` 的 `decor_items` + `_spawn_decor()` + `_draw_decor()`，每房 3~12 个靠墙装饰，避开课桌/门/导航点/房间名/黑板。
  - B1/B5/B6/B7：写进 `tools/ART_PIPELINE.md` 第 10 节（20px 网格、角色尺寸档、命名、图层常量）；B2/B3 的描边与色板规范同节。
  - 验证：六套测试全绿，`screenshot.tscn` 非 headless 跑通。
- **A 组收口（2026-11-05）**：
  - A9：`Fx.slowmo(0.3, 0.4)`，与 `hitstop` 不叠加、计时器 `ignore_time_scale`；暴君死亡流程未做，先留 API。
  - A4/A6：`_shake_camera` 取更大者不叠加 + 0.04s 量化 + `round()`；5 处硬编码全改 `Fx.shake(tier)`。
  - A8：`hud.fly_item()` 图标从地面飞入背包槽、落位闪金；音效留给音频窗口。
  - A10：`scripts/breath.gd`（calm/tense/panic/blind，panic > blind > tense > calm）；main 每帧汇总 chased/uneasy/dark，被抓/暴君撞 `notify_hurt(10s)`；只出状态与预留音轨槽。
  - A13：死亡定格 0.4s → 0.3s。
  - 事故：`main.gd` 曾被 PowerShell 按 GBK 重写成乱码并解析失败，已从 git 恢复 + edit 重做；以后只用 edit 工具改中文源文件。
- **设置面板 + 右下角圆形设置按钮（2026-11-05）**：
  - `scripts/gear_button.gd`：52×52 圆形深色圆盘 + 代码绘制齿轮，hover 提亮/齿轮转金，按下 92%，无需美术素材。
  - 主菜单齿轮从右上角移到右下角，删除底部「设置」长条按钮；游戏内 HUD 右下角常驻同款齿轮（`SettingsGear`），教学关「跳过教学」左移避让。
  - `scripts/settings_ui.gd`：左分类/右内容、分类数据驱动；声音（主/音乐/音效三条真滑条 + 静音）、画面（全屏、震屏 0/50/100）、操作、关于。打开暂停游戏，关闭恢复原状态。
  - `tests/_settings_probe.tscn` 断言齿轮位置、暂停/恢复、弹窗栈；截图 `_shot_menu_gear.png`、`_shot_settings_audio.png`、`_shot_hud_gear.png`。
- **房间角色/纵深（2026-11-05）**：`school_map.gd` 用导航图多源 BFS 算 depth（与布局无关），角色 stair/hall/deep/safe/normal；安全屋禁止答题、回理智 +8、每层一次；deep 课桌效率 ×1.35。
- **反馈层 S1（2026-11-05）**：`fx.gd` + HUD 飘字池/红晕/星数滚动；答题/被抓/暴君撞/死亡定格补齐多层反馈；`_fx_probe` 全绿。
- **新手关结尾 3 张 CG 水墨化（2026-11-05）**：
  - `tutorial_outro_1~3` 换成水墨版（`tools/manifests/outro_panels.json` → `tools/finalize_cg.py` → `art/cutscene/`）：空教室晨光 / 暗走廊无脸人影 + 红色应急灯 / 仰视楼梯过曝门洞。
  - `intro.gd` 的 `OUTRO_SCENES` 补上推镜参数：1 号 1.01→1.09（抖动 0.6）、2 号危险镜头默认、3 号 1.02→1.16（抖动 1.0）。
- **开场 CG 重做 + 伪动效（2026-11-04）**：
  - 三张 16:9 水墨稿覆盖 `art/cutscene/intro_classroom|intro_board|intro_hall.png`，清单 `tools/manifests/intro_panels.json`。
  - 新增 `tools/finalize_cg.py`：裁白边 + 强制黑白单红，可选 `--dark` / `--blur`（黑板那张就是压暗+虚化出来的）。
  - `intro.gd` 新增 `_cam` 摄影机层：整幅缓慢推近（`TRANS_SINE/EASE_OUT`）+ 每帧手持抖动（`jitter`），危险镜头自动加到 2.4px、红闪瞬间 9px；每场景可用 `zoom_from/zoom_to/jitter` 覆盖。

- **D7 UI 三音（2026-11-05）**：
  - 素材来自 Kenney「Interface Sounds」（CC0，无需署名）：`ui_hover` / `ui_click` / `ui_confirm`，峰值归一 -3dBFS + OGG q5。
  - 4 个 UI 播放器挂 UI 总线，音量跟「音效音量」滑条。
  - 悬停用轮询 `gui_get_hovered_control()`（菜单按钮是运行时建的，连信号会漏）；点击走 `_input` 左键 + `ui_accept`。
  - 用户明确：**不要程序合成音效，一律找现成素材**。
- **音频结构 D1~D4（2026-11-04）**：
  - D4：`default_bus_layout.tres` = Master / Music / SFX / UI / Ambience，音量统一走 `AudioServer`，设置仍存 ConfigFile（新增 `sfx` 键）。
  - D1：BGM 双轨交叉淡入，循环曲 1.5s、一次性短句 0.25s。
  - D2：12 + 8 音效池，同名最多 3 个；暴君挥击不再每次 new 节点。
  - D3：`assets/sfx/{alarm,ambient,creature,impact,step,ui,pickup}`，引用路径全部更新。
  - 未做：D5/D6/D7/D8、SFX 滑条 UI（`set_sfx_volume()` 已就绪）。
- **暴君登场分镜重做 · 真漫画页（2026-11-04）**：
  - 旧 `tyrant_p1~p4` 是四张单幅插画硬拼，没有分格/格线/对白 → 用户判定「不是分镜」。
  - 改为 **12 格逐格出图 → 程序排版成 4 页 1200×900（4:3）**：
    `tools/manifests/tyrant_intro_panels.json`（12 条 prompt）+ `tools/gen_panels.py`（只用 imagefree，429 退避，**不走 pollinations 兜底**）+ `tools/compose_manga.py`（格线 / 对白泡泡 / 拟声词 / 旁白黑框 / 黑白+单红统一 / 裁白边）。
  - 游戏内 `main.gd` 暴君登场改为**逐页全屏播放**（底部字幕 + 右上角 `1 / 4` 页码），`tests/screenshot.gd` 的后续等待 6.5s → 11.0s。
  - AIMangaStudio / ComicFlow-Engine 两条路都已排除并记入开发记录：前者浏览器直连 Google 被墙且用户给的是 OAuth 令牌，后者只能 PDF 转短视频、无生成能力。

- **补首批配乐 · Audionautix（2026-11-04）**：
  - 新入库 5 首（全部 CC BY 4.0，**必须署名**）：`cutscene_dread.ogg`（The Childrens Room，过场）、`clear_victory.ogg`（Big Intro #2，11 秒胜利短句）、`gameover_somber.ogg`（Somber，失败）、`tension_mid.ogg`（Night Runner，L2~L4 紧张，**standby**）、`amb_tyrant_drone.ogg`（Horror Drone #1，暴君压迫层临时替代，**standby**）。
  - 统一转码 OGG Vorbis + loudnorm -16 LUFS；命名 `<槽位>_<气质>.ogg`。
  - `_desired_key()`：`cutscene` / `cleared` / `gameover` 三个状态真正响应对应曲子（之前分别是静音 / 复用 happy / 静音）。
  - 新增 `catalog_slot_loop()`，按曲库 `loop` 字段决定是否循环（胜利短句只播一次）。
  - 署名写进 `assets/music/CREDITS.txt`（新增分段）、`catalog.json`、`CATALOG.md`。
- **背景音乐曲库化（2026-11-04）**：
  - 新增 `assets/music/catalog.json`（唯一真相源，18 条 = 在用 6 + 备用 3 + 待补 9），双主键（玩法状态 + 情绪），含 `level_scope` / `layer_role` / `intensity 1~5` / `elements` 描述标签 / `license`。
  - 新增 `tools/music_catalog.py`：校验 + 导出 `assets/music/CATALOG.md`（在用表、备用表、待补表、状态索引、声音元素索引、授权审计）。
  - `audio_manager.gd` 改为按 `slots` + `level_scope` 从曲库解析文件，`TRACK_PATHS` 降级为兜底；状态机 `_desired_key()` 未改，行为零变化。
- **字体切换为方舟像素字体（2026-11-04）**：
  - 用户指定 <https://github.com/TakWolf/ark-pixel-font>；采用 `12px proportional zh_hans`（OFL-1.1）。
  - 新文件 `assets/fonts/ark_pixel_12px_zh_hans.ttf` + 授权 `assets/fonts/OFL_ark-pixel-font.txt`。
  - `ui_theme.gd` 的 `font()` 改为 Ark → zpix → 引擎默认三级回退，并缓存；关闭 subpixel/hinting。`intro.gd` 改为复用 `UiTheme.font()`。
  - 字号一个没动；`zpix.ttf` 保留作兜底。
- **暴君走路四方向朝向修复（2026-11-03/04）**：
  - 用户发现 `back/left/right` 三条带其实都是正脸；已重写 24 帧 prompt（镜头方向前置、背面写死「NO face / NO eyes visible」、侧面写「pure side profile + 朝左/右边缘行走」），只重出 back/left/right。
  - 去底规则补了「暗洋红地面阴影」与「地面孤立色块」清理，脚下不再有粉边/悬空血点。
  - `thw_back_08` 走了 pollinations 兜底（灰底+水印），已单帧重抽。
  - 4 条条带已重新生成（色调统一 + 16 色量化）并覆盖 `art/sprites/tyrant/walk_*.png`。
- **暴君恐怖化重做（2026-11-03）**：
  - 风格定稿 D1：苍白尸体皮肤 + 粗缝合线 + 胸口/右臂撕裂露红肉肋骨 + 滴血 + 肩部骷髅脸 + 三只红眼（含额头第三眼）+ 骨刺 + 单手巨大变异臂。
  - **断脚解法**：不要用「破烂裤脚 + 裸足」，改用 **厚黑皮靴 + 裤脚塞进靴筒**，7 张立绘与 32 帧走路脚部全部连续。
  - 7 套立绘 `tyrant_{front,chase,idle,roar,attack,break,stun}.png` 已重出并覆盖原资源。
  - 32 帧走路（4 方向 × 8 帧，含血迹/滴血/血溅）已重出 → 去底 → 缩 192 → alpha 二值化 → **帧间色调统一 + 16 色固定调色板量化** → 拼 64×64×8 条带，覆盖 `art/sprites/tyrant/walk_*.png`。
  - `tyrant.gd` 未改（`WALK_FPS=9`、`TARGET_SCREEN_H=54`、优先播放像素走路）。
  - 中间帧 `art/sprites/tyrant/horror_rebuild/ai/`、`ai_norm/` 已 gitignore（可再生）；入库的是立绘、`norm/` 条带、样张与 3 个 manifest。
- **程序化随机数学题库**（2026-10-30）：`scripts/math_gen.gd` 按需生成，`question_bank.gd` 用 `MATH_GEN_CHANCE = 0.33` 混入固定题库。
- 双工具交接制度：`HANDOFF.md` + `tools/handoff.ps1`（`-Start/-End/-Force/-Clipboard`）+ `SESSION.lock`。
- 新手关：固定教学地图、7 步引导、新过场 CG、首次启动「CG → 新手关 → 新 CG → 主菜单」。
- 主角走路/冲刺 AI 逐帧（`art/sprites/64/anim/player_walk_{front,back,left,right}.png`），冲刺复用走路帧加速（11fps → 18fps）。

## 未提交改动

- `tests/_blob_probe.*` / `tests/_blob_a|b.png` / `tests/_mon_demo.*`：**属于另一窗口**，不要误提交。
- `tests/shot_*.png`：截图基线，故意不提交（新截图 `shot_hell_*` / `shot_level_select_w3` 已随 `29c3ae1` 入库，作为第三层新基线）；本轮 `tests/_shot_light_fault_dark.png` / `tests/_shot_settings_video.png` 是目视样张，也不提交。
- `tests/shot_dungeon_*.png.import` / `tests/shot_level_select_w1|w2.png.import` / `tests/art_hell_monsters.png.import`：之前几轮漏提交的 Godot 导入描述文件，归各自作者，本窗口不动。
- 音频窗口的 `scripts/audio_manager.gd`、`assets/music/*`、`assets/sfx/*`、`tests/_dungeon_audio_probe.*` **已在 `c28e151` 入库**，不再是待提交项。

## 下一步

<!-- NEXT_STEPS_START -->
**上一轮成长功能（已提交 `e0dece5`）**：断罪钉刃按本局跨楼层击杀进阶：12 杀升中形态，30 杀升长形态并立即触发坏结局；三档攻击距离 84/104/124，冷却 12/14/16 秒。

**本轮追加（已提交 `45d1661`，功能测试全通过）**：接入 E 盘短/中/长三视图，导出独立 64×64 图标，快捷栏、掉落和攻击特效跟随形态换图；玩家可见名更正为“断罪钉刃”，攻击演出为短刺击/单手挥击/双手重劈。`flow_test` / `_stalkerprobe` / `student_test`（`BAD_FRAMES=0`）/ `tutorial_test` 全通过；GUI Compatibility 截图套件通过，51 张截图基线已恢复。原始素材未修改。

**注意**：大量 `.import` sidecar 是已有的工作区改动；提交时仅暂存本轮明确修改的脚本、测试、记录文件。勿批量暂存 `.import`，不动截图基线。

**本轮补充（已推送，`8151488`）**：确认并接入用户提供的胸挂式突变稳定器三视图；从正面图制作拾取图标，并设为 5F 暴君被三角头击杀后的单次剧情掉落。四套测试全通过。

**本轮交付（已推送）**：接入 NPC、15 类怪物、5 色史莱姆、4 种伪人与三角头素材；三角头 5F 登场、8～10F 追击，10F 结算掉落断罪钉刃。三形态具有不同攻击方式与形态图标；补齐对白立绘、动画帧映射和预览测试。四套测试全通过，截图用 GUI Compatibility 模式生成并检查；headless 截图因 Dummy 渲染器无 viewport texture 不适用。

**注意**：本轮 Godot 导入使大量既有 `.import` sidecar 显示为工作区修改，另有 `素材/`、reserve 素材等其他窗口文件；这些不属于本轮提交范围，禁止批量暂存或清理。`tests/shot_*.png` 为截图基线，不提交。

**下一步**：请用户试玩确认 5F 暴君被三角头击退、8～10F 追击出现时机、10F 遭遇结算与锤子拾取；再按反馈调整锤子命中数和 30 杀门槛。

**本轮交付**：章节地图楼层图标的鼠标/触控热区与实际可见边界一致，悬停只由图标触发。`e6980bb` 已推送；四套测试通过。

**下一步**：请用户确认不同楼层图标的指向/悬停范围已对齐。

**本轮交付**：商店已移除全部局内临时道具，只保留能力升级和常驻装备的逐条详细列表。`82c4331` 已推送；四套测试通过。

**下一步**：试玩确认商店两个板块与行项目浏览。

**本轮交付**：星星商店现按道具 / 能力升级 / 常驻装备分板块逐项详细展示；能力和装备有对应操作，普通消耗品仍在关卡拾取。`c180f61` 已推送；四套测试通过。

**下一步**：试玩确认三类板块内容与滚动浏览手感。

**本轮交付**：右侧装备仓库已改为紧凑小格，悬停/键盘焦点时显示详情。`2a0351c` 已推送；四套测试通过。

**下一步**：试玩确认小格密度与提示位置；新增常驻装备时接入仓库目录。

**本轮交付**：背包页现为战前配装，左侧背包槽随扩容解锁，右侧显示装备仓库；局内临时道具仍只在关卡内拾取。`e134969` 已推送；四套测试通过，预览已检查。

**下一步**：扩充常驻装备目录时接入仓库锁影项；继续试玩确认配装表现。

**本轮交付**：章节地图五层图标均在教学楼立面；提示只在有交互时出现且无深色底；快捷栏与完整背包完成像素槽卡重排。提交 `6053ccb` 已推送；四套测试通过。截图及其他工作区探针保持未提交，未覆盖或清理。

**下一步**：试玩确认 HUD/背包在不同分辨率下无遮挡；继续既有第三层 P1b 美术轮或按用户新需求调整。

**本轮交付**：普通冲刺 0.15s（速度 620，约 93px），长于徽章无敌突进 0.12s（约 74px）；基础能量恢复 5.5 秒/格，徽章 0.5 倍倍率继续叠加。房间墙沿与门扇/门轴提示增强，保持现有灯光和迷雾效果。四套测试通过，截图已目视检查。

**近期功能**：疾行徽章已上架星星商店，售价 8★、限购一次，购买后自动佩戴并存档；不进入消耗品背包/掉落。

**后续**：试玩确认冲刺与墙沿提示的实际手感；之后继续第二层 P3。

**D. UI 架构与探索镜头收尾（2026-12-07 已完成；手柄事项暂停）**

1. ~~**暂停菜单改版**~~ **已完成（2026-12-07 第二批）**：`scripts/pause_menu.gd`；冻结暗化 + 继续/设置/操作说明/返回主菜单；ESC 继续；返回主菜单二次确认并自动保存。显式保存/读取可在档案页扩展。
2. ~~**主菜单纵向列表**~~ **已完成（2026-12-07 第二/六/十批）**：继续游戏 / 新游戏 / 章节地图 / 星星商店 / 档案管理 / 图鉴·回看 / 设置 / 退出；新游戏走档案页选位；背景随最近档案世界切换。
3. ~~**3 档案位**~~ **已完成（2026-12-07 第六批）**：1 号位兼容旧档，2/3 号位独立文件；档案管理页读取/覆盖重开/删除（二次确认）；`active_slot` 持久化；游玩时间已改为跨局累计。
4. ~~**章节地图**~~ **已完成（2026-12-07 第四/六/九批）**：三张世界卡（锁定态显示锁与条件）、高楼层在上、状态/最佳/三星槽、当前主线高亮与自动滚动；练习隔离已接。
5. ~~**结算页**~~ **已完成（2026-12-07 第二/六批）**：星星逐颗点亮、答题耗时、未达三星条件说明、终章返回章节地图、失败立即重试；练习标题「章节练习」+ 默认「再练一次」。
6. ~~**答题正误短反馈**~~ **已完成（2026-12-07 第三批）**：选择后 0.24s 正误反馈再结算；`tutorial_test` 等待已适配。
7. ~~**HUD / 答题视觉**~~ **本轮已完成**：阶段色与信息层级、题干卡片、选项样式；抓捕与暴君撞击采用短促差异化演出，玩法数值不变。
8. ~~**房间/走廊镜头与照明**~~ **本轮已完成**：房间整间取景/显现，走廊主角居中跟随/圆形照明；小地图探索记忆保留。
9. **手柄相关**：已有手柄支持保留；按用户要求继续暂停，不扩展、不安排专门回归。

**A. 第三层（地狱 11~15F，本窗口的主线）**

1. ~~**三 P1 刷怪**~~ **已完成（`f113cd4`）**：11~15F 纯怪物名单（12→16）、宝箱怪 13F 起、楼层缩放全局封顶、目标 36→56、空虚衰减 1.28→1.76 都已接好；`HELL_ROLES` 目前是二层怪物替身。
2. **三 P1b 美术轮（下一轮优先）**：`art/sprites/reserve/` 11 种怪出 4 方向条带（逐帧散图、方向无一致规律，`巨头婴/f01.png` 是占位图要跳过；程序生成走 `tools/monster_sheet.py` 的 `best_frame()` + `tools/monster_dirs.py` 逻辑）→ `student.gd` 登记 `ROLE_TEX/FRAMES/SCALE/STATS` → **只改 `HELL_ROLES` 表换真名**，刷怪逻辑一行不动。
3. **三 P2 污染条取消（设计已拍板，代码未接）**：`contamination` 数据保留，但第三层 HUD 不画进度条，只用画面/声音表达（画面饱和度、音效档位）。
4. **三 P3 房间家具加量**：俯瞰时房间偏空（`_hell_big_plan` 每房 2~4 件），按设计 §5.6 表补足贴墙件与贴地件。
5. **三 P4 存档 v5**：设计要求（`world=3` 的解锁状态与第三层进度）；当前存档是 v4，加迁移 + `.bak`。
6. **三 P5 自问题库**：「答对了算什么」——11F 9:1 → 15F 1:9 的学科题/自我审问渐变，**需要用户拍板后**再动。
7. **三 P6 残影演出**：`art/sprites/echo/` 素材已出（`tools/echo_frames.py`），尚未接进 `main.gd` 当环境演出。

**B. 第二层（地牢 6~10F，另一窗口）**

1. ~~**第二层 P2 污染链**~~ **已完成（2026-12-01，见「本轮已完成」）**：HUD 紫条、全屏降饱和、敌人倍率、四档症状、`_contam_probe` / `_contam_shot`。
2. **第二层 P3（下一轮优先）**：学习值 50% 硬卡 + 钥匙生成（`STUDY_GATE_RATIO` 已在 `game_state.gd` 备好）、楼梯门禁、难度三项叠加（档位上移 / 每题限时 / 单题收益），以及 4 种降难度道具。
3. **第二层 P4~P7**：伪人（`student.gd` 的 corrupt / gaze / 模仿 / 同步）→ 三角头（听觉锁定 + 慢速追击）→ 背包（1 特殊 + 2 普通，上限 2+4）/ 旧笔记本（15s/层、电池 +5s、打开暂停、污染篡改地图）/ 常驻小地图（只显示当前区域）→ 安全屋 AI 排除、被抓 4 特效、6~10F 铺层。
4. **音频：素材与 API 已全部备齐（见 `e919f60`）**，第二层八条曲目全齐、曲库仅剩 5 条第一层缺口。剩下的都是**等机制接线**：伪人 gaze/alert → `play_gaze_start()` / `play_alert_gasp()`；三角头锁定/挥击 → `play_lock_on()` / `play_slash(pos)`；受伤 → `play_hit_dull()`；答题最后 5 秒 / 超时 → `play_quiz_tick()` / `play_quiz_timeout()`；碎片 → `play_pickup("shard")`；钥匙/笔记本/宝库 → `play_pickup("key")` / `play_notebook(true|false)` / `play_chalk_snap()` / `play_vault()`；安全屋 → `play_safe_door()`。空虚 <20 时心跳层已自动接管，无需调用方处理。剩 `混响预设微调` 一项主观听感，可等有试听反馈再动。三角头节点做出来之后把 `play_blade_drag()` 接到移动逻辑，并把 `caught_kind_for()` 的名字兜底换成真类型。
5. **音频窗口对接点**（已写进 `协作_分文件方案.md`）：P0 之后 `play_caught(kind, by)` / `duck_music()` / `play_blade_drag(pos)` 已是真实 API；`set_world / set_contamination / set_zone` 这一层仍按 `has_method()` 保护。`GameState.in_safe_room` 每帧可读。

**C. 两边共用的注意事项**

1. **文档风险（已踩过）**：11-15 另一窗口改写 `开发记录.md` 时把「第二层 P0」整条覆盖掉了，已按 `699f6ce` 原文补回。**两边同时改 `开发记录.md` / `HANDOFF.md` 时先读最新内容、只在顶部追加，不要整段重写。**`HANDOFF` 的 HEAD 也可能被对方覆盖，push 前先 `git log` 看一眼。
2. **第一层遗留（不急）**：EFG 剩余大件 E1 / E6 / F5 / F6 / G1 / G2 / G8 / G12；A9 击败暴君接 `Fx.slowmo`；A10 呼吸循环接线；D6 同 BPM 追逐鼓点层——第二层已用「底曲 + 鼓点离线预混」解决（`dungeon_chase`），第一层仍等分轨素材。
3. **家具贴图是原型**：`art/furniture/README.md` 已注明「授权未确认，发布前替换」；代码按 rect 拉伸，同名覆盖即可。
4. **测试命令**：见下节「测试状态」；第二层探针 `_dungeon_probe`、第三层探针 `_hell_probe`；截图探针 `tests/_dungeon_shot.tscn` / `_hell_shot.tscn` **不要加 `--headless`**。
5. 每次收工必须更新本文件、追加 `开发记录.md`、commit + push（本机代理没起时用 `git -c http.proxy= -c https.proxy= push`）。
6. **禁止用 PowerShell `Get-Content/Set-Content` 改中文源文件**（会按 GBK 重写成乱码并吃掉引号）；一律用 edit/write 工具。
7. **禁止** `git checkout -- .` / `git restore` / `git stash` / `git clean`；提交只用显式路径；`main.gd` 有并行改动时用 `git apply --cached` 只暂存自己的 hunk。
<!-- NEXT_STEPS_END -->

## 已拍板决策（详见 需求汇总.txt）

- 暴君恐怖风格 = 剥皮 + 尸体 + 畸形 融合，基准 D1；**像素走路优先于立绘**；结构（两条腿）必须对，风格可后修。
- 暴君/怪物画脚一律用「厚黑皮靴 + 裤脚塞进靴筒」，禁用「破烂裤脚 + 裸足」（必断脚）。
- 存档不加密、单槽、带版本迁移与 .bak；背包本版只做数据接口。
- 新手关不计正式进度；宽松模式不失败；真刷追击者演示；固定 3 道送分题；教学给 3 颗假星。
- 现有追击者不接溶解特效，只保留接口；暂停必须真暂停。
- 两个 AI 同一时间只开一个；交接用本文件 + Git；DSH 开场需手动贴提示。

## 已知问题 / 风险

- **git push 被代理阻塞的解法**：本机 `git config` 里存了 `http.proxy/https.proxy = http://127.0.0.1:7897`，代理没启动时会报 `Failed to connect to github.com port 443 via 127.0.0.1`。绕过：`git -c http.proxy= -c https.proxy= push`（2026-11-03 实测可用）。
- `horror_rebuild/ai`、`ai_norm` 是本地中间帧（已忽略）；换机器后想再看逐帧需要重跑生成管线。
- 免费出图通道（imagefree / pollinations）偶发 503、连接失败、返回 JPEG 却存成 `.png`（Godot 报 `Error 16`）；用 PIL 转真 PNG 再单独跑 `--script res://tools/post_art.gd`。
- 立绘姿势区分度有限：`chase`/`idle`/`stun` 差别偏小，靠游戏内动作时序区分。
- `素材/` 仅本机存在且被忽略；换机器时 DSH 看不到候选图。
- Web 包 35.7MB（已排除 tests/tools/素材）；线上部署需用户批准后 push 触发。

## 测试状态

2026-11-17 全绿（第三层 P1 刷怪之后；第二层 `_dungeon_probe` / `_dungeon_audio_probe` 也复跑过，没被改坏）：

```powershell
$G = "E:\computerProgram2\tools\godot-4.7.2\Godot_v4.7.2-stable_win64.exe"
& $G --headless --path . --quit-after 15000 res://tests/flow_test.tscn        # FLOW_TEST: ALL PASSED
& $G --headless --path . --quit-after 50000 res://tests/_stalkerprobe.tscn    # STALKER_PROBE: ALL PASSED
& $G --headless --path . --quit-after 20000 res://tests/student_test.tscn     # BAD_FRAMES=0
& $G --headless --path . --quit-after 40000 res://tests/tutorial_test.tscn    # TUTORIAL_TEST: ALL PASSED
# —— 第三层（地狱 11~15F，本窗口）——
& $G --headless --path . --quit-after 180000 res://tests/_hell_probe.tscn     # HELL_PROBE: ALL PASSED（房型/色板/家具/学习点/安全屋 + 三 P1 刷怪 12→16 / 零人类 / 目标 36→56）
& $G --path . res://tests/_hell_shot.tscn                                      # shot_hell_11f_play / _map / shot_level_select_w3（不要 headless）
# —— 第二层（地牢 6~10F）——
& $G --headless --path . --quit-after 15000 res://tests/_fx_probe.tscn        # FX_PROBE: ALL PASSED
& $G --headless --path . --quit-after 15000 res://tests/_settings_probe.tscn  # SETTINGS_PROBE: ALL PASSED
& $G --headless --path . --quit-after 30000 res://tests/_c_ui_probe.tscn      # C_UI_PROBE: ALL PASSED
& $G --headless --path . --quit-after 30000 res://tests/_d_probe.tscn         # D_PROBE: ALL PASSED
& $G --headless --path . --quit-after 35000 res://tests/_e_probe.tscn         # E_PROBE: ALL PASSED
& $G --headless --path . --quit-after 30000 res://tests/_f_probe.tscn         # F_PROBE: ALL PASSED
& $G --headless --path . --quit-after 35000 res://tests/_g_probe.tscn         # G_PROBE: ALL PASSED
& $G --headless --path . --quit-after 30000 res://tests/_b_probe.tscn         # B_PROBE: ALL PASSED
& $G --headless --path . --quit-after 60000 res://tests/_map_probe.tscn       # MAP_PROBE: ALL PASSED（地图/相机/迷雾/小地图/套间）
& $G --headless --path . --quit-after 90000 res://tests/_big_probe.tscn       # BIG_PROBE seeds=8 failures=0（家具落位）
& $G --headless --path . --quit-after 60000 res://tests/_world_probe.tscn      # WORLD_PROBE: ALL PASSED（世界层 / 6~10F / 存档 v4）
& $G --headless --path . --quit-after 180000 res://tests/_dungeon_probe.tscn   # DUNGEON_PROBE: ALL PASSED（6~10F 区域制布局 / 安全屋 / 导航连通）
& $G --headless --path . --quit-after 120000 res://tests/_contam_probe.tscn    # CONTAM_PROBE: ALL PASSED（污染档位/倍率/来源/HUD/黑白/假标记/篡改）
& $G --path . res://tests/_contam_shot.tscn                                    # shot_contam_60 / _100 / _quiz（不要 headless）
& $G --headless --path . --quit-after 25000 res://tests/_dungeon_audio_probe.tscn  # DUNGEON_AUDIO_PROBE: ALL PASSED（第二层音频：总线/路由/污染/状态机/回退/duck/幻听/素材）
& $G --path . --resolution 1280x720 res://tests/screenshot.tscn               # 重拍 shot_*.png
& $G --path . res://tests/_dungeon_shot.tscn                                   # shot_dungeon_play / _map / shot_level_select_w1|w2（不要 headless）
& $G --path . --resolution 1280x720 res://tests/_nested_shot.tscn             # 套间三张样张
```

> 注：Godot 测试进程有时会脱离控制台，管道里拿不到输出；最稳的读法是看 `%APPDATA%\Godot\app_userdata\卷狗必须死\logs\godot.log`（历史日志会归档成 `godot<时间戳>.log`，需逐个搜）。
> 本轮踩过的坑：headless 视口只有几十像素 —— 一屏格数要按 `display/window/size/viewport_width` 算。
> 探索遮罩现在是「纹理 + 着色器」，断言请用 `fog.zone_alpha(zone)`，不要再找 ColorRect。
> 套间/走廊样张用 `tests/_nested_shot.tscn`（输出 shot_nested_parent / shot_nested_inside / shot_corridor_glow / shot_loop_passage）。
> 2026-11-07 记：`_e_probe` 有既有偶发性，首次跑曾出现 `e3/e4`（宝箱房判定），单独重跑即 ALL PASSED；不是本轮素材改动引起（2026-11-17 再次复现 4 次 1 挂，仍属时间种子偶发）。
> 2026-11-17 记：`student_test` 的 `ROOMS_VISITED` 非确定（学生巡逻选点用全局 `randf()`，`randomize()` 是时间种子），7 次 `[1,8]` / 3 次 `[1,8,3]` 都正常，退出码只看 `BAD_FRAMES=0`。
> 新增 `art/sprites/lpc/`、`art/sprites/floor/`、`art/portraits/` 后必须先 `& $G --headless --import --path .`，否则 `preload` 会报找不到资源；第三层的 `art/furniture/hell/`、`art/sprites/echo/` 与新截图同理（推完新截图跑一次 `--headless --import` 才有 `.import`）。
> 2026-11-17 记（第三层）：`study_points` **没有 `room` 字段**，判"这个学习点属于哪间房"要用房间 Rect 包含 `sp["pos"]`；`hall`（首区中庭）从第一层起就没有学习点，探针里排除 `role == "hall"`，别为探针去改一/二层行为。
> 单跑 `& $G --headless --check-only --script res://scripts/school_map.gd` 必报 `Identifier not found: GameState`（没有 autoload），属正常；要靠场景探针（`_hell_probe` / `_dungeon_probe`）验证。

## 环境

- 引擎：`E:\computerProgram2\tools\godot-4.7.2\Godot_v4.7.2-stable_win64.exe`
- 素材包：`E:\computerProgram2\JuanGouMustDie\素材\PixelSRPG-Forge-main`（本地，不入库）
- 参考库：`tools/_gen/godotarchive`（本地，不入库）
- 构建：`powershell -ExecutionPolicy Bypass -File tools\build_web.ps1`（需 `$env:GODOT`）
- 交接工具：`powershell -ExecutionPolicy Bypass -File tools\handoff.ps1`（`-Clipboard` 复制摘要；`-Start <tool> -Intent "..."` 加锁，`-End` 解锁）
