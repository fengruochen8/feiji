extends RefCounted

# The workshop uses the live, separate aircraft viewport. No changes to the
# world camera or the active sortie are needed to view a modification.
const LABELS=["单发伤害","弹头伤害","单发产热","耐久上限","加力速度","波间修复"]
const DETAILS=[
	"提升机炮每发伤害，近距离点射更有效。",
	"增强导弹威力，同时缩短再次发射的间隔。",
	"降低机炮热量积累，延长连续射击时间。",
	"提升出击耐久上限，能承受更多伤害。",
	"提升加力速度和加速度，巡航速度不变。",
	"每波增援抵达时，额外恢复机体耐久。"
]
const AMBER=Color("ffbc64")
const FROST=Color("78e7e0")
const GRID=Color("34557c")
var selected=0
var parent_menu=""
var last_buy=-1000
var message=""

func home_rect(u):
	return Rect2(u.top_action(0).position-Vector2(208,0),Vector2(194,55))

func hangar_rect(u):
	return Rect2(u.column+259,u.H*.5-265,215,55)

func result_rect(u):
	return Rect2(u.column-303,u.H*.5+211,152,46)

func tab_rect(u,i):
	return Rect2(u.column-490+220*i,u.H*.5-178,208,58)

func row_rect(u,i):
	return Rect2(u.column-490,u.H*.5-100+i*103,428,90)

func buy_rect(u):
	return Rect2(u.column-18,u.H*.5+170,506,74)

func open(u):
	parent_menu=u.menu
	u.menu="workshop"
	message=""
	u.game.jet.set_livery(u.game.campaign.paint)
	u.game.jet.wingbat.visible=false
	u.game.fighter.visible=false
	# Idle thrust keeps both exhausts visible even after a full-boost finish.
	for plume in u.game.jet.exhausts:plume.set_shader_parameter("thrust",.14)

func hit(u,p):
	for i in 2:
		if tab_rect(u,i).has_point(p):return "category"+str(i)
	for i in 3:
		if row_rect(u,i).has_point(p):return "part"+str(i)
	if buy_rect(u).has_point(p):return "upgrade"+str(selected)
	return ""

func handle(u,key):
	var g=u.game
	var gear=g.campaign.gear
	if key=="close":
		u.menu=parent_menu
		g.fighter.visible=true
		g.apply_pose(0.)
		if u.menu=="hangar":g.set_look(0,u.preview)
	elif key.begins_with("category"):
		var group=int(key.right(1))
		if selected/3!=group:
			selected=group*3
			message=""
	elif key.begins_with("part"):
		selected=(selected/3)*3+int(key.right(1))
		message=""
	elif key=="confirm" or key=="upgrade"+str(selected):
		var now=Time.get_ticks_msec()
		if now-last_buy<450 or gear.price(selected)==0 or gear.price(selected)>gear.points:return
		last_buy=now
		if g.buy_part(selected):
			message=u.loc("已升级至 LV.%d")%gear.levels[selected]
		else:message="未能保存，本次未扣点"

func credit(u,at):
	u.plate(Rect2(at-Vector2(13,13),Vector2(26,26)),Color("b66537"),6.)
	u.plate(Rect2(at-Vector2(13,15),Vector2(26,24)),AMBER,6.)
	u.plate(Rect2(at-Vector2(9,11),Vector2(18,16)),Color("e48736"),4.)
	u.px(Rect2(at-Vector2(3,9),Vector2(6,12)),u.cream)

func entry(u,area):
	var gear=u.game.campaign.gear
	u.outline_plate(area,Color(u.ink,.91),AMBER)
	var p=area.get_center()
	u.label("改装",area.position.x+15,p.y+8,19 if u.game.english else 22,u.cream)
	credit(u,Vector2(area.position.x+84,p.y+3))
	var scale=1 if gear.points>999999 else 2
	u.letters(str(gear.points),area.position.x+area.size.x*.73,p.y+4*scale,scale,AMBER,true)

func debrief(u):
	var gear=u.game.campaign.gear
	var r=result_rect(u)
	u.outline_plate(r,u.deep,AMBER)
	u.label("改装  >",r.get_center().x,r.get_center().y+8,20,AMBER,true)
	var x=u.column+202
	credit(u,Vector2(x-46,r.get_center().y+2))
	u.label("+%d"%gear.earned,x+22,r.get_center().y+8,22,AMBER,true)

func module_icon(u,part,p,c):
	var light=u.paper
	var dark=u.blue
	match part:
		0:
			for i in 3:
				var a=p+Vector2((i-1)*14,abs(i-1)*5-2)
				u.px(Rect2(a.x-5,a.y-12,10,27),c)
				u.px(Rect2(a.x-3,a.y-17,6,6),light)
				u.px(Rect2(a.x-1,a.y-20,2,4),light)
				u.px(Rect2(a.x-5,a.y+6,10,4),dark)
		1:
			var dir=Vector2(1,-1)
			u.hline(p-dir*14,p+dir*16,c,10.)
			u.hline(p+dir*11,p+dir*18,light,6.)
			for s in [Vector2(0,1),Vector2(-1,0)]:
				u.hline(p-dir*6,p-dir*5+s*12,c,5.)
			u.hline(p-dir*17,p-dir*21,light,4.)
		2:
			for i in 3:
				var x=p.x+i*14-14
				u.hline(Vector2(x,p.y-20),Vector2(x,p.y+8),c,6.)
				u.hline(Vector2(x-6,p.y-10),Vector2(x,p.y-18),light,4.)
			u.px(Rect2(p.x-22,p.y+13,44,5),c)
			u.px(Rect2(p.x-15,p.y+21,30,3),dark)
		3:
			for i in 2:
				var s=1.-.30*i
				var pts=PackedVector2Array()
				for a in [Vector2(-20,-16),Vector2(0,-21),Vector2(20,-16),Vector2(20,4),Vector2(12,15),Vector2(0,23),Vector2(-12,15),Vector2(-20,4)]:
					pts.append(p+a*s)
				u.draw_colored_polygon(pts,c if i==0 else u.deep)
			u.pixel_diamond(p,9,light)
		4:
			for i in 2:
				var x=p.x+i*22-11
				u.plate(Rect2(x-9,p.y-21,18,29),c,4.)
				u.px(Rect2(x-9,p.y-5,18,5),dark)
				u.px(Rect2(x-5,p.y+11,10,6),light)
				u.px(Rect2(x-2,p.y+17,4,6),c)
		5:
			u.ring(p,23,c,4)
			u.px(Rect2(p.x-5,p.y-14,10,28),light)
			u.px(Rect2(p.x-14,p.y-5,28,10),light)

func stat_text(u,gear,part,level):
	var v=gear.performance(part,level)
	match part:
		0:return "%.1f"%v
		1:return u.loc("%d / %.2f秒")%[v,gear.reload_time(level)]
		2:return "%d%%"%v
		3:return "%d HP"%v
		4:return "%d m/s"%v
	return "+%d HP"%v

func schematic(u,rect,accent):
	var c=u.game.campaign
	u.plate(rect,Color("162b4a"))
	var p=rect.get_center()
	for x in range(-9,10):
		u.hline(p+Vector2(x*26,-100),p+Vector2(x*26,100),Color(GRID,.38),1.)
	for y in range(-4,5):
		u.hline(p+Vector2(-244,y*24),p+Vector2(244,y*24),Color(GRID,.38),1.)
	for x in [-1,1]:
		for y in [-1,1]:
			var corner=p+Vector2(249*x,108*y)
			u.hline(corner,corner-Vector2(x*18,0),accent,3.)
			u.hline(corner,corner-Vector2(0,y*16),accent,3.)
	u.ring(p,87,Color(accent,.2),2.)
	u.ring(p,68,Color(accent,.15),2.)
	u.letters("F-01",p.x-224,p.y-70,2,accent)
	u.label(c.PAINT_NAMES[c.paint],p.x-224,p.y-43,18,u.lavender)
	var size=Vector2(u.game.plane_pixels.size)
	var scale=2.*180./size.y
	var extent=rect.size/scale
	var source=Rect2(((size-extent)*.5+Vector2(0,6./(scale*.5))).round(),extent)
	u.draw_texture_rect_region(u.game.plane_pixels.get_texture(),rect,source)
	if message!="":
		var color=u.mint if u.game.saved else u.coral
		u.plate(Rect2(p.x+53,p.y+56,181,36),u.ink,6.)
		u.label(message,p.x+143,p.y+81,17,color,true)

func draw(u):
	var y=u.H*.5
	var x=u.column
	var gear=u.game.campaign.gear
	var tab=selected/3
	var color=AMBER if tab==0 else FROST
	u.px(Rect2(0,0,u.W,u.H),Color(u.ink,.39))
	u.outline_plate(Rect2(x-528,y-286,1056,567),Color(u.ink,.97),u.blue)
	u.outline_plate(u.close_rect(),u.deep,u.blue)
	u.label("‹  返回",x-425,y-228,21,u.cream,true)
	u.label("战机改装",x-320,y-225,30,u.cream)
	u.letters("F-01  /  WORKSHOP",x-152,y-227,2,u.lavender)
	credit(u,Vector2(x+246,y-236))
	u.label("改装点",x+270,y-228,20,u.cream)
	var scale=3 if gear.points<=999999 else 2
	var balance=str(gear.points)
	u.letters(balance,x+482-(balance.length()*6-1)*scale,y-226,scale,AMBER)
	u.px(Rect2(x-490,y-199,978,2),u.blue)
	for i in 2:
		var r=tab_rect(u,i)
		var active=tab==i
		u.outline_plate(r,color if active else u.deep,color if active else u.blue)
		u.label("武器升级" if i==0 else "机甲升级",r.get_center().x,r.get_center().y+8,23,u.ink if active else u.cream,true)
	for i in 3:
		var id=tab*3+i
		var r=row_rect(u,i)
		var center=r.get_center()
		var picked=id==selected
		var level=gear.levels[id]
		var accent=color if picked else u.lavender
		var left=r.position.x
		u.outline_plate(r,(Color("3c3041") if tab==0 else Color("15384b")) if picked else u.deep,accent if picked else Color("354e75"))
		var badge=Vector2(left+49,center.y)
		u.plate(Rect2(badge-Vector2(32,32),Vector2(64,64)),Color(u.ink,.82),8.)
		module_icon(u,id,badge,accent)
		u.label(gear.NAMES[id],left+102,center.y-4,24,u.paper)
		for n in gear.MAX_LEVEL:
			u.px(Rect2(left+103+n*36,center.y+14,30,8),color if level>n else Color("486084"))
		u.letters("LV.%d"%level,left+365,center.y+9,3,accent,true)
	u.label("战役结算和无尽模式击落均可获得改装点",x-276,y+240,18,u.lavender,true)
	schematic(u,Rect2(x-18,y-178,506,220),color)
	var rank=gear.levels[selected]
	var cost=gear.price(selected)
	var maxed=rank>=gear.MAX_LEVEL
	var left=x-18.
	var line_title=LABELS[selected]
	if selected==1:line_title="伤害 / 冷却"
	u.label(line_title,left,y+88,20,u.lavender)
	u.label(stat_text(u,gear,selected,rank),left+218,y+88,22,u.paper,true)
	if not maxed:
		var a=Vector2(left+308,y+80)
		u.hline(a-Vector2(12,0),a+Vector2(12,0),color,4.)
		for side in [-1,1]:u.hline(a+Vector2(12,0),a+Vector2(4,side*8),color,4.)
		u.label(stat_text(u,gear,selected,rank+1),left+413,y+88,22,color,true)
	else:u.label("满级",left+413,y+88,22,color,true)
	var description=DETAILS[selected]
	if selected==4:description=u.loc("加速度 %d m/s²，提升加力表现，巡航速度不变。")%gear.boost_acceleration(rank)
	u.label(description,left,y+132,17 if u.game.english else 19,u.cream)
	var button=buy_rect(u)
	var at=button.get_center()
	if maxed or gear.points<cost:
		u.outline_plate(button,u.deep,u.blue)
		u.label("已达最高等级  LV.5" if maxed else u.loc("升级需 %d 点    ·    还差 %d 点")%[cost,cost-gear.points],at.x,at.y+9,23,u.lavender,true)
	else:
		u.outline_plate(button,color,u.cream)
		u.label(u.loc("升级到 LV.%d")%(rank+1),at.x-90,at.y+9,25,u.ink,true)
		u.px(Rect2(at.x+23,at.y-17,2,34),Color(u.ink,.35))
		u.label(u.loc("%d 改装点")%cost,at.x+125,at.y+9,23,u.ink,true)
	if not u.game.saved:u.label("本次进度未能保存",x,u.H-12,18,u.coral,true,3)
