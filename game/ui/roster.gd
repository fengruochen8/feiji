extends RefCounted
# Flight roster: desktop, touch and the narrow Web deck share one selection.
const PANELS=[preload("res://ui/gale.png"),preload("res://ui/lark.png")]
const CALLSIGNS=["凌风","云雀"]
const EN_NAMES=["Gale","Lark"]
const TINT=[Color("70ece3"),Color("ffb466")]
const TITLES=["学员","飞行员","长机","精英","王牌"]
const RANKS=["Cadet","Pilot","Lead","Elite","Ace"]

var banners=[]

func _init():
	for art in PANELS:
		var banner=CanvasTexture.new()
		banner.diffuse_texture=art
		banner.texture_filter=CanvasItem.TEXTURE_FILTER_NEAREST
		banners.append(banner)

func callsign(u,id):
	return EN_NAMES[id] if u.game.english else CALLSIGNS[id]

func rank_name(u,level):
	var rank=int(level>=5)+int(level>=10)+int(level>=15)+int(level>=20)
	return RANKS[rank] if u.game.english else TITLES[rank]

func xp_label(p,i):
	return "%d / %d XP"%[p.progress(i),p.required(i)] if p.required(i)>0 else "MAX"

func confirm_text(u):
	if u.preview==u.game.campaign.pilots.active:return "Done" if u.game.english else "完成"
	return ("Select " if u.game.english else "选用") + callsign(u,u.preview)

func home_rect(u):
	var right=u.workshop.home_rect(u).position.x-16
	var w=minf(right-u.language_rect().end.x-16,264)
	return Rect2(right-w,33,w,55)

func card(u,i):
	return Rect2(u.column-482+i*496,u.H*.5-183,468,338)

func confirm_rect(u):
	return Rect2(u.column+178,u.H*.5+186,304,70)

func hit(u,p):
	for i in 2:
		if card(u,i).has_point(p):return "pick"+str(i)
	if confirm_rect(u).grow(6).has_point(p):return "confirm"
	return ""

func handle(u,k):
	if k in ["pick0","pick1"]:
		u.preview=int(k.right(1))
	elif k=="close":
		u.menu=""
	elif k=="confirm":
		if u.preview==u.game.campaign.pilots.active or u.game.select_pilot(u.preview):
			u.menu=""
			u.reset_inputs()

func avatar(u,x,y,side,id):
	u.draw_texture_rect_region(PANELS[id],Rect2(x,y,side,side),Rect2(48,2,56,56))

func meter(u,p,i,x,y,w,h):
	var ratio=1. if p.required(i)==0 else float(p.progress(i))/p.required(i)
	u.px(Rect2(x,y,w,h),Color("35476a"))
	if ratio>0.:u.px(Rect2(x,y,maxf(2.,floor(w*ratio)),h),TINT[i])
	if w>=240:
		for j in range(1,10):u.px(Rect2(x+w*j/10,y,2,h),Color("17223a"))

func entry(u):
	var p=u.game.campaign.pilots
	var i=p.active
	var r=home_rect(u)
	var x=r.position.x
	var y=r.position.y
	u.outline_plate(r,Color(u.ink,.88),TINT[i])
	avatar(u,x+6,y+5,46,i)
	if r.size.x<178:
		u.label("Pilots" if u.game.english else "驾驶员",r.get_center().x+23,y+35,18,u.cream,true)
		return
	var who=("Pilot   " if u.game.english else "驾驶员  ")+callsign(u,i)
	u.label(who,x+64,y+26,18,u.paper)
	u.letters("LV.%d"%p.level(i),x+64,y+47,2,TINT[i])
	meter(u,p,i,x+130,y+37,r.size.x-154,8)
	u.label("›",r.end.x-16,y+30,24,TINT[i],true)

func victory_xp(p,mode:int)->int:
	return p.VICTORY_XP+p.DIFFICULTY_XP[mode]

func draw(u):
	var p=u.game.campaign.pilots
	var en=u.game.english
	var x=u.column
	var cy=u.H*.5
	u.px(Rect2(0,0,u.W,u.H),Color(u.ink,.4))
	u.outline_plate(Rect2(x-518,cy-292,1036,586),Color("101b33fa"),u.blue)
	u.outline_plate(u.close_rect(),u.deep,u.blue)
	u.label(u.loc("‹  返回"),x-425,cy-228,21,u.cream,true)
	u.label("Pilots" if en else "驾驶员",x-326,cy-226,32,u.cream)
	u.letters("FLIGHT CREW",x-204,cy-228,2,u.lavender)
	u.label("Only the active pilot earns XP" if en else "出战驾驶员获得经验，等级独立保存",x+254,cy-230,19,u.lavender,true)
	for i in 2:
		var r=card(u,i)
		var a=r.position.x
		var b=r.position.y
		var chosen=u.preview==i
		var tint=TINT[i]
		var level=p.level(i)
		u.outline_plate(r,Color("20345a") if chosen else Color("182743"),tint if chosen else u.blue)
		u.draw_texture_rect(banners[i],Rect2(a+6,b+6,456,192),false)
		u.px(Rect2(a+6,b+198,456,4),tint if chosen else u.blue)
		if p.active==i:
			u.plate(Rect2(a+20,b+18,100,34),u.ink,5.)
			u.label("Active" if en else "出战中",a+70,b+42,18,u.mint,true)
		if chosen:
			u.plate(Rect2(a+402,b+18,42,38),tint,6.)
			u.hline(Vector2(a+412,b+36),Vector2(a+420,b+44),u.ink,5)
			u.hline(Vector2(a+420,b+44),Vector2(a+434,b+28),u.ink,5)
		u.label(callsign(u,i),a+22,b+246,32,u.paper)
		var role=(["Male","Female"] if en else ["男驾驶员","女驾驶员"])[i]
		u.label(role,a+120,b+244,18,u.lavender)
		u.letters("LV.%02d"%level,a+388,b+245,3,tint,true)
		# Rank pips have the same milestones for every pilot.
		for j in 5:
			var col=tint if level>=[1,5,10,15,20][j] else u.blue
			u.px(Rect2(a+24+j*9,b+274-j*2,6,9+j*2),col)
		u.label(rank_name(u,level),a+82,b+284,20,tint)
		var amount=xp_label(p,i)
		u.letters(amount,a+442-(amount.length()*6-1)*2,b+284,2,u.cream)
		meter(u,p,i,a+24,b+300,420,14)
	var details="Kills +%d    /    Victory +%d    /    Boss win +%d extra" if en else "击落 +%d     /     通关 +%d     /     首领关额外 +%d"
	u.label(details%[p.KILL_XP,victory_xp(p,u.game.campaign.difficulty),p.BOSS_VICTORY_XP],x-480,cy+211,19,u.cream)
	u.label("LV.20 cap   ·   Train each pilot in Career" if en else "满级 LV.20    ·    在飞行生涯中为每位驾驶员单独加点",x-480,cy+248,18,u.lavender)
	u.button(confirm_rect(u),confirm_text(u),true)
	if not u.game.saved:u.label("Could not save selection" if en else "未能保存选择",x,cy+282,17,u.coral,true)

func result(u,cy):
	var p=u.game.campaign.pilots
	var i=p.active
	var lv=p.level(i)
	var a=u.column-280.
	var b=cy+35
	u.plate(Rect2(a-4,b,568,68),Color("203152"),6.)
	avatar(u,a+2,b+6,56,i)
	var status=callsign(u,i)+"    LV.%d"%lv
	u.label(status,a+72,b+29,20,u.paper)
	if lv>p.before_level:
		u.label("LEVEL UP" if u.game.english else "等级提升",a+288,b+29,18,u.gold,true)
	u.label("+%d XP"%p.earned if p.earned>0 else ("MAX" if lv==p.MAX_LEVEL else "0 XP"),a+477,b+29,19,TINT[i],true)
	meter(u,p,i,a+72,b+44,310,10)
	u.label(xp_label(p,i),a+477,b+56,15,u.lavender,true)
