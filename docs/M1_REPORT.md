# Foldmark — M1 垂直切片验证记录

日期：2026-12-23  
范围：10 个 M0 关卡的可玩 Godot 4.8 垂直切片（仅本地原型，未导出 iOS、未创建 ASC 记录）

## 已验证事实

1. **规则测试**：`tests/test_rules.gd` 运行通过，`checks=138 fails=0`。
   - 覆盖起始状态、左右折、非法超长折、等长双向、层序反转、孔位合并、通关判定；
   - 10 个关卡逐个验证：样例解合法、通关、求解器最短步数等于 par、提示为合法且最优的下一折；
   - M0 关卡总 par 为 26 折。

2. **界面全流程测试**：`tests/smoke_ui.gd` 在 xvfb 360×640 下运行通过，`checks=75 fails=0`。
   - 启动进入第 1 关；Undo/Reset/Hint/Next 按钮存在且状态正确；
   - 真实 `_gui_input` 鼠标按下/抬起折痕可完成第 1 关；
   - 右拖折左侧、反方向拖拽被拒绝、等长时点左侧折左均通过；
   - 非法超长折被拒绝并显示提示；
   - Undo 可恢复未解状态；Reset 清空步数与提示；
   - 10 个关卡全部通过正式折纸路径通关，`Next Fold` 从第 10 关回到第 1 关；
   - 本地存档写入 10 个已解关卡，并记录最佳折数；
   - Toast 淡出计时正常。

3. **截图**：`tools/capture_shots.gd` 输出 5 张 360×640 截图，`image_fails=0`。
   - `shots/01_level01.png`（首屏）
   - `shots/02_level03_hint.png`（提示箭头 + TAP TO FOLD 徽章）
   - `shots/03_level07_mid.png`（折叠中层叠）
   - `shots/04_level01_solved.png`（红线、ALIGNED 印章、Next Fold）
   - `shots/05_level10_solved.png`（最深 M0 关通关）

4. **输入与可逆性**
   - 点击折痕：唯一合法方向时自动折较短侧；等长时点折痕左侧折左、右侧折右；
   - 拖动折痕 ≥16 px：右拖折左侧，左拖折右侧；
   - 错误方向/超长侧会提示 `That side is too long to fold.`；
   - Undo 无限回退，Reset 回到本关起点，Hint 只在当前状态上高亮一条最短解折法。

## 尚未完成（不要写成已通过）

- **G5-8**：5 秒首屏人测仍需至少 5 名未看过方案的人，≥4/5 说出“折纸让孔重合”；
- **G5-3**：200 px 缩略图人工复核；
- **G5-2**：双种子窗口（0–99 / 9000–9099）尚未在 Godot 中执行；
- **G5-4**：15–30 秒预览未做；
- **G5-5**：Daily Fold、本地倒计时/通知未做；
- **M2 内容**：90 关难度带、10–14 格或偏移孔位尚未设计；
- **音频**：尚未接入音效；
- **G5-1**：等 G4 上线后的真实 ASC 数据，再校准难度与价格；
- **平台阶段**：iOS 导出预设、Xcode 27 归档、GitHub/Pages、ASC 元数据均未开始；
- **正式名称**：`Foldmark` 仅为工作名，ASC 名称未查重。

## 复跑命令

```bash
cd /home/user/Doubao/chats/38459585081558274/Foldmark
/home/user/.tools/godot/Godot_v4.8-stable_linux.x86_64 --headless --path . --script tests/test_rules.gd
xvfb-run -a /home/user/.tools/godot/Godot_v4.8-stable_linux.x86_64 --path . --resolution 360x640 --script tests/smoke_ui.gd
xvfb-run -a /home/user/.tools/godot/Godot_v4.8-stable_linux.x86_64 --path . --resolution 360x640 --script tools/capture_shots.gd
```