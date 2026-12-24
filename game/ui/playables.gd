extends RefCounted
# In tight viewports the dashboard below the canvas routes actions back to
# the same menus, inventory, flight controls and combat rules as landscape.
var last=""
var elapsed=0.
var allowed=[]
var active=false
const PAD={"boost":-10,"brake":-11,"gun":-12}

func tick(g,dt):
	var visible=bool(g.host.portrait)
	if visible!=active:
		active=visible
		reset(g)
		last=""
		g.panel.queue_redraw()
	if not active:return
	elapsed+=dt
	if elapsed<.08 and last!="":return
	elapsed=0.
	var view=describe(g)
	var text=JSON.stringify(view)
	if text==last:return
	last=text
	allowed=view.keysList
	g.host.update(text)

func reset(g):
	g.panel.reset_inputs()

func event(g,args):
	var u=g.panel
	if args[0]=="clear":
		reset(g)
		last=""
		return
	if not active or g.get_tree().paused:return
	if args[0]=="axis" and g.state=="fly" and not u.cinematic:
		u.devices.leave_canvas()
		u.devices.desktop=false
		u.stick=Vector2(args[1],args[2]).limit_length()
		return
	var key=str(args[1])
	if args[0]=="up" and PAD.has(key):
		u.touches.erase(PAD[key])
		return
	if key not in allowed:return
	if g.state=="fly" and u.cinematic and key not in ["cinematic","pause"]:return
	if args[0]=="down" and PAD.has(key) and g.state=="fly":
		u.touches[PAD[key]]=key
		var b=g.battle
		if key=="gun" and g.combat and not b.jam and b.gun_wait<=0. and b.finish_delay<=0.:b.fire_gun()
	elif args[0]=="tap" and key not in PAD:
		g.action(key)
		last=""
		tick(g,0.)

func describe(g):
	var u=g.panel
	var c=g.campaign
	var b=g.battle
	var gear=c.gear
	var en=g.english
	var title=u.loc(c.TITLES[c.stage])
	var mode=u.loc(c.Difficulty.NAMES[c.difficulty])
	var sub=mode+"   /   %d ★"%c.total_stars()
	var keys=[]
	var labels=[]
	var focus=""
	var disabled=[]
	var hot=""
	var tone=""
	var flying=g.state=="fly"
	var on=u.loc("开启")
	var off=u.loc("关闭")
	var sfx="SFX" if en else "音效"
	var pitch=u.loc("上推俯冲" if g.invert else "上推爬升")
	var assist=("Guard" if en else "低空保护")+" · "+(on if g.safe else off)
	var back="Back" if en else "返回"
	var hint=""
	var menu=u.menu
	if menu=="career":
		var book=c.career
		var logui=u.logbook
		var p=c.pilots
		var t=book.totals
		var index=logui.page
		title=logui.tabs(index,en)
		sub=logui.sync_label(g)
		keys=["close"]
		labels=[back]
		for i in 4:
			keys.append("tab"+str(i))
			labels.append(logui.tabs(i,en))
		focus="tab"+str(index)
		match index:
			0:
				hint=(("%d kills  ·  %d wins  ·  %s in flight" if en else "累计击落 %d 架   ·   胜利 %d 次   ·   飞行 %s")%[t.kills,t.wins,logui.elapsed(t.flight_ms)])
				hint+="\n"+u.roster.callsign(u,p.active)+"    LV.%d    ·    %d SP"%[p.level(p.active),book.available(p)]
			1:
				sub=u.roster.callsign(u,p.active)+"   ·   %d SP"%book.available(p)
				hint="Train a branch for the next sortie. Reset twice to refund all SP." if en else "点分支学习，下次出击生效。连续点两次重置返还该驾驶员的全部天赋点。"
				for i in 3:
					var key="train"+str(i)
					keys.append(key)
					labels.append(logui.track_name(i,en)+"  "+logui.train_label(g,i))
					if not logui.can_train(g,i):disabled.append(key)
				keys.append("respec")
				labels.append(logui.reset_label(en))
				if book.spent(p.active)==0:disabled.append("respec")
			2:
				hint=("Medals earned   %d / 8" if en else "已获得勋章   %d / 8")%book.medal_count()
			3:
				for i in 3:
					if i>0:hint+="\n"
					hint+=logui.task_name(book,i,en)+"    %d/%d    "%[book.daily[i],book.target(i)]
					hint+=(("Claimed" if en else "已领取") if book.collected(i) else "+%d"%book.REWARDS[i])
				sub=str(gear.points)+(" PTS" if en else " 改装点")
				keys.append("claim")
				labels.append(logui.claim_label(g))
				if book.bounty()==0 or g.sync_status=="blocked":disabled.append("claim")
				else:hot="claim"
	elif menu=="pilots":
		var pilot=c.pilots
		var i=u.preview
		title=u.roster.callsign(u,i)+"   LV.%d"%pilot.level(i)
		sub=u.roster.xp_label(pilot,i)
		keys=["close","pick0","pick1","confirm"]
		labels=[back,"Gale · Male" if en else "凌风 · 男","Lark · Female" if en else "云雀 · 女",u.roster.confirm_text(u)]
		focus="pick"+str(i)
		hot="confirm"
		hint=("%d XP per kill, %d for victory and %d extra for a boss win." if en else "每击落 1 架 +%d，通关 +%d，首领关额外 +%d。")%[pilot.KILL_XP,u.roster.victory_xp(pilot,c.difficulty),pilot.BOSS_VICTORY_XP]
	elif menu=="map":
		title=u.loc(c.TITLES[u.preview])
		keys=["close","difficulty"]
		labels=[back,mode]
		for i in c.ENDLESS+1:
			keys.append("pick"+str(i))
			labels.append(("%02d "%(i+1) if i<c.ENDLESS else "")+u.loc(c.TITLES[i]))
			if not c.available(i):disabled.append(keys.back())
		focus="pick"+str(u.preview)
		keys.append("confirm")
		labels.append(u.loc("战役出击"))
		hot="confirm"
	elif menu=="difficulty":
		keys=["close"]
		labels=[back]
		title=u.loc("战斗难度")
		sub=u.loc("点选难度即可保存" if g.state=="start" else "点选后立即重试本关")
		for i in 4:
			keys.append("level"+str(i))
			labels.append(u.loc(c.Difficulty.NAMES[i])+"  +%d XP"%u.roster.victory_xp(c.pilots,i))
		focus="level"+str(c.difficulty)
	elif menu=="controls":
		var ctrl=g.controls
		title="Mouse & keys" if en else "键鼠设置"
		if ctrl.waiting!="":
			sub=ctrl.action_name(ctrl.waiting,en)+"  /  "+ctrl.key_label(ctrl.waiting)
			hint=ctrl.localized_notice(en) if ctrl.notice!="" else ("Tap or press a key. Duplicate keys swap." if en else "点选屏幕按键，或按实体键。重复键位会自动互换。")
			keys=["controls_cancel"]
			labels=["Cancel" if en else "取消"]
			for i in ctrl.PICKER_PAGES.size():
				keys.append("controls_key_page"+str(i))
				labels.append(ctrl.picker_page_label(i,en))
			for code in ctrl.PICKER_PAGES[ctrl.picker_page]:
				keys.append("controls_key_"+str(code))
				labels.append(ctrl.key_label_code(code))
				if ctrl.reserved(code):disabled.append(keys[-1])
			focus="controls_key_page"+str(ctrl.picker_page)
			hot="controls_key_"+str(ctrl.bindings.get(ctrl.waiting,0))
		else:
			sub="Select a binding" if en else "选择要修改的按键"
			hint=ctrl.localized_notice(en) if ctrl.notice!="" else ("Tap a binding, then use the screen picker or a physical keyboard. Duplicate keys swap." if en else "点按键位后可点选屏幕按键，也可直接按实体键。重复键位会自动互换。")
			keys=["controls_close","controls_tab0","controls_tab1"]
			labels=[back,"Flight" if en else "飞行","Combat" if en else "作战"]
			for action in ctrl.rows():
				keys.append("controls_bind_"+action)
				labels.append(ctrl.title(action,en)+"  "+ctrl.key_label(action))
			keys+=["controls_steer","controls_swap","controls_reset"]
			labels+=[("Mouse " if en else "指向 ")+(on if ctrl.steer else off),ctrl.mouse_name(true,en),"Reset" if en else "恢复默认"]
			focus="controls_tab"+str(ctrl.tab)
	elif menu=="options":
		title=u.loc("设置")
		keys=["close","difficulty","mute","music","gain","invert","safe"]
		labels=[back,mode,sfx+" · "+(off if g.muted else on),("Music" if en else "音乐")+" · "+(on if c.music else off),("Stick" if en else "灵敏度")+" · "+u.loc(["柔和","标准","灵敏"][c.sensitivity]),pitch,assist]
		keys.append("controls")
		labels.append("Mouse & keys" if en else "键鼠设置")
	elif menu=="hangar":
		title=u.loc(c.PAINT_NAMES[u.preview])
		keys=["close","workshop"]
		labels=[back,u.loc("改装")]
		for i in 4:
			keys.append("pick"+str(i))
			labels.append(u.loc(c.PAINT_NAMES[i]))
			if not c.paint_available(i):disabled.append(keys.back())
		focus="pick"+str(u.preview)
		keys.append("confirm")
		labels.append(u.loc("选用"))
		hot="confirm"
	elif menu=="workshop":
		var i=u.workshop.selected
		title=u.loc(gear.NAMES[i])+"  LV."+str(gear.levels[i])
		sub=str(gear.points)+(" PTS" if en else " 改装点")
		keys=["close","category0","category1","part0","part1","part2","confirm"]
		labels=[back,u.loc("武器升级"),u.loc("机甲升级")]
		for j in 3:labels.append(u.loc(gear.NAMES[(i/3)*3+j]))
		var price=gear.price(i)
		labels.append((("Upgrade" if en else "升级")+" · "+str(price)) if price>0 else "MAX")
		if price==0 or price>gear.points or not g.host.canSave:disabled.append("confirm")
		hot="confirm"
		focus="part"+str(i%3)
	elif g.state=="start":
		hint=u.loc(c.PLANS[c.stage])
		if c.completed==c.ENDLESS:title="Campaign clear" if en else "战役通关"
		keys=["combat","launch","difficulty","map","workshop","hangar","options","sky","lang_zh" if en else "lang_en"]
		labels=[u.loc("战役出击" if c.completed==0 else ("继续战役" if c.completed<c.ENDLESS else "再战赤冕")),u.loc("自由飞行"),mode,u.loc("选关"),u.loc("改装")+" · "+str(gear.points),u.loc("机库"),u.loc("设置"),u.loc(u.SKY_NAMES[c.free_sky]),"中文" if en else "EN"]
		keys.append("pilots")
		labels.append(("Pilot   " if en else "驾驶员   ")+u.roster.callsign(u,c.pilots.active)+"   LV.%d"%c.pilots.level(c.pilots.active))
		keys.append("career")
		labels.append("Career" if en else "飞行生涯")
		# Leave the last slot for Retry on errors. Keep all four rows on screen.
		if g.sync_status!="failed":
			var reward=c.career.bounty()
			var points=c.career.available(c.pilots)
			if reward==0 and points>0:
				keys.append("talents")
				labels.append(("Talents · %d SP" if en else "天赋 · %d 点")%points)
			else:
				keys.append("daily")
				labels.append(("Daily" if en else "每日挑战")+((" +%d"%reward) if reward>0 else ""))
		hot="combat"
	elif flying:
		title=(("%d / %d"%[b.kills,b.total] if b.total else str(b.kills))+"  "+u.loc("击落")+"   ·   "+str(b.hull)+" HP") if g.combat else u.loc("自由飞行")
		sub="%03d KT   %d M"%[roundi(g.speed*1.94384),roundi(g.jet.position.y)]
		keys=["boost","brake","roll","pause"]
		labels=[u.loc("加力"),u.loc("减速"),u.loc("翻滚"),"II"]
		if g.combat:
			keys+=["gun","missile","target"]
			var locked=b.lock>=1. and b.reload<=0. and b.ammo>0
			var label=u.loc("已锁定" if locked else "导弹")+" ×"+str(b.ammo)
			if b.reload>0.:label="%.1f s"%b.reload
			labels+=[u.loc("散热中" if b.jam else "机炮"),label,u.loc("换目标")]
			if not b.rules.manual:
				keys.append("follow")
				labels.append(u.loc("追击中" if b.tracking else "追击"))
				if b.tracking:focus="follow"
			hot="gun"
			if locked:tone="missile"
			if b.can_hit and not b.jam:tone+=" gun"
			if b.roll_guard():tone+=" roll"
		keys+=["hud","cinematic"]
		labels+=[("Show HUD" if en else "显示仪表") if u.clean else ("Hide HUD" if en else "隐藏仪表"),("Camera" if en else "摄影模式")]
		if u.cinematic:
			keys=["cinematic","pause"]
			labels=[("Return to flight" if en else "返回驾驶"),"Pause" if en else "暂停"]
			hot="cinematic"
			flying=false
	elif g.state=="pause":
		title=u.loc("飞行暂停")
		keys=["resume","restart","home","invert","safe","mute"]
		labels=[u.loc("继续飞行"),u.loc("重新飞行"),u.loc("返回首页"),pitch,assist,sfx+" · "+(off if g.muted else on)]
		keys.append("controls")
		labels.append("Mouse & keys" if en else "键鼠设置")
		hot="resume"
	else:
		var won=g.state=="won"
		title=("Victory" if en else "任务完成") if won else u.loc("飞行结束")
		if won and c.stage==c.ENDLESS-1:title=u.loc("群岛战役通关")
		var duration=(b.elapsed if won else b.time) if g.combat else g.flight_time
		sub="%.1f s  ·  "%duration+(str(b.kills)+" "+u.loc("击落") if g.combat else "%.1f km"%(g.distance/1000.))
		keys=["restart","home"]
		labels=[u.loc("重新飞行"),u.loc("返回首页")]
		if g.combat:
			var pilot=c.pilots
			hint=u.roster.callsign(u,pilot.active)+"   LV.%d   +%d XP"%[pilot.level(pilot.active),pilot.earned]
			if pilot.level(pilot.active)>pilot.before_level:hint+=("   LEVEL UP" if en else "   等级提升")
			keys+=["workshop","next" if won else "difficulty"]
			labels+=[u.loc("改装"),u.loc("下一关" if c.stage<c.ENDLESS-1 else "无尽空域") if won else mode]
			keys.append("daily" if c.career.bounty()>0 else "career")
			labels.append((("Daily +%d" if en else "每日奖励 +%d")%c.career.bounty()) if c.career.bounty()>0 else ("Career" if en else "飞行生涯"))
		hot="next" if won else "restart"
	if flying:
		if not g.combat:hint=u.loc("左侧滑动控制方向与升降  ·  按住加力提速")
		elif b.danger():hint=u.loc("导弹来袭   /   立即翻滚")
		elif b.chase_tip()!="":hint=u.loc(b.chase_tip()).replace(" T "," "+g.controls.key_label("follow")+" ")
		elif b.notice>0.:hint=u.feedback(b.feedback)
		elif b.rules.manual:hint=u.loc("手动驾驶，把准星移到提前量菱形上")
		elif b.can_hit and not b.jam:hint=u.loc("已对准目标，按住右下角机炮")
		elif b.lock>=1. and b.ammo>0 and b.reload<=0.:hint=u.loc("已锁定，点导弹发射")
		elif b.resume_chase:hint=u.loc("松开摇杆后恢复追击")
		else:hint=u.loc("点追击可重新跟随") if not b.tracking else u.loc("正在自动追击，推摇杆可接管")
	elif g.state=="fly" and u.cinematic:
		hint="Tap the scene to return" if en else "点击画面返回驾驶"
	elif menu=="map":
		hint=u.loc(c.PLANS[u.preview])
		if u.preview==c.ENDLESS:sub=mode+("   ·   Best %d   /   All %d" if en else "   ·   本档 %d   /   总纪录 %d")%[c.survival_by_mode[c.difficulty],c.personal]
	elif menu=="difficulty":hint=u.loc(c.Difficulty.GUIDES[c.difficulty])
	elif menu=="workshop":hint=u.loc(u.workshop.DETAILS[u.workshop.selected])
	elif hint=="" and g.best_kills>0:hint=("Best kills in one sortie   " if en else "单局最高击落   ")+str(g.best_kills)
	if not g.saved or (g.hosted and g.sync_status in ["retrying","saving"] and not flying):sub=u.logbook.sync_label(g)
	if g.sync_status=="failed" and not flying and (menu=="career" or menu==""):
		keys.append("retry_save")
		labels.append("Retry save" if en else "重试保存")
	return {"title":title,"hint":hint,"sub":sub,"keysList":keys,"labels":labels,"focus":focus,"hot":hot,"disabled":disabled,"flying":flying,"tone":tone,"en":en,"heat":roundi(100*b.heat) if flying and g.combat else 0}
