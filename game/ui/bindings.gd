extends RefCounted
## Persisted keyboard and mouse bindings. Flight and UI dispatch stay in
## instruments.gd so desktop controls do not change the mobile touch contract.

const ACTIONS=["move_left","move_right","move_up","move_down","boost","brake","roll","gun","missile","follow","target","hud","cinematic","restart"]
const DEFAULTS={
	"move_left":KEY_A,"move_right":KEY_D,"move_up":KEY_W,"move_down":KEY_S,
	"boost":KEY_E,"brake":KEY_Q,"roll":KEY_SPACE,"gun":KEY_J,"missile":KEY_K,
	"follow":KEY_T,"target":KEY_TAB,"hud":KEY_H,"cinematic":KEY_C,"restart":KEY_R
}
const RESERVED=[KEY_ESCAPE,KEY_ENTER,KEY_P,KEY_CTRL,KEY_ALT,KEY_META,KEY_F5,KEY_F11,KEY_F12,KEY_UNKNOWN]
const NAMES={
	"move_left":["左转","Turn left"],"move_right":["右转","Turn right"],
	"move_up":["上推","Stick up"],"move_down":["下推","Stick down"],
	"boost":["加速","Boost"],"brake":["减速","Brake"],"roll":["翻滚","Roll"],
	"gun":["机炮","Cannon"],"missile":["导弹","Missile"],
	"follow":["追击","Chase"],"target":["切换目标","Target"],
	"hud":["仪表","HUD"],"cinematic":["镜头","Camera"],"restart":["战斗中重飞","Restart flight"]
}

var bindings:Dictionary=DEFAULTS.duplicate()
var steer=true
var swapped=false
var waiting=""
var notice=""
var tab=0
# A virtual keyboard lets the same rebind flow work with a mouse or a touch
# screen. Every entry is still an ordinary Godot keycode, so physical keyboard
# capture, persistence and duplicate-key swapping use the exact same path.
const PICKER_PAGES=[
	[KEY_A,KEY_B,KEY_C,KEY_D,KEY_E,KEY_F],
	[KEY_G,KEY_H,KEY_I,KEY_J,KEY_K,KEY_L],
	[KEY_M,KEY_N,KEY_O,KEY_P,KEY_Q,KEY_R],
	[KEY_S,KEY_T,KEY_U,KEY_V,KEY_W,KEY_X],
	[KEY_Y,KEY_Z,KEY_SPACE,KEY_TAB,KEY_LEFT,KEY_RIGHT],
	[KEY_UP,KEY_DOWN,KEY_0,KEY_1,KEY_2,KEY_3],
	[KEY_4,KEY_5,KEY_6,KEY_7,KEY_8,KEY_9]
]
var picker_page=0

func read(cfg:ConfigFile):
	bindings=DEFAULTS.duplicate()
	var used={}
	for action in ACTIONS:
		var candidate=cfg.get_value("controls","bind_"+action,bindings[action])
		if typeof(candidate)!=TYPE_INT or candidate<=0 or reserved(candidate) or used.has(candidate):
			candidate=first_unused_default(used)
		bindings[action]=candidate
		used[candidate]=true
	var steer_setting=cfg.get_value("controls","mouse_steer",true)
	var swap_setting=cfg.get_value("controls","mouse_swap",false)
	steer=steer_setting if typeof(steer_setting)==TYPE_BOOL else true
	swapped=swap_setting if typeof(swap_setting)==TYPE_BOOL else false
	waiting=""
	notice=""

func write(cfg:ConfigFile):
	for action in ACTIONS:cfg.set_value("controls","bind_"+action,int(bindings[action]))
	cfg.set_value("controls","mouse_steer",steer)
	cfg.set_value("controls","mouse_swap",swapped)

func reserved(code:int)->bool:
	return code in RESERVED

func first_unused_default(used:Dictionary)->int:
	for action in ACTIONS:
		var code=int(DEFAULTS[action])
		if not used.has(code):return code
	return 0

func action_for(code:int)->String:
	for action in ACTIONS:
		if int(bindings.get(action,0))==code:return action
	# Arrow keys intentionally remain a second, fixed desktop option. They do
	# not occupy a rebindable slot, so a player can keep WASD and arrows active.
	match code:
		KEY_LEFT:return "move_left"
		KEY_RIGHT:return "move_right"
		KEY_UP:return "boost"
		KEY_DOWN:return "brake"
	return ""

func key_label(action:String)->String:
	return key_label_code(int(bindings.get(action,0)))

func key_label_code(code:int)->String:
	if code==KEY_SPACE:return "Space"
	return OS.get_keycode_string(code) if code>0 else "—"

func action_name(action:String,en:bool)->String:
	return NAMES.get(action,[action,action])[int(en)]

func title(action:String,en:bool)->String:
	return action_name(action,en)

func mouse_name(left:bool,en:bool)->String:
	var action="missile" if (left and swapped) or (not left and not swapped) else "gun"
	var side=("Left" if left else "Right") if en else ("左键" if left else "右键")
	return side+"  ·  "+action_name(action,en)

func page_count()->int:
	return 2

func rows()->Array:
	return ACTIONS.slice(0,7) if tab==0 else ACTIONS.slice(7,14)

func panel_rect(u)->Rect2:
	return Rect2(u.column-506,u.H*.5-280,1012,548)

func tab_rect(u,index:int)->Rect2:
	return Rect2(u.column-244+index*248,u.H*.5-198,240,42)

func row_rect(u,index:int)->Rect2:
	return Rect2(u.column-470,u.H*.5-141+index*47,550,39)

func right_rect(u,index:int)->Rect2:
	return Rect2(u.column-196,u.H*.5-141+index*47,255,39)

func steer_rect(u)->Rect2:
	return Rect2(u.column+112,u.H*.5-141,354,47)

func swap_rect(u)->Rect2:
	return Rect2(u.column+112,u.H*.5-83,354,80)

func reset_rect(u)->Rect2:
	return Rect2(u.column+112,u.H*.5+116,354,48)

func close_rect(u)->Rect2:
	return Rect2(u.column-490,u.H*.5-262,130,55)

func picker_tab_rect(u,index:int)->Rect2:
	return Rect2(u.column-474+index*137,u.H*.5-158,126,44)

func picker_key_rect(u,index:int)->Rect2:
	var col=index%3
	var row=index/3
	return Rect2(u.column-474+col*316,u.H*.5-96+row*104,292,82)

func picker_page_label(index:int,en:bool)->String:
	var keys=PICKER_PAGES[index]
	if index==4:return "Y Z · Space"
	if index==5:return "↑ ↓ · 0–3"
	var first=key_label_code(keys[0])
	var last=key_label_code(keys[-1])
	return first+"–"+last

func hit(u,p:Vector2)->String:
	if close_rect(u).grow(8).has_point(p):return "controls_cancel" if waiting!="" else "controls_close"
	if waiting!="":
		for index in PICKER_PAGES.size():
			if picker_tab_rect(u,index).grow(4).has_point(p):return "controls_key_page"+str(index)
		for index in PICKER_PAGES[picker_page].size():
			if picker_key_rect(u,index).grow(5).has_point(p):return "controls_key_"+str(PICKER_PAGES[picker_page][index])
		return ""
	for index in page_count():
		if tab_rect(u,index).has_point(p):return "controls_tab"+str(index)
	for index in rows().size():
		if row_rect(u,index).grow(4).has_point(p):return "controls_bind_"+rows()[index]
	if steer_rect(u).has_point(p):return "controls_steer"
	if swap_rect(u).has_point(p):return "controls_swap"
	if reset_rect(u).has_point(p):return "controls_reset"
	return ""

func changed(g):
	if g!=null and g.has_method("save_choices"):g.save_choices()

func activate(g,key:String):
	if key=="controls_open":
		waiting=""
		notice=""
		tab=0
		if g!=null and g.panel!=null:g.panel.menu="controls"
		return true
	if key=="controls_close":
		waiting=""
		if g!=null and g.panel!=null:
			g.panel.menu="" if g.state=="pause" else "options"
		return true
	if key=="controls_cancel":
		waiting=""
		notice="Binding cancelled"
		return true
	if key.begins_with("controls_key_page"):
		picker_page=clampi(int(key.trim_prefix("controls_key_page")),0,PICKER_PAGES.size()-1)
		return true
	if key.begins_with("controls_key_"):
		return assign_code(g,int(key.trim_prefix("controls_key_")))
	if key.begins_with("controls_tab"):
		notice=""
		tab=clampi(int(key.trim_prefix("controls_tab")),0,page_count()-1)
		waiting=""
		return true
	if key.begins_with("controls_bind_"):
		var action=key.trim_prefix("controls_bind_")
		if action in ACTIONS:
			waiting=action
			picker_page=picker_page_for(int(bindings[action]))
			notice=""
			return true
	if key in ["controls_steer","controls_swap"]:waiting=""
	if key=="controls_steer":
		steer=not steer
		notice="Mouse steering enabled" if steer else "Mouse steering disabled"
		changed(g)
		return true
	if key=="controls_swap":
		swapped=not swapped
		notice="Mouse buttons swapped" if swapped else "Mouse buttons restored"
		changed(g)
		return true
	if key=="controls_reset":
		bindings=DEFAULTS.duplicate()
		steer=true
		swapped=false
		waiting=""
		notice="Defaults restored"
		changed(g)
		return true
	return false

func capture(g,event:InputEventKey)->bool:
	if waiting=="":return false
	if not event.pressed or event.echo:return true
	if event.keycode==KEY_ESCAPE:
		waiting=""
		notice="Binding cancelled"
		return true
	if event.ctrl_pressed or event.alt_pressed or event.meta_pressed or (event.shift_pressed and event.keycode!=KEY_SHIFT):
		notice="Use one key without modifiers"
		return true
	var code=event.keycode
	if code<=0 or reserved(code):
		notice="That key is reserved"
		return true
	return assign_code(g,code)

func picker_page_for(code:int)->int:
	for index in PICKER_PAGES.size():
		if code in PICKER_PAGES[index]:return index
	return 0

func assign_code(g,code:int)->bool:
	if waiting=="" or code<=0:return false
	if reserved(code):
		notice="That key is reserved"
		return true
	# Fixed arrow alternatives only participate when explicitly assigned.
	var old=bindings.find_key(code) if code in bindings.values() else ""
	if old!="" and old!=waiting:
		var previous=int(bindings[waiting])
		bindings[waiting]=code
		bindings[old]=previous
		notice="swap:"+old
	else:
		bindings[waiting]=code
		notice="assign:"+key_label_code(code)
	waiting=""
	changed(g)
	return true

func localized_notice(en:bool)->String:
	if notice.begins_with("swap:"):return ("Swapped with " if en else "已互换键位 · ")+action_name(notice.trim_prefix("swap:"),en)
	if notice.begins_with("assign:"):return ("Assigned " if en else "已设置为 ")+notice.trim_prefix("assign:")
	if en:return notice
	return {"Defaults restored":"已恢复默认键位","Binding cancelled":"已取消设置","That key is reserved":"该按键已保留","Use one key without modifiers":"请按单个按键，不支持组合键","Mouse steering enabled":"鼠标指向飞行已开启","Mouse steering disabled":"鼠标指向飞行已关闭","Mouse buttons swapped":"鼠标左右键已互换","Mouse buttons restored":"鼠标按键已恢复"}.get(notice,notice)

func draw(u):
	var en=u.game.english
	var p=panel_rect(u)
	u.px(Rect2(0,0,u.W,u.H),Color(u.ink,.35))
	u.outline_plate(p,Color(u.ink,.97),u.blue)
	u.outline_plate(close_rect(u),u.deep,u.blue)
	u.label("‹  Back" if en else "‹  返回",u.column-425,u.H*.5-232,21,u.cream,true)
	u.label("Controls" if en else "键位与鼠标",u.column,u.H*.5-229,32,u.cream,true)
	u.letters("KEYBOARD  /  POINTER",u.column+278,u.H*.5-233,2,u.lavender,true)
	if waiting!="":
		draw_picker(u,en)
		return
	for index in page_count():
		var active=tab==index
		var tr=tab_rect(u,index)
		u.outline_plate(tr,u.mint if active else u.deep,u.mint if active else u.blue)
		u.label(("Flight" if index==0 else "Combat") if en else ("飞行" if index==0 else "作战"),tr.get_center().x,tr.get_center().y+7,20,u.ink if active else u.paper,true)
	var list=rows()
	for index in list.size():
		var action=list[index]
		var r=row_rect(u,index)
		var kr=right_rect(u,index)
		u.outline_plate(r,Color("1b304e"),u.blue)
		u.label(action_name(action,en),r.position.x+20,r.get_center().y+7,19,u.cream)
		u.outline_plate(kr,Color("142440"),u.blue)
		var value=key_label(action)
		u.label(value,kr.get_center().x,kr.get_center().y+7,18,u.mint,true)
	var sr=steer_rect(u)
	var mr=swap_rect(u)
	var rr=reset_rect(u)
	u.outline_plate(sr,Color("143943") if steer else u.deep,u.mint if steer else u.blue)
	u.label("Mouse steering" if en else "鼠标指向飞行",sr.position.x+18,sr.get_center().y+7,18,u.cream)
	var status=("ON" if steer else "OFF") if en else ("开启" if steer else "关闭")
	u.label(status+"  >",sr.end.x-56,sr.get_center().y+7,17,u.mint if steer else u.lavender,true)
	u.outline_plate(mr,u.deep,u.blue)
	for i in 2:
		u.label(mouse_name(i==0,en),mr.position.x+18,mr.position.y+33+i*27,18,u.paper)
	u.label("Swap  >" if en else "互换  >",mr.end.x-58,mr.get_center().y+7,17,u.gold,true)
	var x=sr.get_center().x
	u.label("Move away from center to turn" if en else "离中心越远，转向幅度越大",x,u.H*.5+37,17,u.cream,true)
	u.label("Center to level off" if en else "鼠标回中，恢复平飞",x,u.H*.5+65,17,u.lavender,true)
	u.label("Wheel · speed   /   Middle · roll" if en else "滚轮调速  ·  中键翻滚",x,u.H*.5+91,17,u.lavender,true)
	u.outline_plate(rr,Color("3b2938"),u.gold)
	u.label("Restore defaults" if en else "恢复默认键位",rr.get_center().x,rr.get_center().y+7,18,u.gold,true)
	var hint=("Choose a control, then tap or press a key. Duplicate keys swap." if en else "选择操作后点屏幕按键或按实体键。重复键位会自动互换。")
	if notice!="":hint=localized_notice(en)
	if not u.game.saved:hint=u.logbook.sync_label(u.game)
	u.label(hint,u.column,u.H*.5+223,17 if en else 19,u.lavender,true)

func draw_picker(u,en:bool):
	var action_name_text=action_name(waiting,en)
	u.label(("Choose a key for " if en else "为此操作选择按键 · ")+action_name_text,u.column,u.H*.5-188,23,u.cream,true)
	var help_text="Tap a key or use your keyboard. Esc cancels." if en else "点选屏幕按键，也可直接按实体键。Esc 可取消。"
	u.label(localized_notice(en) if notice!="" else help_text,u.column,u.H*.5+176,19,u.gold if notice!="" else u.lavender,true)
	for index in PICKER_PAGES.size():
		var rect=picker_tab_rect(u,index)
		var selected=index==picker_page
		u.outline_plate(rect,u.mint if selected else u.deep,u.mint if selected else u.blue)
		u.label(picker_page_label(index,en),rect.get_center().x,rect.get_center().y+7,16,u.ink if selected else u.paper,true)
	for index in PICKER_PAGES[picker_page].size():
		var code=int(PICKER_PAGES[picker_page][index])
		var rect=picker_key_rect(u,index)
		if reserved(code):
			u.outline_plate(rect,u.deep,u.blue)
			u.label("P  /  Pause" if en else "P  /  暂停保留键",rect.get_center().x,rect.get_center().y+7,18,u.lavender,true)
			continue
		var occupied=code in bindings.values() and int(bindings.get(waiting,0))!=code
		u.outline_plate(rect,Color("473a2d") if occupied else Color("143943"),u.gold if occupied else u.mint)
		u.label(key_label_code(code),rect.get_center().x,rect.get_center().y+9,26,u.gold if occupied else u.cream,true)
		if occupied:
			var old=str(bindings.find_key(code))
			u.label(("Swap · " if en else "互换 · ")+action_name(old,en),rect.get_center().x,rect.get_center().y+33,13,u.gold,true)
	var cancel=close_rect(u)
	u.outline_plate(cancel,Color("3b2938"),u.gold)
	u.label("Cancel" if en else "取消",cancel.get_center().x,cancel.get_center().y+7,18,u.gold,true)
