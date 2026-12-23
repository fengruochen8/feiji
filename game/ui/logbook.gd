extends RefCounted
# Shared controller for the landscape logbook and the portrait Playables deck.
const TABS=[["个人档案","Profile"],["天赋技能","Talents"],["勋章墙","Medals"],["每日挑战","Daily"]]
const BRANCH=[["冷却气流","Coolant"],["快速装填","Reload"],["强化防护","Armor"]]
const COLORS=[Color("72ede5"),Color("ffb061"),Color("aeb5ff")]
const MEDALS=[
	["初露锋芒","First strike","首次击落","First kill"],
	["三星航线","Star trail","累计 3 颗星","Earn 3 stars"],
	["完美返航","Untouched","无伤通关","Flawless win"],
	["逐光猎手","Seeker","导弹击落 10 架","10 missile kills"],
	["机炮专家","Gunslinger","机炮击落 50 架","50 cannon kills"],
	["双王陨落","Kingslayer","击败两位首领","Beat both bosses"],
	["展翅高飞","Wings up","任一驾驶员 5 级","Reach level 5"],
	["百战王牌","Centurion","累计击落 100 架","100 kills"]
]
const TASKS={"kills":["击落 %d 架敌机","Destroy %d enemies"],"wins":["通关 %d 次","Win %d missions"],
	"gun":["用机炮击落 %d 架","Score %d cannon kills"],"missile":["用导弹击落 %d 架","Score %d missile kills"],
	"flawless":["无伤通关 %d 次","Win %d mission without damage"]}
const SYNC={"local":["本机存档","Local save"],"ready":["云存档就绪","Cloud ready"],
	"saving":["正在同步","Syncing"],"retrying":["同步重试中","Retrying"],
	"failed":["保存失败  ·  点此重试","Save failed  /  Retry"],"blocked":["读档失败  ·  请重新加载","Reload to restore save"],
	"saved":["云存档已同步","Cloud saved"]}
var page=0
var track=0
var confirm_reset=false
var received=0

func tabs(i,en):
	return TABS[i][int(en)]

func sync_label(g):
	return SYNC.get(g.sync_status,SYNC.local)[int(g.english)]

func elapsed(ms):
	var sec=int(ms/1000)
	return "%02d:%02d:%02d"%[sec/3600,(sec/60)%60,sec%60]

func track_name(i,en):
	return BRANCH[i][int(en)]

func effect(i,n,en):
	match i:
		0:return ("Heat per shot -%d%%" if en else "机炮产热 -%d%%")%(n*4)
		1:return ("Missile reload -%.1f s" if en else "导弹装填 -%.1f 秒")%(n*.1)
		_:return ("Durability +%d" if en else "机体耐久 +%d")%(n*4)

func task_name(logbook,i,en):
	return TASKS[logbook.metric(i)][int(en)]%logbook.target(i)

func claim_label(g):
	var book=g.campaign.career
	var n=book.bounty()
	if n>0:
		if g.campaign.gear.points+n>g.campaign.gear.LIMIT:return "Spend points first" if g.english else "请先使用改装点"
		return ("Claim +%d" if g.english else "领取 +%d")%n
	if received>0:return ("Claimed +%d" if g.english else "已领取 +%d")%received
	if book.claimed==7:return "All claimed" if g.english else "今日已领完"
	return "In progress" if g.english else "任务进行中"

func can_train(g,i):
	var c=g.campaign
	var n=c.career.ranks[c.pilots.active][i]
	return n<3 and c.career.available(c.pilots)>n and g.sync_status!="blocked"

func train_label(g,i):
	var c=g.campaign
	var n=c.career.ranks[c.pilots.active][i]
	if n==3:return "MAX" if g.english else "已满级"
	if can_train(g,i):return ("Train · %d SP" if g.english else "学习 · %d 点")%(n+1)
	return ("Need %d SP" if g.english else "需要 %d 点")%(n+1)

func reset_label(en):
	if confirm_reset:return "Confirm reset" if en else "确认重置"
	return "Reset for free" if en else "免费重置"

func home_rect(u):
	return Rect2(u.pad+52,106,262,58)

func status_rect(u):
	return Rect2(u.W-u.pad-296,106,240,44)

func reward_rect(u):
	return Rect2(u.column-352,u.H*.5+280,704,58)

func tab_rect(u,i):
	return Rect2(u.column-490+i*248,u.H*.5-181,236,50)

func branch_rect(u,i):
	return Rect2(u.column-488,u.H*.5-110+i*96,976,82)

func action_rect(u):
	return Rect2(u.column+232,u.H*.5+200,256,62)

func sync_rect(u):
	return Rect2(u.column+222,u.H*.5-258,266,44)

func hit(u,pos):
	if sync_rect(u).has_point(pos):return "retry_save"
	for i in 4:
		if tab_rect(u,i).has_point(pos):return "tab"+str(i)
	if page==0 and action_rect(u).has_point(pos):return "tab1"
	if page==1:
		for i in 3:
			var rect=branch_rect(u,i)
			if rect.has_point(pos):return ("train" if pos.x>rect.end.x-208 else "track")+str(i)
		if action_rect(u).has_point(pos):return "respec"
	if page==3 and action_rect(u).has_point(pos):return "claim"
	return ""

func open(u,index):
	u.menu="career"
	u.reset_inputs()
	u.game.campaign.career.roll_day(u.game.campaign.career.today())
	page=index
	track=0
	received=0
	confirm_reset=false

func handle(u,k):
	if k=="close":
		u.menu=""
		u.reset_inputs()
		return
	if k=="retry_save":
		u.game.retry_profile()
		return
	if k=="confirm" and confirm_reset:k="respec"
	if k=="confirm":
		k=["tab1","train"+str(track),"tab3","claim"][page]
	if k!="respec":confirm_reset=false
	if k in ["tab0","tab1","tab2","tab3"]:
		page=int(k.right(1))
		received=0
	elif page==1 and k in ["track0","track1","track2","train0","train1","train2"]:
		track=int(k.right(1))
		if k.begins_with("train"):u.game.career_action(k)
	elif page==1 and k=="respec" and u.game.campaign.career.spent(u.game.campaign.pilots.active)>0:
		if confirm_reset:u.game.career_action(k)
		confirm_reset=not confirm_reset
	elif page==3 and k=="claim" and u.game.campaign.career.bounty()>0:
		received=u.game.career_action(k)

func shortcut(u):
	var c=u.game.campaign
	var book=c.career
	var en=u.game.english
	var r=home_rect(u)
	var x=r.position.x
	var y=r.position.y
	var reward=book.bounty()
	var points=book.available(c.pilots)
	u.outline_plate(r,Color(u.ink,.92),u.gold if reward>0 else u.blue)
	u.pixel_wing(Vector2(x+31,y+29),.76,u.gold)
	u.label("Career" if en else "飞行生涯",x+60,y+37,21,u.cream)
	var detail=("Daily" if en else "每日")
	if reward>0:detail="+%d"%reward
	elif points>0:detail=("%d SP" if en else "%d 点")%points
	u.plate(Rect2(x+166,y+10,80,38),u.gold if reward>0 else u.blue,5)
	u.label(detail,x+206,y+35,17,u.ink if reward>0 else u.paper,true)
	if u.game.hosted or not u.game.saved:status(u,status_rect(u))

func status(u,r):
	var state=u.game.sync_status
	var color=u.mint
	if state=="local":color=u.lavender
	if state in ["retrying","saving"]:color=u.gold
	if state in ["blocked","failed"]:color=u.coral
	u.plate(r,Color(u.ink,.94),6)
	u.pixel_diamond(Vector2(r.position.x+20,r.get_center().y),6,color)
	u.label(sync_label(u.game),r.get_center().x+10,r.get_center().y+6,17,color,true)

func reward_line(u):
	var g=u.game
	var c=g.campaign
	var book=c.career
	var en=g.english
	var rect=reward_rect(u)
	var y=rect.get_center().y
	u.outline_plate(rect,Color("142440"),u.blue)
	var text=("Medals +%d" if en else "新勋章 +%d")%book.new_badges if book.new_badges else ("Career" if en else "飞行生涯")
	u.label(text,u.column-250,y+7,19,u.cream,true)
	var detail=("Daily +%d  ›" if en else "每日奖励 +%d  ›")%book.bounty() if book.bounty()>0 else ("Daily  ›" if en else "每日挑战  ›")
	u.label(detail,u.column-52,y+7,19,u.gold,true)
	status(u,Rect2(u.column+78,y-22,258,44))

func draw(u):
	var g=u.game
	var c=g.campaign
	var en=g.english
	var x=u.column
	var y=u.H*.5
	u.px(Rect2(0,0,u.W,u.H),Color(u.ink,.48))
	u.outline_plate(Rect2(x-524,y-302,1048,604),Color("101b34fc"),u.blue)
	u.outline_plate(u.close_rect(),u.deep,u.blue)
	u.label(u.loc("‹  返回"),x-425,y-229,21,u.cream,true)
	u.label("Career" if en else "飞行生涯",x-326,y-226,32,u.cream)
	u.letters("FLIGHT LOG",x-156,y-228,2,u.lavender)
	status(u,sync_rect(u))
	for i in 4:
		var r=tab_rect(u,i)
		u.plate(r,u.mint if i==page else Color("20345a"),6)
		u.label(tabs(i,en),r.get_center().x,r.get_center().y+7,21,u.ink if i==page else u.lavender,true)
		if i==3 and c.career.bounty()>0:u.pixel_diamond(Vector2(r.end.x-24,r.position.y+24),8,u.orange)
	match page:
		0:profile(u,c,x,y,en)
		1:talents(u,c,x,y,en)
		2:medals(u,c,x,y,en)
		3:daily_tasks(u,c,x,y,en)

func profile(u,c,x,y,en):
	var p=c.pilots
	var id=p.active
	var tint=u.roster.TINT[id]
	var book=c.career
	var t=book.totals
	var a=x-488
	var b=y-108
	u.outline_plate(Rect2(a,b,392,282),u.deep,tint)
	u.draw_texture_rect(u.roster.banners[id],Rect2(a+6,b+6,380,160),false)
	u.px(Rect2(a+6,b+166,380,4),tint)
	u.label(u.roster.callsign(u,id),a+22,b+211,28,u.paper)
	u.label(u.roster.rank_name(u,p.level(id)),a+133,b+209,19,tint)
	u.letters("LV.%02d"%p.level(id),a+314,b+209,3,tint,true)
	u.roster.meter(u,p,id,a+22,b+231,194,12)
	u.label(u.roster.xp_label(p,id),a+303,b+245,17,u.cream,true)
	var names=["KILLS","FLIGHT TIME","WINS","BOSS WINS","BEST KILLS","SORTIES"] if en else ["累计击落","总飞行时间","战役胜利","首领战胜利","单局最高击落","战斗架次"]
	var values=[t.kills,elapsed(t.flight_ms),t.wins,t.boss,t.best,t.sorties]
	for i in 6:
		var left=x-76+(i%2)*288
		var top=b+(i/2)*98
		u.plate(Rect2(left,top,274,86),Color("1b3051"),6)
		u.px(Rect2(left+14,top+15,5,16),COLORS[i/2])
		u.label(names[i],left+32,top+30,17,u.lavender)
		u.letters(str(values[i]),left+24,top+68,3,u.paper)
	var pts=book.available(p)
	u.label(("Medals  %d / 8     ·     Stars  %d / 18     ·     Skill points  %d" if en else "勋章   %d / 8       ·       战役星级   %d / 18       ·       可用天赋点   %d")%[book.medal_count(),c.total_stars(),pts],a,y+222,20,u.gold)
	u.label("Lifetime counters start in V1.8. Progress is shared across pilots." if en else "累计数据从 V1.8 开始统计，两位驾驶员共用战绩。",a,y+259,17,u.lavender)
	u.button(action_rect(u),"Talents  ›" if en else "天赋技能  ›",true)

func talents(u,c,x,y,en):
	var p=c.pilots
	var book=c.career
	for i in 3:
		var r=branch_rect(u,i)
		var a=r.position.x
		var b=r.position.y
		var n=book.ranks[p.active][i]
		var col=COLORS[i]
		u.outline_plate(r,Color("1c2e4f"),col if track==i else Color("30486b"))
		u.px(Rect2(a+14,b+16,6,50),col)
		u.label(track_name(i,en),a+35,b+38,23,u.paper)
		u.letters("LV.%d / 3"%n,a+36,b+65,2,col)
		u.px(Rect2(a+218,b+39,204,4),u.blue)
		for j in 3:
			var center=Vector2(a+218+j*102,b+41)
			var lit=n>j
			u.pixel_diamond(center,27,col if lit or n==j else u.blue)
			u.pixel_diamond(center,22,col if lit else u.ink)
			u.label(str(j+1),center.x,center.y+7,18,u.ink if lit else (col if n==j else u.lavender),true)
		u.label(("Next rank" if en else "下一级") if n<3 else ("Active" if en else "已生效"),a+493,b+32,16,u.lavender)
		u.label(effect(i,mini(3,n+1),en),a+493,b+62,20,col)
		var ok=can_train(u.game,i)
		u.plate(Rect2(a+774,b+12,186,58),u.orange if ok else Color("304568"),6)
		u.label(train_label(u.game,i),a+867,b+47,20,u.ink if ok else u.lavender,true)
	var info=u.roster.callsign(u,p.active)+"  LV.%d"%p.level(p.active)
	info+=("   ·   %d SP available" if en else "   ·   可用 %d 点")%book.available(p)
	u.label(info,x-488,y+218,21,u.gold)
	u.label("1 SP per level through LV.19. LV.20 adds 1 HP to wave repairs." if en else "升到 2–19 级每级 +1 点，满级自动获得波间修复 +1。下次出击生效。",x-488,y+257,17,u.lavender)
	var can_reset=book.spent(p.active)>0
	u.outline_plate(action_rect(u),u.deep,u.gold if confirm_reset else u.blue)
	u.label(reset_label(en),x+360,y+239,20,u.gold if can_reset else u.blue,true)

# Hand-pixelled insignia over a folded ribbon and a stepped brass bezel.
const MARKS=[
	[8,8,8,28,62,107,73,28,42], [8,8,28,127,62,28,54,34,0],
	[62,127,65,73,93,73,34,28,8], [3,7,15,30,60,120,80,32,64],
	[8,62,73,93,127,93,73,62,8], [0,73,107,127,62,62,0,62,0],
	[0,0,65,99,119,62,28,8,0], [8,28,62,107,8,28,62,107,0]
]

func insignia(u,x,y,i,lit):
	var accent=[Color("1c9aca"),Color("b34957"),Color("278981"),Color("8659b1")][i%4] if lit else Color("455979")
	var gold=Color("ffbd51") if lit else Color("556d91")
	var light=Color("fff1a2") if lit else Color("8499b5")
	var dark=Color("97522e") if lit else Color("2a3e62")
	var trim=Color("fff8ce") if lit else Color("687d9b")
	for side in [-1,1]:
		var start=x-34 if side<0 else x+6
		u.px(Rect2(start,y,28,28),accent.darkened(.27))
		u.px(Rect2(start,y+4,28,20),accent)
		u.px(Rect2(start+10,y,6,26),trim)
		for k in 4:u.px(Rect2(start-side*k*4,y+24+k*4,28,4),accent)
	u.px(Rect2(x-36,y-2,72,4),light)
	for row in 15:
		var span=[4,6,7,8,8,8,8,8,8,8,8,8,7,6,4][row]*4
		var top=y+26+row*4
		u.px(Rect2(x-span,top,span*2,4),light if row<7 else dark)
		if row>0 and row<14:u.px(Rect2(x-span+4,top,2*span-8,4),gold)
		if row>1 and row<13:u.px(Rect2(x-span+8,top,2*span-16,4),Color("392b43") if lit else Color("192946"))
	for row in 9:
		for j in 7:
			if MARKS[i][row] & (1<<j):u.px(Rect2(x+10-j*4,y+38+row*4,4,4),trim if row<4 else gold)

func medals(u,c,x,y,en):
	var book=c.career
	var progress=book.wall(c)
	for i in 8:
		var a=x-490+(i%4)*248
		var b=y-110+(i/4)*166
		var on=(book.badges & (1<<i))!=0
		u.outline_plate(Rect2(a,b,236,154),Color("23375a") if on else Color("162541"),u.gold if on else Color("354d71"))
		insignia(u,a+118,b+12,i,on)
		u.label(MEDALS[i][int(en)],a+118,b+118,20,u.cream if on else u.lavender,true)
		u.label(MEDALS[i][2+int(en)],a+118,b+142,15,u.mint if on else u.lavender,true)
		if on:u.pixel_diamond(Vector2(a+214,b+18),6,u.gold)
		else:
			var value=progress[i][0]
			var goal=progress[i][1]
			u.label("%d/%d"%[value,goal],a+40,b+32,14,u.lavender,true)
			u.px(Rect2(a+14,b+40,52,4),u.blue)
			if value>0:u.px(Rect2(a+14,b+40,52.*value/goal,4),u.mint)
	u.label(("Medals earned   %d / 8" if en else "已获得勋章   %d / 8")%book.medal_count(),x,y+259,22,u.gold,true)

func daily_tasks(u,c,x,y,en):
	var book=c.career
	for i in 3:
		var a=x-488
		var b=y-110+i*96
		var got=book.collected(i)
		var col=COLORS[i]
		u.plate(Rect2(a,b,976,82),Color("1d3150"),6)
		u.letters("0%d"%(i+1),a+26,b+52,3,col)
		u.px(Rect2(a+84,b+15,4,52),col)
		u.label(task_name(book,i,en),a+114,b+38,22,u.paper)
		var goal=book.target(i)
		u.px(Rect2(a+114,b+56,444,10),u.blue)
		if book.daily[i]>0:u.px(Rect2(a+114,b+56,444.*book.daily[i]/goal,10),col)
		u.label("%d / %d"%[book.daily[i],goal],a+625,b+54,21,col,true)
		u.label(("+%d PTS" if en else "+%d 改装点")%book.REWARDS[i],a+767,b+49,18,u.gold,true)
		var tag=("Claimed" if en else "已领取") if got else (("Ready" if en else "可领取") if book.finished(i) else ("Active" if en else "进行中"))
		u.label(tag,a+907,b+49,18,u.mint if book.finished(i) else u.lavender,true)
	var remain=86400-int(Time.get_unix_time_from_system())%86400
	u.label(("Resets in %s   ·   00:00 UTC" if en else "距刷新 %s   ·   每天 UTC 00:00")%elapsed(remain*1000),x-488,y+220,21,u.cream)
	u.label(("Shared missions   ·   %d upgrade points" if en else "两名驾驶员共享任务进度   ·   改装点余额 %d")%c.gear.points,x-488,y+257,18,u.lavender)
	u.button(action_rect(u),claim_label(u.game),book.bounty()>0)
