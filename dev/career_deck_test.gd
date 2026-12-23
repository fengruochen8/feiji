extends "playables_test.gd"
## Portrait V1.8 career contract. This uses the same memory-only Playables
## bridge as the base suite and a separate ConfigFile for reload assertions.

const CAREER_PROFILE="res://../artifacts/v190/career-deck-test.cfg"

class CanRejectHost extends FakeHost:
	var reject_write=false
	func writeSave(payload:String,best:int)->bool:
		if reject_write:return false
		return super.writeSave(payload,best)

func run() -> void:
	var host=CanRejectHost.new()
	bridge=host
	var profile=ProjectSettings.globalize_path(CAREER_PROFILE)
	if FileAccess.file_exists(profile):DirAccess.remove_absolute(profile)
	app=load("res://flight.tscn").instantiate()
	app.profile_path=CAREER_PROFILE
	root.add_child(app)
	app.set_physics_process(false)
	app.host=bridge
	app.hosted=true
	app.english=true
	portable=app.portable
	var book=app.campaign.career
	var pilots=app.campaign.pilots
	book.day=book.today()
	pilots.xp[0]=pilots.threshold(5)

	var view=tick()
	check(portable.active and "career" in view.get("keysList",[]),"portrait home publishes the career entry")
	check("talents" in view.keysList and view.keysList.size()==12,"portrait skill shortcut uses the last slot")
	tap("talents")
	check(app.panel.menu=="career" and app.panel.logbook.page==1,"portrait skill shortcut opens talents")
	tap("close")
	book.daily[0]=book.target(0)
	view=tick()
	check("daily" in view.keysList and not "talents" in view.keysList,"portrait available credits take priority")
	tap("daily")
	check(app.panel.menu=="career" and app.panel.logbook.page==3,"portrait daily shortcut opens claim page")
	tap("close")
	tap("career")
	view=tick()
	check(app.panel.menu=="career" and "tab0" in view.get("keysList",[]) and "tab3" in view.get("keysList",[]),"career dashboard publishes profile and four tab controls")

	# Finish each daily row in-memory, then claim through the real game action.
	for i in 3:book.daily[i]=book.target(i)
	tap("tab3")
	view=tick()
	check("claim" in view.get("keysList",[]) and not "claim" in view.get("disabled",[]),"daily tab publishes an enabled claim action for completed tasks")
	var points=app.campaign.gear.points
	tap("claim")
	check(book.claimed==7 and app.campaign.gear.points==points+130,"daily claim credits the shared wallet exactly once")
	tap("claim")
	check(app.campaign.gear.points==points+130 and book.claimed==7,"second daily claim cannot duplicate its reward")

	tap("tab1")
	view=tick()
	check("train0" in view.get("keysList",[]) and "respec" in view.get("keysList",[]),"talent tab publishes branch training and reset controls")
	tap("train0")
	check(book.ranks[0][0]==1 and not bridge.saves.is_empty(),"talent training saves through the portrait host")
	# This is the actual sortie equipment dictionary assembled by sortie.reset.
	tap("close")
	tap("combat")
	check(app.state=="fly" and is_equal_approx(app.battle.equipment.heat,.96),"trained coolant talent applies to the next combat sortie")
	app.action("home")
	tick()
	tap("career")
	tap("tab1")
	tap("respec")
	check(app.panel.logbook.confirm_reset and book.ranks[0][0]==1,"first reset tap requests confirmation without spending or clearing")
	tap("respec")
	check(not app.panel.logbook.confirm_reset and book.ranks[0]==[0,0,0],"second reset tap refunds all active-pilot talent ranks")

	# Rejected host writes roll back both skill and reward mutations. The deck
	# exposes a retry action while the failure is visible.
	host.reject_write=true
	var before_rank=book.ranks[0].duplicate()
	tap("train1")
	view=tick()
	check(book.ranks[0]==before_rank and not app.saved,"rejected talent save rolls back the rank and flags unsaved progress")
	check("retry_save" in view.get("keysList",[]),"failed career save publishes the manual retry entry")
	tap("close")
	view=tick()
	check(view.keysList.size()==12 and "retry_save" in view.keysList and "career" in view.keysList,"portrait home keeps retry and profile within four rows")
	tap("career")
	host.reject_write=false
	var retries=bridge.saves.size()
	tap("retry_save")
	check(app.saved and bridge.saves.size()==retries+1,"manual retry sends the retained profile after the host recovers")
	# A hosted Web confirmation changes this status asynchronously. Simulate that
	# callback here so the deck can be checked without a browser SDK.
	app._on_host_event(["saved"])
	view=tick()
	check(app.sync_status=="saved" and not "retry_save" in view.get("keysList",[]),"acknowledged retry removes the retry action from the portrait deck")

	# Closing and reopening resets only navigation state. Parse the last real
	# payload to verify all V1.8 career fields can be loaded by a fresh campaign.
	tap("close")
	check(app.panel.menu=="","closing career returns to the mission dashboard")
	tap("career")
	check(app.panel.menu=="career" and app.panel.logbook.page==0,"reopening career resets to the profile tab")
	var cfg=ConfigFile.new()
	var parsed=not bridge.saves.is_empty() and cfg.parse(bridge.saves.back())==OK
	var restored=preload("res://combat/campaign.gd").new()
	if parsed:restored.read_progress(cfg)
	check(parsed and restored.career.claimed==7 and restored.career.ranks[0]==[0,0,0] and restored.career.daily==book.daily,"saved portrait career payload reloads daily progress and reset talents")

	app.mix.active=false
	app.queue_free()
	await create_timer(.3).timeout
	for frame in 4:await process_frame
	quit(0 if issues.is_empty() else 1)
