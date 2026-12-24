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
var wheel=""
var wheel_time=0.
var recenter=false
var dragging=false
var drag=Vector2.ZERO

func tick(dt:float):
	wheel_time=maxf(0.,wheel_time-dt)
	if wheel_time==0.:wheel=""

func clear_wheel():
	wheel=""
	wheel_time=0.

func end_drag():
	dragging=false
	drag=Vector2.ZERO

func release_pointer():
	pointing=false
	if cursor_hidden:
		Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
		cursor_hidden=false

func leave_canvas():
	release_pointer()
	clear_wheel()
	end_drag()
	recenter=false
	mouse_gun=false
	mouse_ui=""

func reset():
	keys.clear()
	leave_canvas()

func held(action:String)->bool:
	if action in keys.values() or (mouse_gun and action=="gun"):return true
	return (wheel!="" and action==wheel) or (action==mouse_ui and action in ["boost","brake","gun"])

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
		end_drag()
		recenter=false
		keys[code]=action
	elif action in ["boost","brake","gun"]:
		if action!="gun":clear_wheel()
		keys[code]=action
		if action=="gun":tap_gun(u.game)
	else:
		if action in ["follow","target"]:
			release_pointer()
			recenter=false
		u.game.action(action)

func tap_gun(g):
	if not g.combat or g.state!="fly":return
	var b=g.battle
	if not b.jam and b.gun_wait<=0. and b.finish_delay<=0.:
		b.fire_gun()

# Render and hit test from the same logical coordinates, even on CSS-scaled Web.
const SPEED_ACTIONS=["boost","brake","roll"]
const COMBAT_ACTIONS=["follow","target","gun","missile"]
func stick_center(u)->Vector2:
	return Vector2(u.pad+152,u.H-221.)

func button_rect(u,action:String)->Rect2:
	var x=u.pad+26.
	var y=u.H-60.
	match action:
		"boost":return Rect2(x,y,110,48)
		"brake":return Rect2(x+117,y,112,48)
		"roll":return Rect2(x+236,y,146,48)
		"follow":return Rect2(x,y-51,182,44)
		"target":return Rect2(x+189,y-51,193,44)
		"gun":return Rect2(u.W-x-364,y,176,48)
		"missile":return Rect2(u.W-x-182,y,182,48)
	return Rect2()

func ui_at(u,p:Vector2)->String:
	if u.cinematic:return "cinematic"
	for action in ["pause","hud","cinematic"]:
		if p.distance_to(u.pos(action))<39.:return action
	if u.clean:return ""
	if u.game.combat and p.distance_to(Vector2(u.pad+109,227))<78.:return "target"
	if u.game.portable.active:return ""
	for action in SPEED_ACTIONS:
		if button_rect(u,action).has_point(p):return action
	if u.game.combat:
		for action in COMBAT_ACTIONS:
			if action=="follow" and u.game.battle.rules.manual:continue
			if button_rect(u,action).has_point(p):return action
	if not u.game.controls.steer and p.distance_to(stick_center(u))<=94.:return "stick"
	return ""

func mouse_motion(u,e:InputEventMouseMotion):
	if not Rect2(0,0,u.W,u.H).has_point(e.position):
		leave_canvas()
		return
	if e.relative.is_zero_approx() and not pointing:return
	if u.held("stick"):return
	desktop=true
	if dragging:
		drag=((e.position-stick_center(u))/85.).limit_length()
		return
	if recenter:
		# Travelling back from a corner button must not immediately cancel chase.
		if absf(e.position.x-u.column)<u.W*.045 and absf(e.position.y-center(u).y)<u.H*.085:
			recenter=false
		else:return
	if not u.game.controls.steer or mouse_ui!="" or ui_at(u,e.position)!="" or moving_keys():
		release_pointer()
		return
	pointer=e.position
	pointing=true
	if not cursor_hidden:
		cursor_hidden=Input.mouse_mode==Input.MOUSE_MODE_VISIBLE
		if cursor_hidden:Input.mouse_mode=Input.MOUSE_MODE_HIDDEN

func mouse_button(u,e:InputEventMouseButton):
	var inside=Rect2(0,0,u.W,u.H).has_point(e.position)
	if e.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN,MOUSE_BUTTON_MIDDLE]:
		if not e.pressed or not inside or u.cinematic:return
		desktop=true
		if e.button_index==MOUSE_BUTTON_MIDDLE:
			u.game.action("roll")
		else:
			var command="boost" if e.button_index==MOUSE_BUTTON_WHEEL_UP else "brake"
			wheel_time=minf(.95,(wheel_time if command==wheel else 0.)+.42)
			wheel=command
		return
	if e.button_index not in [MOUSE_BUTTON_LEFT,MOUSE_BUTTON_RIGHT]:return
	var left=e.button_index==MOUSE_BUTTON_LEFT
	var primary=left!=u.game.controls.swapped
	if not e.pressed:
		if primary:mouse_gun=false
		if left and mouse_ui!="":
			var action=mouse_ui
			mouse_ui=""
			end_drag()
			if action in ["boost","brake","roll","gun","missile","stick"]:return
			if not e.canceled and inside and action==ui_at(u,e.position):
				u.game.action(action)
				recenter=action in ["follow","target"] and u.game.battle.tracking
		return
	if not inside:return
	desktop=true
	var hit=ui_at(u,e.position)
	if hit!="":
		release_pointer()
		if not left:
			if hit=="missile" and not primary:u.game.action("missile")
			elif hit=="gun" and primary:
				mouse_gun=true
				tap_gun(u.game)
			return
		mouse_ui=hit
		match hit:
			"boost","brake":clear_wheel()
			"roll","missile":u.game.action(hit)
			"gun":tap_gun(u.game)
			"stick":
				dragging=true
				drag=((e.position-stick_center(u))/85.).limit_length()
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
	if dragging:return drag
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
	for action in SPEED_ACTIONS:
		var rect=button_rect(u,action)
		var active=g.boost if action=="boost" else (g.braking if action=="brake" else g.stunt>0.)
		var title=c.key_label(action)+"  "+c.action_name(action,en)
		draw_button(u,rect,title,active,u.gold)
		if action=="roll" and active:
			u.px(Rect2(rect.position.x+5,rect.end.y-7,(rect.size.x-10)*(1.-g.stunt/g.battle.ROLL_LENGTH),4),u.mint if g.battle.roll_guard() else u.gold)
	if not c.steer:
		var o=stick_center(u)
		u.outline_plate(Rect2(o-Vector2(90,90),Vector2(180,180)),Color(u.ink,.42),u.blue)
		u.ring(o,59,u.lavender,2.)
		u.ring(o+drag*56.,19,u.mint if dragging else u.paper,4.)
		u.label("Drag" if en else "拖动",o.x,o.y+83,16,u.cream,true)
	if not g.combat:return
	var b=g.battle
	if not b.rules.manual:
		var chase=u.loc("追击中") if b.tracking else u.loc("追击")
		draw_button(u,button_rect(u,"follow"),c.key_label("follow")+"  "+chase,b.tracking,u.mint)
	draw_button(u,button_rect(u,"target"),c.key_label("target")+"  "+u.loc("换目标"),mouse_ui=="target",u.cream)
	var lock=b.lock>=1. and b.ammo>0 and b.reload<=0.
	var mcol=u.mint if lock else u.gold
	var gun_col=u.coral if b.jam else (u.mint if b.can_hit else u.cream)
	var missile=("%.1fs"%b.reload if b.reload>0. else (("LOCK" if en else "锁定") if lock else ("Missile" if en else "导弹")))+" ×"+str(b.ammo)
	for j in 2:
		var r=button_rect(u,"gun" if j==0 else "missile")
		var x=r.position.x
		var h=r.position.y+27.
		var col=gun_col if j==0 else mcol
		var active=j==0 and (held("gun") or b.firing)
		var text=u.loc("散热中" if b.jam else "机炮") if j==0 else missile
		var ratio=b.heat if j==0 else (b.lock if b.reload<=0. else 1.-b.reload/b.equipment.reload)
		u.outline_plate(r,u.ember if active else Color(u.ink,.82),col)
		u.label(mouse_label(g,j==0),x+36,h,16,u.paper,true)
		u.label(text,x+113,h,17,col,true)
		u.px(Rect2(x+12,h+8,152,4),u.blue)
		u.px(Rect2(x+12,h+8,152*clampf(ratio,0.,1.),4),col)

func draw_button(u,r:Rect2,title:String,active:bool,accent:Color):
	var center_pos=r.get_center()
	var size=clampi(int(17.*(r.size.x-12.)/maxf(1.,u.font.get_string_size(title,HORIZONTAL_ALIGNMENT_LEFT,-1,17).x)),11,17)
	u.outline_plate(r,Color("154642e6") if active else Color(u.ink,.82),accent if active else u.blue)
	u.label(title,center_pos.x,center_pos.y+6,size,accent if active else u.paper,true)
