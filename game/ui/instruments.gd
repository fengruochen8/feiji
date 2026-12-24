extends Node2D
const paper=Color("fff9ed")
const gold=Color("ffbf61")
const night=Color("101b34")
const shadow=Color(.025,.055,.14,.78)
const glass=Color(.025,.067,.16,.37)
const dim=Color(.977,.974,1.,.69)
var game
var version_text="V"+str(ProjectSettings.get_setting_with_override("application/config/version"))
var touches={}
var devices=preload("res://ui/flight_input.gd").new()
var tap_starts={}
var origin=Vector2.ZERO
var stick=Vector2.ZERO
var clean=false
var cinematic=false
var camera_hint=0.
const LANG=preload("res://ui/english.gd")

func loc(t:String)->String:
	return LANG.TEXT.get(t,t) if game.english else t

func feedback(t:String)->String:
	if game.english:
		for prefix in ["首领来袭   ","击破首领   ","机炮击落","导弹击落"]:
			if t.begins_with(prefix):return loc(prefix)+loc(t.trim_prefix(prefix))
		if t.begins_with("导弹命中"):return loc("导弹命中   -%d")%int(t.get_slice("-",1))
	return loc(t)

func language_rect():
	return Rect2(pad+52,33,170,55)

var logbook=preload("res://ui/logbook.gd").new()
var roster=preload("res://ui/roster.gd").new()
var workshop=preload("res://ui/workshop.gd").new()
var font:Font=preload("res://ui/pilot.ttf")
var W=1280.
var H=720.
var pad=0.
var column=0.

func _ready():
	get_viewport().size_changed.connect(resize_hud)
	devices.desktop=not OS.has_feature("mobile") and DisplayServer.get_name()!="headless"
	if game.web_deck:devices.desktop=bool(game.host.finePointer)
	resize_hud()
func resize_hud():
	var s=get_viewport_rect().size
	W=s.x
	H=s.y
	pad=clampf((W-1280.)*.12,0.,74.)
	if OS.has_feature("android"):
		var safe=DisplayServer.get_display_safe_area()
		var px=DisplayServer.window_get_size()
		if px.x>0 and safe.size.x>0:
			pad=maxf(pad,clampf(maxf(safe.position.x,px.x-safe.end.x)*W/px.x,0.,120.))
	column=W*.5
	reset_inputs()
	queue_redraw()

func reset_inputs():
	devices.reset()
	touches.clear()
	tap_starts.clear()
	stick=Vector2.ZERO
	origin=Vector2(164+pad,H-153)
func held(what):return touches.values().has(what) or devices.held(what)
func axes():
	var a=devices.steering(self)
	# The pointer has its own calibrated neutral zone, unlike a thumbstick.
	if devices.pointing and not devices.moving_keys() and stick.is_zero_approx():return a
	return Vector2(curve(a.x),curve(a.y))
func curve(x):
	var mag=clampf((absf(x)-.068)/.932,0.,1.)
	return signf(x)*lerpf(mag,mag*mag,.36)
func play_area():
	return Rect2(W-pad-322,H-145,264,82)
func free_area():
	return Rect2(W-pad-574,H-141,225,74)
func pos(k):
	if game.combat:
		match k:
			"gun":return Vector2(W-pad-127,H-150)
			"missile":return Vector2(W-pad-290,H-124)
			"follow":return Vector2(355+pad,H-104)
			"boost":return Vector2(W-pad-97,H-318)
			"roll":return Vector2(W-pad-215,H-298)
			"brake":return Vector2(W-pad-333,H-278)
	match k:
		"pause":return Vector2(W-pad-68,61)
		"hud":return Vector2(W-pad-153,61)
		"cinematic":return Vector2(W-pad-68,146)
		"boost":return Vector2(W-pad-127,H-156)
		"roll":return Vector2(W-pad-266,H-216)
		"brake":return Vector2(W-pad-266,H-98)
	return Vector2.ZERO
func contact_at(p):
	# Pick the closest visible plane or its red chevron. Controls take priority.
	if clean or not game.battle.rules.assisted:return ""
	var best=""
	var gap=55.
	for e in game.battle.foes:
		if not e.visible or game.cam.is_position_behind(e.pos):continue
		var pt=screen_uv(e.pos)
		if not Rect2(40,83,W-80,H-163).has_point(pt):continue
		var dist=pt.distance_to(p)
		if dist<gap:
			best="plane"+str(e.id)
			gap=dist
	return best

func hit(p):
	if menu!="":return menu_hit(p)
	if game.state=="start":
		if language_rect().has_point(p):return "lang_en" if p.x<language_rect().get_center().x else "lang_zh"
		if logbook.home_rect(self).has_point(p):
			if p.x>=logbook.home_rect(self).position.x+166:
				return "talents" if game.campaign.career.bounty()==0 and game.campaign.career.available(game.campaign.pilots)>0 else "daily"
			return "career"
		if (game.hosted or not game.saved) and logbook.status_rect(self).has_point(p):return "retry_save"
		if roster.home_rect(self).has_point(p):return "pilots"
		if workshop.home_rect(self).has_point(p):return "workshop"
		for i in 3:
			if top_action(i).grow(5).has_point(p):return ["map","hangar","options"][i]
		if difficulty_rect().grow(4).has_point(p):return "difficulty"
		if play_area().grow(12).has_point(p):return "combat"
		if free_area().grow(10).has_point(p):return "launch"
		if Rect2(free_area().position+Vector2(0,-69),Vector2(225,56)).has_point(p):return "sky"
		if not game.hosted and p.distance_to(pos("pause"))<50.:return "mute"
	elif game.state=="fly":
		if cinematic:return "cinematic"
		if p.distance_to(pos("cinematic"))<40.:return "cinematic"
		if p.distance_to(pos("pause"))<45.:return "pause"
		if p.distance_to(pos("hud"))<40.:return "hud"
		if clean:return ""
		if game.combat:
			if p.distance_to(Vector2(pad+109,227))<78.:return "target"
			if not game.portable.active:
				if p.distance_to(pos("gun"))<85.:return "gun"
				if p.distance_to(pos("missile"))<73.:return "missile"
				if p.distance_to(pos("follow"))<61.:return "target" if game.battle.rules.manual else "follow"
		if not game.portable.active:
			for k in ["boost","roll","brake"]:
				if p.distance_to(pos(k))<(79. if k=="boost" and not game.combat else 57.):return k
		if game.combat and p.distance_to(origin)>111.:
			var pick=contact_at(p)
			if pick!="":return pick
		if p.x<column and p.y>H*.29 and not held("stick"):return "stick"
	elif game.state in ["pause","crash","won","lost"]:
		if game.combat and game.state!="pause" and logbook.reward_rect(self).has_point(p):
			if p.x>column+60:return "retry_save" if game.sync_status=="failed" else "career"
			return "daily" if p.x>=column-160 else "career"
		if game.combat and game.state!="pause" and workshop.result_rect(self).has_point(p):return "workshop"
		if Rect2(column+18,H*.5+126,266,67).has_point(p):return "resume" if game.state=="pause" else ("next" if game.state=="won" else "restart")
		if Rect2(column-284,H*.5+126,270,67).has_point(p):return "restart" if game.state=="pause" else "home"
		if game.combat and game.state in ["lost","crash"] and Rect2(column-130,H*.5+208,260,55).has_point(p):return "difficulty"
		if game.state=="won" and Rect2(column-95,H*.5+208,190,54).has_point(p):return "restart"
		if game.state=="pause":
			if controls_rect().has_point(p):return "controls"
			for i in 3:
				if Rect2(column-288,H*.5-90+62*i,576,56).has_point(p):return ["safe","invert","mute"][i]
			if Rect2(column-284,H*.5+207,270,60).has_point(p):return "home"
	return ""
func _input(e):
	if e is InputEventMouseMotion:
		if game.state=="fly":devices.mouse_motion(self,e)
		return
	if e is InputEventMouseButton:
		if game.state=="fly":
			devices.mouse_button(self,e)
			return
		# Only ordinary left clicks emulate menu taps. In flight both buttons
		# are actual weapons, never a synthetic finger on the left stick.
		if e.button_index!=MOUSE_BUTTON_LEFT:return
		var click=InputEventScreenTouch.new()
		click.index=-50
		click.position=e.position
		click.pressed=e.pressed
		click.canceled=e.canceled
		devices.desktop=true
		e=click
	if e is InputEventKey:
		if not e.pressed:
			devices.keyboard(self,e)
			return
		if e.echo:return
		if menu=="controls" and game.controls.waiting!="":
			game.controls.capture(game,e)
			queue_redraw()
			return
		if e.ctrl_pressed or e.alt_pressed or e.meta_pressed:return
		if menu!="":
			if e.keycode in [KEY_ESCAPE,KEY_P]:game.action("close")
			elif menu=="career" and e.keycode in [KEY_LEFT,KEY_RIGHT]:game.action("tab"+str(posmod(logbook.page+(1 if e.keycode==KEY_RIGHT else -1),4)))
			elif menu=="career" and logbook.page==1 and e.keycode in [KEY_UP,KEY_DOWN]:game.action("track"+str(posmod(logbook.track+(1 if e.keycode==KEY_DOWN else -1),3)))
			elif menu=="career" and e.keycode==KEY_R:game.action("respec")
			elif menu=="pilots" and e.keycode in [KEY_LEFT,KEY_A,KEY_RIGHT,KEY_D]:game.action("pick1" if e.keycode in [KEY_RIGHT,KEY_D] else "pick0")
			elif e.keycode==KEY_ENTER:game.action("confirm")
			return
		if e.keycode in [KEY_ESCAPE,KEY_P]:
			if e.keycode==KEY_ESCAPE and cinematic:game.action("cinematic")
			elif game.state=="fly":game.action("pause")
			elif game.state=="pause":game.action("resume")
			elif game.state in ["crash","won","lost"]:game.action("home")
		elif e.keycode==KEY_ENTER:
			if game.state=="pause":game.action("resume")
			elif game.state=="start":game.action("combat")
			elif game.state=="won":game.action("next")
			elif game.state!="fly":game.action("restart")
		elif game.state=="fly":devices.keyboard(self,e)
		elif e.keycode==KEY_B:game.action("career")
		elif e.keycode==KEY_I and game.state=="start":game.action("pilots")
		elif e.keycode==KEY_F and game.state=="start":game.action("launch")
		elif e.keycode==KEY_R and game.state!="start":game.action("restart")
		return
	if e is InputEventScreenTouch:
		if e.pressed:
			if e.index>=0:
				devices.desktop=false
				devices.leave_canvas()
			var k=hit(e.position)
			if k=="":return
			touches[e.index]=k
			if k.begins_with("plane"):tap_starts[e.index]=e.position
			elif k=="stick":
				origin=Vector2(clampf(e.position.x,104+pad,column-92),clampf(e.position.y,H*.39,H-104))
				stick=((e.position-origin)/85.).limit_length()
			elif game.state=="fly" and k in ["roll","missile"]:game.action(k)
			elif game.state=="fly" and k=="gun" and not game.battle.jam and game.battle.gun_wait<=0. and game.battle.finish_delay<=0.:
				game.battle.fire_gun()
		else:
			var old=touches.get(e.index,"")
			touches.erase(e.index)
			if old.begins_with("plane"):
				var start=tap_starts.get(e.index,e.position)
				tap_starts.erase(e.index)
				if not e.canceled and start.distance_to(e.position)<32. and game.state=="fly" and game.combat:
					for contact in game.battle.foes:
						if "plane"+str(contact.id)==old and contact.visible:
							game.battle.focus_contact(contact)
							break
			elif old=="stick":
				stick=Vector2.ZERO
				origin=Vector2(164+pad,H-153)
			elif not e.canceled and old not in ["","roll","boost","brake","gun","missile"] and old==hit(e.position):game.action(old)
		queue_redraw()
	elif e is InputEventScreenDrag:
		if tap_starts.has(e.index) and tap_starts[e.index].x<column and not held("stick") and e.position.distance_to(tap_starts[e.index])>=32.:
			origin=tap_starts[e.index]
			tap_starts.erase(e.index)
			touches[e.index]="stick"
		if touches.get(e.index,"")=="stick":
			stick=((e.position-origin)/85.).limit_length()
			queue_redraw()

const ink=Color("10182f")
const deep=Color("172345")
const blue=Color("4f6c9f")
const lavender=Color("a9b7dd")
const cream=Color("fff0c6")
const orange=Color("ff9a42")
const ember=Color("de5547")

const TITLE_SPRITE=preload("res://ui/sky-title.png")
const GLYPHS=preload("res://ui/arcade-5x7.png")
const DIGITS="0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZ.:/-"
func letters(s,x,y,k:int,c,center=false,shade=false):
	var cursor=roundi(x-(s.length()*6-1)*k*.5 if center else x)
	var top=roundi(y-7*k)
	for digit in s:
		var idx=DIGITS.find(digit)
		if idx>=0:
			var r=Rect2(cursor,top,k*5,k*7)
			var src=Rect2(idx*6,0,5,7)
			if shade:
				draw_texture_rect_region(GLYPHS,Rect2(r.position+Vector2(k,k),r.size),src,ink)
			draw_texture_rect_region(GLYPHS,r,src,c)
		cursor+=6*k
func snap(v:Vector2,grid=2.):
	return Vector2(floor(v.x/grid)*grid,floor(v.y/grid)*grid)
func label(t,x,y,n=20,c=paper,center=false,stroke=0):
	t=loc(t)
	# Offset, square-shadow lettering keeps the supplied Chinese font legible while
	# placing it in a deliberately low-resolution UI language.
	var at=snap(Vector2(x,y),2.)
	if center:at.x-=floor(font.get_string_size(t,HORIZONTAL_ALIGNMENT_LEFT,-1,n).x*.5/2.)*2.
	if stroke>0:
		draw_string(font,at+Vector2(2,2),t,HORIZONTAL_ALIGNMENT_LEFT,-1,n,ink)
		draw_string_outline(font,at,t,HORIZONTAL_ALIGNMENT_LEFT,-1,n,stroke,shadow)
	draw_string(font,at,t,HORIZONTAL_ALIGNMENT_LEFT,-1,n,c)
func px(r:Rect2,c):
	draw_rect(Rect2(snap(r.position,2.),Vector2(ceil(r.size.x/2.)*2.,ceil(r.size.y/2.)*2.)),c)
func hline(a,b,c=dim,w=2.):
	a=snap(a,2.);b=snap(b,2.)
	draw_line(a,b,c,maxf(2.,floor(w/2.)*2.),false)
func ring(p,r,c=dim,w=2.):
	# Eight straight segments are intentionally more readable than a smooth ring.
	var prev=p+Vector2(r,0)
	for i in range(1,9):
		var now=p+Vector2(r,0).rotated(TAU*i/8.)
		hline(prev,now,c,w)
		prev=now
func plate(r:Rect2,c:Color,cut=10.):
	var a=snap(r.position,2.)
	var d=Vector2(floor(r.size.x/2.)*2.,floor(r.size.y/2.)*2.)
	cut=floor(cut/2.)*2.
	draw_colored_polygon([a+Vector2(cut,0),a+Vector2(d.x-cut,0),a+Vector2(d.x,cut),a+Vector2(d.x,d.y-cut),a+Vector2(d.x-cut,d.y),a+Vector2(cut,d.y),a+Vector2(0,d.y-cut),a+Vector2(0,cut)],c)
func outline_plate(r:Rect2,fill:Color,edge:Color=lavender):
	plate(r,fill,9)
	var p=r.position
	var d=r.size
	for i in [1.,-1.]:
		var sy=p.y if i>0. else p.y+d.y
		var sx=p.x if i>0. else p.x+d.x
		var side_color=edge if i>0 else edge.darkened(.25)
		px(Rect2(p.x+8,sy-2,d.x-16,4),side_color)
		px(Rect2(sx-2,p.y+8,4,d.y-16),side_color)
		for b in [-1.,1.]:
			var ox=p.x if b>0 else p.x+d.x
			for k in range(3):
				px(Rect2(ox+b*(8-3*k)-2,sy+i*(2+3*k)-2,4,4),side_color)
func button(r,t,on):
	outline_plate(r,orange if on else deep,cream if on else blue)
	label(t,r.get_center().x,r.get_center().y+8,25,ink if on else cream,true,0)
func arrow(a,s,c):
	hline(a+Vector2(-s,s*.66),a,c,4.)
	hline(a+Vector2(s,s*.66),a,c,4.)
func pixel_diamond(p,r,c):
	draw_colored_polygon([p+Vector2(0,-r),p+Vector2(r,0),p+Vector2(0,r),p+Vector2(-r,0)],c)
func pixel_wing(p:Vector2,scale:float,c:Color):
	# A tiny, original side-on fighter silhouette used as the UI emblem.
	var a=[Vector2(-18,-2),Vector2(-5,-5),Vector2(7,-15),Vector2(5,-3),Vector2(23,1),Vector2(5,4),Vector2(7,13),Vector2(-5,5),Vector2(-18,3)]
	var q=PackedVector2Array()
	for v in a:q.append(p+v*scale)
	draw_colored_polygon(q,c)
	px(Rect2(p+Vector2(-4,-4)*scale,Vector2(10,4)*scale),cream)
func _draw():
	if cinematic and game.state=="fly":
		if camera_hint>0.:
			outline_plate(Rect2(column-210,H-83,420,48),Color(ink,.74),blue)
			label("Tap anywhere to return" if game.english else "点击画面返回驾驶",column,H-51,22,cream,true)
		return
	if menu=="controls":
		game.controls.draw(self)
		return
	if menu=="career":
		logbook.draw(self)
		return
	if menu=="pilots":
		roster.draw(self)
		return
	if menu=="workshop":
		workshop.draw(self)
		return
	if menu=="difficulty":
		draw_menu()
		return
	match game.state:
		"start":
			if menu!="":draw_menu()
			else:title()
		"fly":dashboard()
		"pause","crash","won","lost":pause_panel()
	if not game.saved and game.state in ["fly","pause"]:label(logbook.sync_label(game),column,H-10,18,coral,true,3)
func wordmark(x,y):
	var title_text="SKY ASSAULT"
	var palette=["ffffe8","fff4be","ffdf87","ffbd58","ff983a","ff7a37","ed4f36"]
	for pass_id in 3:
		for j in title_text.length():
			var idx=DIGITS.find(title_text[j])
			if idx<0:continue
			for row in 7:
				var point=Vector2(x+j*48+(6-row)*2,y+row*12)
				var src=Rect2(idx*6,row,5,1)
				if pass_id==0:
					for offset in [Vector2(3,12),Vector2(-3,0),Vector2(3,0),Vector2(0,-4)]:
						draw_texture_rect_region(GLYPHS,Rect2(point+offset,Vector2(40,14)),src,ink)
				else:
					var tone=Color("9c3041") if pass_id==1 else Color(palette[row])
					draw_texture_rect_region(GLYPHS,Rect2(point+Vector2(0,7 if pass_id==1 else 0),Vector2(40,12)),src,tone)

func title():
	# Pixel dither fades upward, leaving the island art as the hero.
	for y in range(int(H*.49)+1,int(H),4):
		var alpha=.84*pow(maxf((y-H*.49)/(H*.51),0.),1.49)
		px(Rect2(0,y,W,4),Color(ink,alpha))
	for y in range(int(H*.55),int(H),8):
		for x2 in range(int(pad),int(W-pad),16):
			if posmod(x2/16+y/8,3)==0:px(Rect2(x2,y,4,2),Color(cream,.075))
	var x=pad+62.
	pixel_wing(Vector2(x+29,H-210),1.1,orange)
	px(Rect2(x+58,H-219,70,3),orange)
	px(Rect2(x+58,H-213,46,2),cream)
	if game.english:
		letters("PIXEL AIR COMBAT",x+140,H-201,3,cream,false,true)
		wordmark(x,H-182)
	else:
		letters("SKY ASSAULT",x+140,H-201,3,cream,false,true)
		draw_texture_rect(TITLE_SPRITE,Rect2(x-6,H-192,420,112),false)
	var lang=language_rect()
	outline_plate(lang,Color(ink,.78),lavender)
	label("EN",lang.position.x+41,lang.position.y+35,21,gold if game.english else cream,true)
	px(Rect2(lang.position.x+81,lang.position.y+15,3,25),blue)
	label("中文",lang.position.x+126,lang.position.y+35,20,gold if not game.english else cream,true)
	px(Rect2(x,H-72,350,3),orange)
	px(Rect2(x+362,H-72,28,3),cream)
	logbook.shortcut(self)
	var c=game.campaign
	label(loc("战役通关   ·   收集星级  %d / 18")%c.total_stars() if c.completed==c.ENDLESS else loc("第 %d-%d 关   /   ")%[c.chapter_index(c.stage)+1,c.stage%c.CHAPTER_SIZE+1]+loc(c.TITLES[c.stage]),x,H-43,20,cream)
	roster.entry(self)
	workshop.entry(self,workshop.home_rect(self))
	for i in 3:
		var area=top_action(i)
		outline_plate(area,Color(ink,.78),lavender)
		label([loc("选关"),loc("机库"),loc("设置")][i],area.get_center().x,area.get_center().y+8,19 if game.english else 22,cream,true)
	var sky=Rect2(free_area().position+Vector2(0,-66),Vector2(225,48))
	plate(sky,Color(ink,.76))
	label(loc(SKY_NAMES[c.free_sky])+"   >",sky.get_center().x,sky.get_center().y+8,20,cream,true)
	difficulty_button()
	var r=play_area()
	button(free_area(),loc("自由飞行"),held("launch"))
	outline_plate(r,cream if held("combat") else orange,cream)
	label((loc("战役出击") if c.completed==0 else (loc("继续战役") if c.completed<c.ENDLESS else loc("再战赤冕"))),r.get_center().x-21,r.get_center().y+10,30,ink,true,0)
	for i in 3:
		pixel_diamond(r.position+Vector2(213+i*12,41),5,ink)
	if not game.hosted:
		var m=pos("pause")
		outline_plate(Rect2(m-Vector2(29,29),Vector2(58,58)),deep,blue)
		px(Rect2(m+Vector2(-17,-5),Vector2(10,12)),cream)
		for j in range(4):px(Rect2(m+Vector2(-10+j*3,-5-j*2),Vector2(4,12+j*4)),cream)
		if game.muted:
			hline(m+Vector2(5,-9),m+Vector2(17,9),ember,3.)
			hline(m+Vector2(5,9),m+Vector2(17,-9),ember,3.)
		else:
			for d in [10.,17.]:
				hline(m+Vector2(8,-d*.55),m+Vector2(16,-d),cream,2.)
				hline(m+Vector2(8,d*.55),m+Vector2(16,d),cream,2.)
	letters(version_text,W-pad-100,H-24,2,dim,true)
func dashboard():
	var pause=pos("pause")
	var hud=pos("hud")
	var camera=pos("cinematic")
	outline_plate(Rect2(camera-Vector2(28,28),Vector2(56,56)),Color(deep,.54),blue)
	px(Rect2(camera-Vector2(8,14),Vector2(16,5)),paper)
	px(Rect2(camera-Vector2(17,10),Vector2(34,22)),paper)
	px(Rect2(camera-Vector2(14,7),Vector2(28,16)),deep)
	ring(camera+Vector2(0,1),6,mint,2.)
	outline_plate(Rect2(hud-Vector2(28,28),Vector2(56,56)),Color(deep,.54),blue)
	outline_plate(Rect2(pause-Vector2(28,28),Vector2(56,56)),deep if not clean else Color(deep,.42),blue)
	for i in [-6,6]:px(Rect2(pause+Vector2(i,-11),Vector2(4,22)),paper if not clean else dim)
	for i in [-1,1]:
		for j in [-1,1]:
			var a=hud+Vector2(i*13,j*10)
			hline(a,a-Vector2(i*9,0),dim,2.)
			hline(a,a-Vector2(0,j*7),dim,2.)
	if not clean:
		outline_plate(Rect2(26+pad,21,247,68),Color(ink,.56),Color(cream,.63))
		var x=pad+43.
		letters("SPEED",x,48,2,cream)
		letters("ALT",x+124,48,2,cream)
		letters("%03d"%roundi(game.speed*1.94384),x,78,3,paper,false,true)
		letters("KT",x+60,78,2,gold,false,true)
		px(Rect2(x+99,32,3,44),lavender)
		letters(str(roundi(game.jet.position.y)),x+124,78,3,paper,false,true)
		letters("M",x+200,78,2,gold,false,true)
		var deg=wrapf(rad_to_deg(game.heading),0.,360.)
		for i in range(-6,7):
			var tick=floori(deg/5.)+i
			var dx=(tick*5.-deg)*5.4
			if absf(dx)>146.:continue
			var h=12 if tick%3==0 else 6
			px(Rect2(column+dx-2,37,4,h),paper)
			if tick%3==0:
				var val=posmod(tick*5,360)
				var txt={0:"N",90:"E",180:"S",270:"W"}.get(val,"%03d"%val)
				letters(txt,column+dx,30,2,paper,true,true)
		pixel_diamond(Vector2(column,57),7,orange)
		var p=Vector2(column,H*.435)
		if game.combat:
			combat_display()
		else:
			for s in [-1,1]:
				hline(p+Vector2(s*9,0),p+Vector2(s*27,0),dim,2)
			ring(p,7,dim,2.)
			px(Rect2(p-Vector2(2,2),Vector2(4,4)),paper)
		if devices.desktop and not game.portable.active:
			devices.draw_panel(self)
		elif not game.portable.active:
			outline_plate(Rect2(origin-Vector2(91,91),Vector2(182,182)),Color(ink,.24),Color(paper,.53))
			for i in range(4):
				var v=Vector2.UP.rotated(i*PI*.5)
				var q=origin+v*77
				for signum in [-1,1]:hline(q,q-v*9+v.orthogonal()*signum*8,lavender,3.)
			var nub=origin+stick*66
			outline_plate(Rect2(nub-Vector2(28,28),Vector2(56,56)),Color(blue,.61),cream)
			for k in ["roll","brake","boost"]:
				var pos2=pos(k)
				var radius=64 if k=="boost" and not game.combat else 47
				var lit=held(k) or k=="roll" and game.stunt>0.
				var arrow_color=gold if k=="boost" else paper
				outline_plate(Rect2(pos2-Vector2(radius,radius),Vector2(radius*2,radius*2)),Color(ember,.84) if lit else Color(ink,.53),gold if k=="boost" else Color(paper,.68))
				if k=="boost":
					arrow(pos2+Vector2(0,-31),19,gold)
					arrow(pos2+Vector2(0,-17),19,gold)
					label(loc("加力"),pos2.x,pos2.y+30,22,cream,true,0)
				elif k=="brake":
					for s in [-1,1]:
						hline(pos2+Vector2(0,-4),pos2+Vector2(15*s,-16),arrow_color,3)
					label(loc("减速"),pos2.x,pos2.y+23,19,cream,true,0)
				else:
					var offset=pos2+Vector2(0,-11)
					ring(offset,12,cream,2.)
					pixel_diamond(offset+Vector2(-14,-4),5,cream)
					label(loc("翻滚"),pos2.x,pos2.y+25,19,cream,true,0)
					if game.combat and game.stunt>0.:
						px(Rect2(pos2.x-33,pos2.y+32,66,5),ink)
						px(Rect2(pos2.x-33,pos2.y+32,66*(1.-game.stunt/game.battle.ROLL_LENGTH),5),mint if game.battle.roll_guard() else gold)
		if game.flight_time<5.2 and not game.combat and devices.desktop and not game.portable.active:
			var help_text=("Move to steer  /  Center to level" if game.english else "移动鼠标转向  ·  回到中央平飞") if game.controls.steer else ("Drag stick or use keys" if game.english else "拖动摇杆或使用键盘")
			outline_plate(Rect2(column-190,H-67,380,36),Color(ink,.72),blue)
			label(help_text,column,H-43,18,cream,true)
		elif game.flight_time<5.2 and not game.combat:
			outline_plate(Rect2(column-238,H-67,476,36),Color(ink,.68),blue)
			label(loc("左侧滑动控制方向与升降  ·  按住加力提速"),column,H-43,18,cream,true,0)
	if game.warning!="":
		outline_plate(Rect2(column-91,95,182,34),Color(ink,.66),ember)
		label(game.warning,column,119,19,cream,true,0)
	devices.draw_pointer(self)
func pause_panel():
	for y in range(0,int(H),6):
		px(Rect2(0,y,W,6),Color(ink,.22 if posmod(y/6,2)==0 else .30))
	var cy=H/2.
	var extra=50. if game.combat and game.state!="pause" else 0.
	outline_plate(Rect2(column-354,cy-263-extra,708,533+extra),Color(ink,.96),lavender)
	for y in range(int(cy-238),int(cy+230),12):
		for x in range(int(column-325),int(column+320),24):
			if posmod(x/24+y/12,4)==0:px(Rect2(x,y,3,3),Color(cream,.08))
	if game.state=="pause":
		pixel_wing(Vector2(column-138,cy-185),1.05,orange)
		label(loc("飞行暂停"),column+37,cy-176,39,cream,true,0)
		if game.combat:label(loc(Difficulty.NAMES[game.battle.rules.level]),column+216,cy-180,19,mint,true)
		px(Rect2(column-236,cy-149,472,3),orange)
		label(loc("航程 %.1f km   ·   飞行时间 %02d:%02d")%[game.distance/1000.,int(game.flight_time/60),int(game.flight_time)%60],column,cy-126,18,lavender,true,0)
		for i in 3:
			var y=cy-90+i*62
			var a=[loc("低空保护"),loc("纵向操控"),"SFX" if game.english and game.hosted else loc("游戏音效")][i]
			var b=[loc("开启") if game.safe else loc("关闭"),loc("上推俯冲") if game.invert else loc("上推爬升"),loc("关闭") if game.muted else loc("开启")][i]
			outline_plate(Rect2(column-287,y,574,54),Color(deep,.93),blue)
			px(Rect2(column-276,y+12,5,28),orange if i==0 else lavender)
			label(a,column-251,y+35,22,cream,false,0)
			label(b+"  >",column+189,y+35,18 if game.english else 20,orange,true,0)
		button(Rect2(column-284,cy+126,270,67),loc("重新飞行"),false)
		button(Rect2(column+18,cy+126,266,67),loc("继续飞行"),true)
		label(loc("< 返回首页 >"),column-149,cy+242,19,lavender,true,0)
		controls_button()
	elif game.combat:
		debrief(cy)
	else:
		pixel_wing(Vector2(column,cy-178),1.15,ember)
		label(loc("飞行结束"),column,cy-117,45,cream,true,0)
		px(Rect2(column-198,cy-95,396,3),ember)
		label(loc("本次航程  %.2f km")%[game.distance/1000.],column,cy-45,29,orange,true,0)
		label(loc("最远航程  %.2f km")%[game.personal_best/1000.],column,cy+7,22,cream,true,0)
		label(loc("可在暂停菜单开启低空保护，再次起飞。"),column,cy+64,19,lavender,true,0)
		button(Rect2(column-284,cy+126,270,67),loc("返回首页"),false)
		button(Rect2(column+18,cy+126,266,67),loc("重新飞行"),true)


const mint=Color("79f7cd")
const coral=Color("ff6e5b")
func screen_uv(world_pos:Vector3)->Vector2:
	return game.cam.unproject_position(world_pos)*Vector2(W,H)/Vector2(game.scene_pixels.size)

func bracket(pt:Vector2,r:float,c:Color):
	var length=clampf(r*.39,10.,21.)
	for x in [-1.,1.]:
		for y in [-1.,1.]:
			var a=pt+Vector2(x*r,y*r*.74)
			for end in [a-Vector2(x*length,0),a-Vector2(0,y*length)]:
				hline(a,end,ink,6.)
				hline(a,end,c,3.)

func target_display():
	var b=game.battle
	var aim=screen_uv(game.jet.position-game.jet.basis.z*560.)
	var picked=b.selected
	var guide=false
	for e in b.foes:
		var main=e==picked
		var pt=screen_uv(e.pos)
		var visible=e.visible and not game.cam.is_position_behind(e.pos) and Rect2(40,83,W-80,H-163).has_point(pt)
		if not visible:
			if main:guide=true
			continue
		if not main:
			if b.rules.assisted:
				bracket(pt,clampf(17.+6900./maxf(e.dist,1.),24.,48.),coral)
			var top=pt+Vector2(0,-clampf(16.+5500./e.dist,18.,57.))
			for s in [-1.,1.]:
				hline(top,top+Vector2(s*9,-7),ink,8)
				hline(top,top+Vector2(s*9,-7),coral,4)
			continue
		var r=clampf(23.+11100./maxf(1.,e.dist),45. if b.rules.assisted else 33.,86.)
		if b.rules.manual and e.dist<b.rules.gun_range:
			var lead=b.intercept(game.jet.position,e.pos,e.vel,b.GUN_SPEED)
			if not game.cam.is_position_behind(lead):
				var pip=screen_uv(lead)
				var mark=mint if b.can_hit else gold
				if pt.distance_to(pip)>18.:hline(pt,pip,Color(cream,.55),2.)
				pixel_diamond(pip,10,ink)
				pixel_diamond(pip,7,mark)
				pixel_diamond(pip,3,ink)
		var locked=b.lock>=1.
		var c=mint if locked or (b.rules.assisted and b.can_hit) else (gold if b.lock>0. else coral)
		bracket(pt,r,c)
		var bar=pt+Vector2(0,-r*.74-11.)
		px(Rect2(bar-Vector2(32,4),Vector2(64,9)),ink)
		px(Rect2(bar-Vector2(30,2),Vector2(60.*e.hp/e.maxhp,5)),coral)
		var txt="LOCK" if locked else ("SCAN" if b.lock>0. else "BANDIT")
		var mid=bar+Vector2(0,-19)
		mid.y=maxf(85.,mid.y)
		plate(Rect2(mid-Vector2(75,13),Vector2(150,26)),Color(ink,.83),5.)
		letters(txt,mid.x-35,mid.y+7,2,c,true)
		letters("%dM"%roundi(e.dist),mid.x+34,mid.y+7,2,paper,true)
		if e.role in ["ace","raider","hunter"]:
			var tip=game.campaign.boss_name(b.stage) if e.role=="ace" and not b.boss.is_empty() else {"ace":loc("王牌"),"hunter":loc("猎手"),"raider":loc("护航威胁")}[e.role]
			label(tip,pt.x,pt.y+r*.74+33,17,gold,true,3)
		if b.lock>0. and not locked:
			px(Rect2(pt.x-32,pt.y+r*.74+6,64,8),ink)
			px(Rect2(pt.x-30,pt.y+r*.74+8,60*b.lock,4),gold)
		if b.hit_mark>0.:
			for s in [-1,1]:
				for t in [-1,1]:
					var a=Vector2(s,t)
					hline(pt+a*14,pt+a*23,orange,4)
	if guide:
		var delta=game.cam.basis.inverse()*(picked.pos-game.cam.position)
		var dir=Vector2(delta.x,-delta.y)
		if delta.z>0.:dir=Vector2(1. if delta.x>=0. else -1.,clampf(-delta.y/240.,-.34,.34))
		if dir.length_squared()<.1:dir=Vector2.RIGHT
		dir=dir.normalized()
		var point=Vector2(column,H*.45)+dir*Vector2(column*.67,156)
		var tip=point+dir*16.
		for s in [-1,1]:
			var edge=point-dir*4.+dir.orthogonal()*13.*s
			hline(edge,tip,ink,9.)
			hline(edge,tip,gold if b.tracking else coral,5.)
		letters("%dM"%int(picked.dist),point.x,point.y+37,2,cream,true,true)
	# The gun sight follows the nose even while the camera lags in turns.
	var sight=mint if b.can_hit else cream
	if b.hit_mark<=0.:
		# Open the sight only over a tracked aircraft. Its wings and exhaust
		# remain visible. The manual sight and lead geometry stay unchanged.
		if b.rules.assisted and not picked.is_empty() and picked.visible and aim.distance_to(screen_uv(picked.pos))<32.:
			for s in [-1.,1.]:
				var tick=aim+Vector2(0.,s*15.)
				hline(tick,tick+Vector2(0.,s*7.),ink,5.)
				hline(tick,tick+Vector2(0.,s*7.),sight,2.)
			px(Rect2(aim-Vector2(1,1),Vector2(2,2)),sight)
			return
		ring(aim,9,Color(ink,.8),4.)
		ring(aim,9,sight,2.)
		for s in [-1.,1.]:
			hline(aim+Vector2(s*15,0),aim+Vector2(s*27,0),ink,5.)
			hline(aim+Vector2(s*15,0),aim+Vector2(s*27,0),sight,2.)
		px(Rect2(aim-Vector2(2,2),Vector2(4,4)),sight)

func combat_display():
	var b=game.battle
	target_display()
	mission_hud()
	boss_display()
	var x=pad+26.
	var fraction=float(b.hull)/b.equipment.hull
	var health=mint if fraction>.35 else coral
	plate(Rect2(x,97,246,34),Color(ink,.68),6.)
	letters("HP",x+13,121,2,health)
	for i in 10:
		px(Rect2(x+49+i*15,107,12,14),blue)
		px(Rect2(x+49+i*15,107,12*clampf(fraction*10.-i,0.,1.),14),health)
	letters(str(b.hull),x+221,121,2,cream,true)
	var stat=Vector2(W-pad-330,55)
	plate(Rect2(stat-Vector2(100,25),Vector2(200,50)),Color(ink,.73))
	pixel_wing(stat+Vector2(-76,0),.69,coral)
	label(loc("击落"),stat.x-31,stat.y+7,19,cream,true)
	letters("%d/%d"%[b.kills,b.total] if b.total else str(b.kills),stat.x+40,stat.y+9,3,paper,true)
	var ready=b.lock>=1. and b.reload<=0. and b.ammo>0
	if not game.portable.active and not devices.desktop:
		var gun=pos("gun")
		var lit=coral if b.jam else (mint if b.can_hit else gold)
		var gun_fill=Color("154642e6") if b.rules.assisted and b.can_hit and not b.jam else Color(ink,.64)
		outline_plate(Rect2(gun-Vector2(72,72),Vector2(144,144)),Color(ember,.79) if held("gun") or b.firing else gun_fill,lit)
		for i in 3:
			var shell=gun+Vector2(i*14-14,-26)
			px(Rect2(shell-Vector2(4,12),Vector2(8,22)),lit)
			px(Rect2(shell-Vector2(2,16),Vector2(4,4)),lit)
			px(Rect2(shell+Vector2(-5,13),Vector2(10,3)),cream)
		label(loc("散热中") if b.jam else loc("机炮"),gun.x,gun.y+28,26,cream,true)
		px(Rect2(gun.x-49,gun.y+44,98,7),blue)
		px(Rect2(gun.x-49,gun.y+44,98*b.heat,7),coral if b.heat>.77 else gold)
		var m=pos("missile")
		var missile_color=mint if ready else (gold if b.lock>0. else lavender)
		outline_plate(Rect2(m-Vector2(60,60),Vector2(120,120)),Color("174848d8") if ready else Color(ink,.64),missile_color)
		var base=m+Vector2(-10,-23)
		hline(base+Vector2(-9,11),base+Vector2(12,-10),missile_color,7.)
		for u in [Vector2(9,1),Vector2(-1,-9)]:
			hline(base+Vector2(-6,8),base+Vector2(-6,8)+u,missile_color,4.)
		letters(str(b.ammo),m.x+22,m.y-12,3,cream,true)
		var status=loc("已锁定") if ready else (loc("锁定中") if b.lock>0. else loc("导弹"))
		if b.reload>0.:status="%.1f s"%b.reload
		if b.ammo==0:status=loc("耗尽")
		label(status,m.x,m.y+24,21,missile_color,true)
		px(Rect2(m.x-38,m.y+37,76,5),blue)
		px(Rect2(m.x-38,m.y+37,76*(b.lock if b.reload<=0. else 1.-b.reload/b.equipment.reload),5),missile_color)
		var follow=pos("follow")
		outline_plate(Rect2(follow-Vector2(53,46),Vector2(106,92)),Color("174848db") if b.tracking else Color(ink,.55),mint if b.tracking else lavender)
		ring(follow-Vector2(0,14),13,mint if b.tracking else cream,2)
		pixel_diamond(follow-Vector2(0,14),6,orange)
		label(loc("换目标") if b.rules.manual else (loc("追击中") if b.tracking else loc("追击")),follow.x,follow.y+26,20,mint if b.tracking else cream,true)
	if b.hurt>0.:
		var alpha=b.hurt/.24
		for side in [0.,W-8.]:px(Rect2(side,0,8,H),Color(coral,alpha*.7))
	if b.danger():
		plate(Rect2(column-168,H-151,336,40),Color(ink,.93))
		label(loc("导弹来袭   /   立即翻滚"),column,H-122,22,coral,true)
	elif b.notice>0. or b.incoming>0. or b.hurt>0.:
		var alert=b.hurt>0. or b.incoming>0.
		var msg=loc("敌机开火  ·  翻滚规避") if alert else feedback(b.feedback)
		plate(Rect2(column-139,H-151,278,40),Color(ink,.77))
		label(msg,column,H-123,20 if game.english else 22,coral if alert else gold,true)
	var tip=b.chase_tip()
	if devices.desktop and not game.portable.active:
		if b.danger() or b.notice>0. or b.incoming>0. or b.hurt>0.:return
		var msg=""
		if devices.recenter:
			msg="Center mouse for manual flight" if game.english else "鼠标回中可接管飞行"
		elif b.resume_chase and game.campaign.difficulty==0:
			msg="Center to resume chase" if game.english else "方向回中后恢复追击"
		elif tip!="":
			msg=(("Click Chase or press %s" if game.english else "点击追击或按 %s 恢复追击")%game.controls.key_label("follow"))
		elif b.stage==0 and b.wave==1 and b.time<11.:
			if b.can_hit and b.gun_rounds==0:
				msg=("Hold %s to fire" if game.english else "按住鼠标%s发射机炮")%devices.mouse_label(game,true)
			elif ready and b.rockets_used==0:
				msg=("Locked  /  %s to launch" if game.english else "已锁定  ·  鼠标%s发射导弹")%devices.mouse_label(game,false)
			elif not b.tracking and not b.rules.manual:
				msg=("Click Chase or press %s" if game.english else "点击追击或按 %s 开启追击")%game.controls.key_label("follow")
		if msg!="":
			plate(Rect2(column-182,H-65,364,36),Color(ink,.82))
			label(msg,column,H-40,18,cream,true)
		return
	if tip!="" and not b.danger() and not game.portable.active:
		if b.waiting<=0. and (b.stage==0 or b.time>=5.):
			plate(Rect2(column-188,H-65,376,36),Color(ink,.9))
			label(loc(tip).replace(" T "," "+game.controls.key_label("follow")+" "),column,H-40,19,mint,true)
	elif b.stage==0 and b.wave==1 and not b.foes.is_empty() and b.notice<=0. and b.incoming<=0. and b.hurt<=0.:
		var txt=""
		if b.rules.assisted:
			if b.resume_chase:txt=loc("松开摇杆后恢复追击")
			elif not b.tracking and not b.can_hit:txt=loc("点追击或直接点敌机，重新跟随")
			elif b.can_hit and b.gun_rounds==0 and not b.jam:
				txt=loc("已对准目标，按住右下角机炮") if b.time<4. or b.time>8. else loc("点红框内的敌机可切换追击目标")
			elif ready and (b.jam or not b.can_hit or b.kills>0):txt=loc("已锁定，点导弹发射")
			elif b.kills==0 and b.time<8.:txt=loc("正在自动追击，推摇杆可接管") if b.tracking else loc("点追击可重新跟随")
			elif b.time<13. and b.tracking:txt=loc("轻点其他敌机可换目标")
		elif b.rules.manual and b.time<12.:txt=loc("手动驾驶，把准星移到提前量菱形上")
		elif b.time<9.5:txt=loc("准星变绿后按住机炮") if b.time<3.3 else (loc("锁定后点击导弹发射") if b.time<6.5 else loc("点击追击跟随目标  ·  推杆接管"))
		if txt!="":
			plate(Rect2(column-190,H-65,380,36),Color(ink,.82))
			label(txt,column,H-40,20,cream,true)

func boss_display():
	var b=game.battle
	if b.boss.is_empty():return
	var c=game.campaign
	var hp=float(b.boss.get("hp",0.))
	var max_hp=maxf(1.,float(b.boss.get("maxhp",1.)))
	var phase=int(b.boss.get("phase",1))
	var chapter_accent=Color("8cddff") if c.chapter_index(b.stage)==0 else Color("ffad55")
	var accent=Color("8bbfff") if phase==2 and c.chapter_index(b.stage)==0 else (coral if phase==2 else chapter_accent)
	var r=Rect2(column-194,77,388,45)
	outline_plate(r,Color(ink,.88),accent)
	letters("BOSS",r.position.x+16,r.position.y+18,2,accent)
	label(loc(c.boss_name(b.stage)),r.position.x+87,r.position.y+20,21,cream,true,2)
	label(loc("二阶段") if phase==2 else loc("一阶段"),r.end.x-45,r.position.y+20,18,accent,true)
	for i in 12:
		var x=r.position.x+16+i*30
		px(Rect2(x,r.position.y+29,26,8),blue)
		px(Rect2(x,r.position.y+29,26*clampf(hp/max_hp*12.-i,0.,1.),8),accent)

func debrief(cy):
	var b=game.battle
	var c=game.campaign
	var win=game.state=="won"
	var survival=b.stage==c.ENDLESS
	var accent=mint if win else coral
	var msg=loc("拦截成功") if win else (loc("战机被击落") if game.state=="lost" else loc("战机坠毁"))
	if win and b.stage==c.ENDLESS-1:msg=loc("群岛战役通关")
	elif win and c.is_boss_stage(b.stage):msg=loc(c.boss_name(b.stage))+loc("已击落")
	elif not b.escort.is_empty() and b.escort.hp==0:msg=loc("护航失败")
	elif survival:msg=loc("无尽空域结算")
	label(loc(c.TITLES[b.stage])+"   /   "+c.CODE[b.stage]+"   ·   "+loc(Difficulty.NAMES[b.rules.level]),column,cy-270,20,lavender,true)
	label(msg,column,cy-216,42,cream,true)
	if win:stars(Vector2(column,cy-174),66,24,c.stars)
	else:px(Rect2(column-206,cy-178,412,4),accent)
	label(loc("击落 %d 架     /     机炮 %d     /     导弹 %d")%[b.kills,b.gun_kills,b.kills-b.gun_kills],column,cy-124,24,paper,true)
	label(loc("作战时间 %.1f 秒    ·    剩余耐久 %d")%[b.elapsed if win else b.time,b.hull],column,cy-86,21,lavender,true)
	if win:
		label(loc("目标   通关  /  耐久60以上  /  %d秒内")%c.PAR[b.stage],column,cy-48,19,cream,true)
		var note=loc("本档最快  %.1f 秒")%c.records[b.stage]
		if loc(c.freshly_unlocked)!="":note=loc("解锁涂装  ")+loc(c.freshly_unlocked)
		if b.stage==c.ENDLESS-1:note=(loc("黑金涂装  /  无尽空域已解锁") if loc(c.freshly_unlocked)!="" else loc("无尽空域已开放"))
		label(note,column,cy-12,20,accent,true)
	elif survival:label(("Wave %d    /    Mode best %d    /    Overall %d" if game.english else "第 %d 波    /    本档最高 %d 架    /    总纪录 %d 架")%[b.wave,c.survival_by_mode[c.difficulty],c.personal],column,cy-26,21,gold,true)
	else:label(loc("优先击落橙色袭击机，保护白鹭号") if not b.escort.is_empty() else (loc("手动驾驶，瞄准机炮提前量菱形") if b.rules.manual else loc("用追击辅助转向，敌机开火时翻滚规避")),column,cy-26,19,cream,true)
	roster.result(self,cy)
	button(Rect2(column-284,cy+126,270,67),loc("返回首页"),false)
	button(Rect2(column+18,cy+126,266,67),(loc("下一关") if b.stage<c.ENDLESS-1 else loc("无尽空域")) if win else loc("再次出击"),true)
	workshop.debrief(self)
	logbook.reward_line(self)
	if win:label(loc("‹  重飞本关  ›"),column,cy+242,19,lavender,true)
	else:label(loc("‹  切换难度并重试  ›"),column,cy+242,18 if game.english else 20,gold,true)

func mission_hud():
	var b=game.battle
	var c=game.campaign
	var at=Vector2(109+pad,227)
	var radar=Color(ink,.61)
	var hull_points=PackedVector2Array()
	for j in 16:hull_points.append(at+Vector2(66,0).rotated(TAU*j/16.))
	draw_colored_polygon(hull_points,radar)
	for j in 16:hline(hull_points[j],hull_points[(j+1)%16],Color(lavender,.85),2.)
	for delta in [Vector2.RIGHT,Vector2.UP]:
		hline(at-delta*59,at+delta*59,Color(lavender,.28),2.)
	hline(at,at+Vector2(25,-56),Color(mint,.43))
	hline(at,at+Vector2(-25,-56),Color(mint,.43))
	arrow(at-Vector2(0,6),10,cream)
	for foe in b.foes:
		var delta=foe.pos-game.jet.position
		var q=at+(Vector2(delta.x,delta.z).rotated(-game.heading)*.042).limit_length(53.)
		pixel_diamond(q,6,gold if foe.role in ["ace","raider"] else coral)
		if foe==b.selected:ring(q,10,paper,2.)
	if not b.escort.is_empty():
		var dr=b.escort.pos-game.jet.position
		var point=at+(Vector2(dr.x,dr.z).rotated(-game.heading)*.042).limit_length(53.)
		px(Rect2(point-Vector2(4,4),Vector2(8,8)),mint)
		if not game.cam.is_position_behind(b.escort.pos):
			var dest=screen_uv(b.escort.pos)
			if Rect2(175,116,W-328,H-333).has_point(dest):
				label(loc("白鹭"),dest.x,dest.y-36,17,mint,true,3)
		plate(Rect2(column-133,77,266,34),Color(ink,.82))
		label(loc("护航"),column-96,100,18,cream,true)
		px(Rect2(column-60,89,125,9),blue)
		px(Rect2(column-60,89,1.25*b.escort.hp,9),mint if b.escort.hp>40 else coral)
		letters(str(b.escort.hp),column+94,101,2,cream,true)
	plate(Rect2(at.x-52,282,104,29),Color(ink,.83))
	label(loc("换目标"),at.x,303,17,cream,true)
	var stat=Vector2(W-pad-330,55)
	var sub=loc("第 %d 波")%b.wave if b.stage==c.ENDLESS else loc("波次 %d/%d")%[b.wave,b.waves]
	plate(Rect2(stat.x-100,84,200,36),Color(ink,.72))
	label(sub,stat.x-45,109,18,cream,true)
	var sec=int(b.elapsed if b.elapsed>0. else b.time)
	letters("%02d:%02d"%[sec/60,sec%60],stat.x+54,109,2,mint,true)
	if b.waiting>0.:
		var alert=loc("第%d波将至")%(b.wave+1)
		if c.is_boss_stage(b.stage) and b.wave+1==b.waves:alert=loc("BOSS  %s 来袭")%loc(c.boss_name(b.stage))
		plate(Rect2(column-204,H-79,408,42),Color(ink,.84))
		label(alert+loc("   /   补充导弹并修复机体"),column,H-50,16 if game.english else 20,mint,true)
	elif b.time<5. and b.stage!=0:
		var msg=""
		if not b.escort.is_empty():msg=loc("护航优先  ·  击落橙色威胁机，保护白鹭号")
		elif c.is_boss_stage(b.stage):msg=loc("清除拦截机，迎战BOSS %s")%loc(c.boss_name(b.stage))
		elif b.stage==1:msg=loc("迎击雪岭截击机，注意侧翼增援")
		elif b.stage==3:msg=loc("突破峡湾防线，留意红色导弹预警")
		elif b.stage==4:msg=loc("暮色猎场，敌机将从侧翼突入")
		else:msg=loc("击落越多，纪录越高")
		plate(Rect2(column-215,H-70,430,38),Color(ink,.8))
		label(msg,column,H-44,19,cream,true)

const Difficulty=preload("res://combat/difficulty.gd")
const LEVEL_COLORS=[mint,Color("75cfff"),gold,coral]
var difficulty_parent=""

func difficulty_rect():
	if menu=="map":return Rect2(column-30,H*.5+143,154,68)
	if menu=="options":return Rect2(column+238,H*.5-265,226,55)
	return Rect2(play_area().position+Vector2(0,-62),Vector2(264,48))

func difficulty_button():
	var r=difficulty_rect()
	var mode=game.campaign.difficulty
	outline_plate(r,Color(ink,.87),LEVEL_COLORS[mode])
	var p=r.get_center()
	if menu=="map":
		label(loc("难度 ")+loc(Difficulty.NAMES[mode])+"  >",p.x,p.y+7,16 if game.english else 20,LEVEL_COLORS[mode],true)
		return
	label(loc("难度"),p.x-65,p.y+7,19,cream,true)
	label(loc(Difficulty.NAMES[mode]),p.x+5,p.y+8,20 if game.english else 23,LEVEL_COLORS[mode],true)
	label(">",p.x+79,p.y+7,22,cream,true)

func draw_difficulty():
	var y=H*.5
	var mode=game.campaign.difficulty
	label(loc("战斗难度"),column-242,y-225,30,cream,true)
	letters("FLIGHT   /   ASSIST",column+211,y-228,2,lavender,true)
	for i in 4:
		var r=item_rect(i)
		var p=r.get_center()
		var active=mode==i
		var accent=LEVEL_COLORS[i]
		outline_plate(r,Color("253e52") if active else deep,accent if active else blue)
		for j in 4:
			var h=10+7*j
			px(Rect2(r.position.x+25+11*j,p.y+15-h,7,h),accent if i>=j else blue)
		label(loc(Difficulty.NAMES[i]),r.position.x+89,p.y+9,22 if game.english else 27,accent)
		var left=r.position.x+(211 if game.english else 178)
		label(Difficulty.GUIDES[i],left,p.y-4,17 if game.english else 20,cream)
		label(("Victory  +%d XP" if game.english else "通关  +%d 经验")%roster.victory_xp(game.campaign.pilots,i),left,p.y+22,16,accent)
		label(loc("锁定 %.1f秒")%Difficulty.LOCK_TIMES[i],r.end.x-81,p.y+8,19,accent,true)
		if active:
			plate(Rect2(r.end.x-236,p.y-17,76,34),accent,5.)
			label(loc("已选"),r.end.x-198,p.y+7,19,ink,true)
	var note=loc("点选后立即重试本关") if game.state!="start" else loc("点选难度即可保存")
	label(note+loc("   ·   各档共享进度，用时分开记录"),column,y+232,19,lavender,true)

const SKY_NAMES=["落霞群岛","晴空雪岭","极光之夜"]
const PAINT_COLORS=[Color("f6ecd9"),Color("31ead1"),Color("ff6451"),Color("ffc353")]
var menu=""
var preview=0
func top_action(i):
	return Rect2(W-pad-68-111*(3-i)-48,33,98,55)
func item_rect(i):
	var c=game.campaign
	if menu=="difficulty":return Rect2(column-486,H*.5-177+i*96,972,81)
	if menu=="map":
		if i<c.CHAPTER_SIZE:return Rect2(column-491,H*.5-166+i*48,401,44)
		if i<c.ENDLESS:return Rect2(column-491,H*.5+14+(i-c.CHAPTER_SIZE)*50,401,44)
		return Rect2(column-491,H*.5+170,401,44)
	if menu=="options":return Rect2(column-444,H*.5-155+i*65,424,54)
	return Rect2(column-480,H*.5-135+i*77,346,66)
func confirm_rect():
	return Rect2(column+145,H*.5+142,318,70)
func close_rect():
	return Rect2(column-490,H*.5-265,130,55)
func controls_rect():
	if game.state=="pause":return Rect2(column+18,H*.5+206,266,48)
	return Rect2(column-444,H*.5+186,424,58)
func controls_button():
	var rect=controls_rect()
	outline_plate(rect,Color("153552"),mint)
	label("Mouse & keys   >" if game.english else "键鼠设置   >",rect.get_center().x,rect.get_center().y+7,20,mint,true)
func menu_hit(p):
	var c=game.campaign
	if menu=="controls":return game.controls.hit(self,p)
	if menu=="options" and controls_rect().has_point(p):return "controls"
	if close_rect().grow(10).has_point(p):return "close"
	if menu=="career":return logbook.hit(self,p)
	if menu=="pilots":return roster.hit(self,p)
	if menu=="workshop":return workshop.hit(self,p)
	if menu=="hangar" and workshop.hangar_rect(self).has_point(p):return "workshop"
	if menu in ["options","map"] and difficulty_rect().grow(4.).has_point(p):return "difficulty"
	if menu in ["map","hangar"] and confirm_rect().grow(7.).has_point(p):return "confirm"
	for i in (c.ENDLESS+1 if menu=="map" else (5 if menu=="options" else 4)):
		if item_rect(i).grow(4).has_point(p):
			if menu=="difficulty":return "level"+str(i)
			if menu=="options":return ["mute","music","gain","invert","safe"][i]
			return "pick"+str(i)
	return ""
func menu_action(k):
	var c=game.campaign
	if menu=="controls":
		game.controls.activate(game,"controls_close" if k=="close" else k)
		queue_redraw()
		return true
	if k=="controls" and (menu=="options" or (game.state=="pause" and menu=="")):
		reset_inputs()
		game.controls.activate(game,"controls_open")
		queue_redraw()
		return true
	if menu=="career":
		logbook.handle(self,k)
		queue_redraw()
		return true
	if k in ["career","daily","talents","retry_save"]:
		if menu=="" and game.state in ["start","won","lost","crash"]:
			if k=="retry_save":game.retry_profile()
			else:logbook.open(self,{"career":0,"daily":3,"talents":1}[k])
			queue_redraw()
		return true
	if menu=="pilots":
		roster.handle(self,k)
		queue_redraw()
		return true
	if k=="pilots":
		if game.state=="start" and menu=="":
			menu="pilots"
			preview=c.pilots.active
			queue_redraw()
		return true
	if menu=="workshop":
		workshop.handle(self,k)
		queue_redraw()
		return true
	if k=="workshop":
		if game.state=="start" or (game.combat and game.state in ["won","lost","crash"]):
			workshop.open(self)
			queue_redraw()
		return true
	if k=="difficulty":
		if game.state=="start" or game.combat and game.state in ["lost","crash"]:
			difficulty_parent=menu
			menu="difficulty"
			queue_redraw()
		return true
	if menu=="difficulty":
		if k.begins_with("level"):
			c.difficulty=clampi(int(k.right(1)),0,3)
			game.save_choices()
			menu=difficulty_parent
			if game.state!="start":game.action("restart")
		elif k in ["close","confirm"]:menu=difficulty_parent
		queue_redraw()
		return true
	if k=="target":
		if game.state=="fly" and game.combat:game.battle.swap_target()
		return true
	if k=="next":
		if game.state=="won" and c.stage<c.ENDLESS-1:
			c.stage+=1
			game.action("combat")
		elif game.state=="won":
			game.action("home")
			menu_action("map")
			preview=c.ENDLESS
			game.world.set_theme_id(0)
		return true
	if k in ["map","hangar","options"]:
		if game.state!="start":return true
		menu=k
		preview=c.paint if k=="hangar" else c.stage
		if k=="map":game.world.set_theme_id(c.ATMOS[preview])
		if k=="hangar":game.world.set_theme_id(0)
	elif k=="close":
		menu=""
		game.set_look(c.free_sky,c.paint)
	elif k.begins_with("pick"):
		preview=int(k.right(1))
		if menu=="map":game.world.set_theme_id(c.ATMOS[preview])
		elif menu=="hangar":game.set_look(0,preview)
	elif k=="confirm":
		if menu=="hangar" and c.paint_available(preview):
			c.paint=preview
			game.save_choices()
			menu_action("close")
		elif menu=="map" and c.available(preview):
			menu=""
			c.stage=preview
			game.action("combat")
	elif menu=="options" and k in ["gain","music","invert","safe","mute","sky"]:return false
	else:return menu!=""
	queue_redraw()
	return true

func star(center:Vector2,radius:float,lit:bool):
	var col=gold if lit else blue
	var rows=[1,1,2,6,5,4,3,4,4,3]
	var s=radius/6.
	for y in 10:
		var w=rows[y]
		if y<7:px(Rect2(center.x-w*s,center.y+(y-5)*s,2*w*s,s),col)
		else:
			var gap=(y-6)*.84
			for signum in [-1,1]:
				px(Rect2(center.x+(-4 if signum<0 else gap)*s,center.y+(y-5)*s,(4-gap)*s,s),col)
	if lit:px(Rect2(center-Vector2(2*s,s),Vector2(4*s,s)),cream)
func stars(at:Vector2,step_size:float,r:float,count:int):
	for j in 3:star(at+Vector2((j-1)*step_size,0),r,count>j)

func draw_menu():
	var c=game.campaign
	var y=H*.5
	px(Rect2(0,0,W,H),Color(ink,.16 if menu=="hangar" else .32))
	if menu=="hangar":
		outline_plate(Rect2(column-528,y-286,441,567),Color(ink,.95),blue)
	else:outline_plate(Rect2(column-528,y-286,1056,567),Color(ink,.94),blue)
	outline_plate(close_rect(),deep,blue)
	label(loc("‹  返回"),column-425,y-228,21,cream,true)
	if menu=="difficulty":
		draw_difficulty()
	elif menu=="map":
		difficulty_button()
		label(loc("群岛战役"),column-245,y-225,30,cream,true)
		letters("CAMPAIGN  /  %02d"%c.ENDLESS,column+8,y-228,2,lavender)
		star(Vector2(column+350,y-236),17,true)
		letters("%02d/%02d"%[c.total_stars(),3*c.ENDLESS],column+426,y-226,3,cream,true)
		for chapter in c.CHAPTERS.size():
			var hy=y-181 if chapter==0 else y+2
			px(Rect2(column-486,hy,390,3),gold if chapter==1 else mint)
			letters("SECTOR  %02d"%(chapter+1),column-476,hy-8,2,gold if chapter==1 else mint)
			label(c.CHAPTERS[chapter],column-329,hy-7,18,cream)
		for i in c.ENDLESS+1:
			var rect=item_rect(i)
			var middle=rect.get_center()
			var selected=i==preview
			var available=c.available(i)
			var locked=not available
			var boss=i<c.ENDLESS and c.is_boss_stage(i)
			var text=lavender if locked else (ink if selected else paper)
			plate(rect,Color("273658") if locked else (orange if selected else (Color("3a2942") if boss else deep)))
			if locked and selected:outline_plate(rect,deep,gold)
			letters("%d-%d"%[c.chapter_index(i)+1,i%c.CHAPTER_SIZE+1] if i<c.ENDLESS else "EX",middle.x-162,middle.y+8,2,text,true)
			label(loc(c.TITLES[i]),middle.x-50,middle.y+8,19 if game.english else 22,text,true)
			if locked:label(loc("BOSS锁定") if boss else loc("未解锁"),middle.x+126,middle.y+7,18,lavender,true)
			elif i<c.ENDLESS:
				var stars_at=middle+Vector2(67 if boss else 122,0)
				if selected:plate(Rect2(stars_at-Vector2(48,15),Vector2(96,30)),deep,6.)
				stars(stars_at,28,11,c.medals[i])
				if boss:letters("BOSS",middle.x+153,middle.y+8,2,ink if selected else gold,true)
			else:letters("TOP %d"%c.survival_by_mode[c.difficulty],middle.x+126,middle.y+7,2,text,true)
		var id=preview
		var available=c.available(id)
		var palette=[orange,mint,Color("9daaff")][c.ATMOS[id]]
		var left=column-30
		px(Rect2(left,y-178,490,4),palette)
		letters(c.CODE[id],left,y-140,3,palette)
		label(loc(SKY_NAMES[c.ATMOS[id]]),column+393,y-140,20,lavender,true)
		label(loc(c.TITLES[id]),left,y-85,(24 if c.is_boss_stage(id) else 30) if game.english else 40,cream)
		if id<c.ENDLESS:
			label(loc("%d 波  /  %d 架")%[c.formation(id).size(),c.count_for(id)],column+380,y-89,18 if game.english else 23,palette,true)
		var lines=loc(c.PLANS[id]).split("\n")
		if id==0 and c.difficulty<2:lines[1]=loc("已开启自动追击。按住机炮，点敌机换目标。")
		for j in 2:label(lines[j],left,y-40+34*j,18 if game.english else 21,paper)
		if id<c.ENDLESS:
			label(loc("星级目标    通关   /   耐久60以上   /   %d秒内")%c.PAR[id],left,y+56,19,gold)
			var best=loc("尚未完成") if c.records[id]<=0. else loc("%.1f 秒")%c.records[id]
			label(loc(c.Difficulty.NAMES[c.difficulty])+loc("最快    ")+best,left,y+98,19,lavender)
			if c.is_boss_stage(id):
				var boss_color=Color("8cddff") if c.chapter_index(id)==0 else gold
				plate(Rect2(column+151,y-116,140,34),boss_color,6.)
				label("BOSS  "+loc(c.boss_name(id)),column+221,y-92,15 if game.english else 19,ink,true)
			if c.legacy_times[id]>0.:label(loc("旧版 %.1f 秒")%c.legacy_times[id],column+383,y+98,17,lavender,true)
		else:label(("Mode best  %d     /     Overall  %d" if game.english else "本档最高  %d 架     /     总纪录  %d 架")%[c.survival_by_mode[c.difficulty],c.personal],left,y+73,21,gold)
		button(confirm_rect(),loc("开始出击") if available else loc("请先通过上一关"),available)
	elif menu=="hangar":
		label(loc("机库涂装"),column-220,y-225,29,cream,true)
		workshop.entry(self,workshop.hangar_rect(self))
		letters("STORMWING   /   F-01",column-482,y-166,2,lavender)
		for i in 4:
			var r=item_rect(i)
			var cy=r.get_center().y
			outline_plate(r,Color("333f61") if i==preview else deep,PAINT_COLORS[i] if i==preview else blue)
			pixel_wing(Vector2(r.position.x+42,cy),1.07,PAINT_COLORS[i])
			label(loc(c.PAINT_NAMES[i]),r.position.x+91,cy+8,24,paper)
			var status=loc("使用中") if i==c.paint else (loc("已解锁") if c.paint_available(i) else loc("第%d关解锁")%c.PAINT_UNLOCK[i])
			label(status,r.position.x+259,cy+7,18,mint if i==c.paint else lavender,true)
		label(loc("涂装不影响飞行和武器性能"),column-305,y+230,19,lavender,true)
		var allowed=c.paint_available(preview)
		button(confirm_rect(),loc("选用")+loc(c.PAINT_NAMES[preview]) if allowed else loc("通过战役解锁"),allowed)
	else:
		difficulty_button()
		label(loc("设置与操作"),column-224,y-225,30,cream,true)
		letters("PILOT   /   GUIDE",column+25,y-230,2,lavender)
		for i in 5:
			var rect=item_rect(i)
			var cy=rect.get_center().y
			var k=[("SFX" if game.english else "游戏音效") if game.hosted else loc("游戏声音"),loc("背景音乐"),loc("操纵灵敏度"),loc("纵向操控"),loc("低空保护")][i]
			var v=[loc("关闭") if game.muted else loc("开启"),loc("开启") if c.music else loc("关闭"),[loc("柔和"),loc("标准"),loc("灵敏")][c.sensitivity],loc("上推俯冲") if game.invert else loc("上推爬升"),loc("开启") if game.safe else loc("关闭")][i]
			plate(rect,deep)
			label(k,rect.position.x+20,cy+8,21,cream)
			label(v+"  >",rect.end.x-97,cy+8,18 if game.english else 20,gold,true)
		var tips=[[loc("追击"),loc(["松开摇杆后恢复追击","自动跟随，推摇杆接管","点击追击跟随目标  ·  推杆接管","现实模式需手动驾驶"][c.difficulty])],[loc("换目标"),loc("点敌机或左上雷达") if c.difficulty<2 else loc("点击左上角的圆形雷达")],[loc("机炮"),loc("准星变绿，按住连射") if c.difficulty!=3 else loc("瞄准前方的菱形提示")],[loc("导弹"),loc("保持对准%.1f秒后发射")%Difficulty.LOCK_TIMES[c.difficulty]],[loc("翻滚"),loc("规避机炮和来袭导弹")]]
		if devices.desktop:
			var input=game.controls
			var en=game.english
			tips[0][1]=input.key_label("follow")+("  /  Toggle chase" if en else "  /  开关自动追击") if c.difficulty!=3 else loc("现实模式需手动驾驶")
			tips[1][1]=input.key_label("target")+("  /  Click radar" if en else "  /  点击雷达")
			tips[2][1]=devices.mouse_label(game,true)+"  /  "+input.key_label("gun")+("  ·  Hold to fire" if en else "  ·  按住连射")
			tips[3][1]=devices.mouse_label(game,false)+"  /  "+input.key_label("missile")+("  ·  After lock" if en else "  ·  锁定后发射")
			tips[4][1]=input.key_label("roll")+(" / Middle click" if en else " / 鼠标中键翻滚")
		for j in 5:
			label(tips[j][0],column+22,y-119+65*j,21,mint)
			label(tips[j][1],column+120,y-119+65*j,18 if game.english else 20,paper)
		controls_button()
		var saved_at=("YouTube save" if game.hosted else "Local save") if game.english else ("YouTube 自动保存" if game.hosted else "本机自动保存")
		label(saved_at,column+249,y+223,19,lavender,true)
