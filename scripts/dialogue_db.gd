class_name DialogueDb
extends RefCounted

## 说话人 -> 对话头像；主角使用新版立绘裁切，其余角色沿用像素头像。
## 新增可对话角色时在这里登记；条目自带 portrait 时以条目为准。
const PORTRAITS := {
	"主角": preload("res://art/portraits/player_gpt_v3.png"),
	"我": preload("res://art/portraits/player_gpt_v3.png"),
	"卷狗": preload("res://art/portraits/juan_gpt.png"),
	"同桌": preload("res://art/portraits/student_gpt.png"),
	"学生": preload("res://art/portraits/student_gpt.png"),
	"老师": preload("res://art/portraits/teacher_gpt.png"),
	"保安": preload("res://art/portraits/guard_gpt.png"),
	"暴君": preload("res://art/portraits/tyrant_gpt.png"),
	"三角头": preload("res://art/portraits/pyramid_head.png"),
}

static func _line(speaker: String, text: String, flag: String = "") -> DialogueLine:
	var line := DialogueLine.new()
	line.speaker = speaker
	line.text = text
	line.flag = flag
	return line

static func make(id: String, entries: Array) -> DialogueData:
	var data := DialogueData.new()
	data.id = id
	for e in entries:
		var line := DialogueLine.new()
		line.speaker = String(e.get("speaker", ""))
		line.text = String(e.get("text", ""))
		line.flag = String(e.get("flag", ""))
		line.on_left = bool(e.get("on_left", false))
		if e.has("portrait"):
			line.portrait = e["portrait"]
		elif PORTRAITS.has(line.speaker):
			line.portrait = PORTRAITS[line.speaker]
		data.lines.append(line)
	return data

static func level_tip(level: int) -> DialogueData:
	match level:
		1:
			return null
		2:
			return make("level_2_tip", [
				{"speaker": "同桌", "text": "巡查开始记巡逻路线了，别在一个房间待太久。"},
				{"speaker": "同桌", "text": "离开房间超过半分钟，里面的东西……会忘掉你。"},
			])
		3:
			return make("level_3_tip", [
				{"speaker": "广播", "text": "警告三次，本层作废。老师已经把你的名字写进小本子了。"},
			])
		4:
			return make("level_4_tip", [
				{"speaker": "???", "text": "四楼有东西在模仿学生。听到翻书声变快，就别回头。"},
			])
		5:
			return make("level_5_tip", [
				{"speaker": "???", "text": "楼梯尽头那位，已经等了你很久。"},
				{"speaker": "???", "text": "这一层，别答题。跑。"},
			])
	return null

static func tutorial() -> DialogueData:
	return make("tutorial", [
		{"speaker": "系统", "text": "WASD 移动，Shift 冲刺，F 学习/答题，E 开门。"},
		{"speaker": "系统", "text": "Q 发动主攻击；其他道具点击快捷栏使用。ESC 暂停。活下去，然后往上爬。"},
	])
