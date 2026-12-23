extends RefCounted

# The active device only affects the HUD. Touch, mouse and keyboard keep
# independent button states, so releasing one cannot interrupt another.
var desktop=false
var keys={}
var mouse_gun=false
var pointing=false
var pointer=Vector2.ZERO
var mouse_ui=""
var cursor_hidden=false

func release_pointer():
	pointing=false
	if cursor_hidden:
		Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
		cursor_hidden=false

func leave_canvas():
	release_pointer()
	mouse_gun=false
	mouse_ui=""

func reset():
	keys.clear()
	leave_canvas()

func held(action:String)->bool:
	return (action=="gun" and mouse_gun) or action in keys.values()

func keyboard(u,event:InputEventKey):
	# Key-up must be honoured even if the mode or modifier state has changed.
	var code=event.keycode
	if not event.pressed:
		keys.erase(code)
		return
	if event.echo or event.ctrl_pressed or event.meta_pressed or event.alt_pressed:return
	var action=u.game.controls.action_for(code)
	if action=="":return
	desktop=true
	if action.begins_with("move_"):
		release_pointer()
		keys[code]=action
	elif action in ["boost","brake","gun"]:
		keys[code]=action
		if action=="gun":tap_gun(u.game)
	else:
		if action in ["follow","target"]:release_pointer()
		u.game.action(action)

func tap_gun(g):
	if not g.combat or g.state!="fly":return
	var b=g.battle
	if not b.jam and b.gun_wait<=0. and b.finish_delay<=0.:
		b.fire_gun()

func ui_at(u,p:Vector2)->String:
	if u.cinematic:return ""
	for action in ["pause","hud"]:
		if p.distance_to(u.pos(action))<36.:return action
	if u.game.combat and not u.clean:
		if p.distance_to(Vector2(u.pad+109,227))<73.:return "target"
	return ""

func mouse_motion(u,e:InputEventMouseMotion):
	if not Rect2(0,0,u.W,u.H).has_point(e.position):
		leave_canvas()
		return
	if e.relative.is_zero_approx() and not pointing:return
	desktop=true
	if not u.game.controls.steer or u.held("stick") or mouse_ui!="" or ui_at(u,e.position)!="" or moving_keys():
		release_pointer()
		return
	pointer=e.position
	pointing=true
	if not cursor_hidden and not u.cinematic:
		cursor_hidden=Input.mouse_mode==Input.MOUSE_MODE_VISIBLE
		if cursor_hidden:Input.mouse_mode=Input.MOUSE_MODE_HIDDEN

func mouse_button(u,e:InputEventMouseButton):
	if e.button_index not in [MOUSE_BUTTON_LEFT,MOUSE_BUTTON_RIGHT]:return
	var left=e.button_index==MOUSE_BUTTON_LEFT
	var primary=left!=u.game.controls.swapped
	if not e.pressed:
		if primary:mouse_gun=false
		if left and mouse_ui!="":
			var action=mouse_ui
			mouse_ui=""
			if not e.canceled and action==ui_at(u,e.position):u.game.action(action)
		return
	if not Rect2(0,0,u.W,u.H).has_point(e.position):return
	desktop=true
	var hit=ui_at(u,e.position)
	if hit!="":
		release_pointer()
		if left:mouse_ui=hit
		return
	if primary:
		mouse_gun=true
		tap_gun(u.game)
	else:u.game.action("missile")

func moving_keys()->bool:
	return held("move_left") or held("move_right") or held("move_up") or held("move_down")

func center(u)->Vector2:
	# This is the level-flight marker, independent of camera lag and bank.
	return Vector2(u.column,u.H*.435)

func steering(u)->Vector2:
	if moving_keys():
		return Vector2(float(held("move_right"))-float(held("move_left")),
			float(held("move_down"))-float(held("move_up"))).limit_length()
	if not pointing or not u.game.controls.steer or u.held("stick") or not u.stick.is_zero_approx():return u.stick
	var offset=pointer-center(u)
	# A calm band spans the sight and screen centre. Farther out gives
	# progressively more bank or elevator, never an instant heading snap.
	var x=clampf((absf(offset.x)/u.W-.026)/.31,0.,1.)
	var y=clampf((absf(offset.y)/u.H-.070)/.335,0.,1.)
	return Vector2(signf(offset.x)*x,signf(offset.y)*y).limit_length()

func mouse_label(g,gun:bool)->String:
	var left=gun!=g.controls.swapped
	if g.english:return "LMB" if left else "RMB"
	return "左键" if left else "右键"

func draw_pointer(u):
	if not pointing:return
	var p=pointer
	var a=center(u)
	var v=(p-a).normalized()
	var moving=not steering(u).is_zero_approx()
	var accent=u.gold if moving else u.mint
	if moving:
		for i in range(1,4):
			var dot=p-v*(17+7*i)
			u.px(Rect2(dot-Vector2(2,2),Vector2(4,4)),u.ink)
			u.px(Rect2(dot-Vector2(1,1),Vector2(2,2)),accent)
		u.ring(a,5,u.ink,4.)
		u.ring(a,5,u.dim,2.)
	# Hollow pointer keeps the target visible. The gun sight remains tied
	# to the nose and can lag behind the commanded turn.
	u.ring(p,11,u.ink,5.)
	u.ring(p,11,accent,2.)
	for d in [Vector2.UP,Vector2.DOWN,Vector2.LEFT,Vector2.RIGHT]:
		u.hline(p+d*8,p+d*16,u.ink,5.)
		u.hline(p+d*8,p+d*16,u.paper,2.)

func draw_panel(u):
	var g=u.game
	var c=g.controls
	var en=g.english
	var a=u.pad+26.
	var h=u.H-35.
	var left_parts=[c.key_label("boost")+("  Boost" if en else " 加速"),c.key_label("brake")+("  Brake" if en else " 减速"),c.key_label("roll")+("  Roll" if en else " 翻滚")]
	var widths=[110.,112.,146.]
	for i in 3:
		var width=widths[i]
		var lit=[g.boost,g.braking,g.stunt>0.][i]
		var col=u.gold if lit else u.paper
		u.outline_plate(Rect2(a,h-21,width,42),Color(u.ink,.76),u.gold if lit else u.blue)
		u.label(left_parts[i],a+width*.5,h+6,clampi(int(16.*(width-13.)/maxf(1.,u.font.get_string_size(left_parts[i],HORIZONTAL_ALIGNMENT_LEFT,-1,16).x)),11,16),col,true)
		if i==2 and lit:u.px(Rect2(a+5,h+13,(width-10)*(1.-g.stunt/g.battle.ROLL_LENGTH),4),u.mint if g.battle.roll_guard() else u.gold)
		a+=width+7.
	if not g.combat:return
	var b=g.battle
	var lock=b.lock>=1. and b.ammo>0 and b.reload<=0.
	var mcol=u.mint if lock else u.gold
	var gun_col=u.coral if b.jam else (u.mint if b.can_hit else u.cream)
	var missile=("%.1fs"%b.reload if b.reload>0. else (("LOCK" if en else "锁定") if lock else ("Missile" if en else "导弹")))+" ×"+str(b.ammo)
	for j in 2:
		var x=u.W-u.pad-26.-(2-j)*182.+j*6.
		var col=gun_col if j==0 else mcol
		var active=j==0 and (held("gun") or b.firing)
		var text=u.loc("散热中" if b.jam else "机炮") if j==0 else missile
		var ratio=b.heat if j==0 else (b.lock if b.reload<=0. else 1.-b.reload/b.equipment.reload)
		u.outline_plate(Rect2(x,h-27,176,48),u.ember if active else Color(u.ink,.82),col)
		u.label(mouse_label(g,j==0),x+36,h,16,u.paper,true)
		u.label(text,x+113,h,17,col,true)
		u.px(Rect2(x+12,h+8,152,4),u.blue)
		u.px(Rect2(x+12,h+8,152*clampf(ratio,0.,1.),4),col)
	var chase=u.loc("追击中") if b.tracking else u.loc("追击")
	var status=c.key_label("target")+("  Target" if en else " 换目标")
	if not b.rules.manual:status=c.key_label("follow")+"  "+chase+"    /    "+status
	u.label(status,u.pad+156,h-40,17,u.mint if b.tracking else u.cream,true,3)
