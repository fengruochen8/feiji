extends "playables_test.gd"
## Portrait pilot-deck contract.  This deliberately uses the same in-memory
## Playables host as playables_test, but its own profile path and focused route.

const DECK_PROFILE = "res://../artifacts/v180/pilot-deck-test.cfg"

func run() -> void:
	var profile := ProjectSettings.globalize_path(DECK_PROFILE)
	if FileAccess.file_exists(profile):
		DirAccess.remove_absolute(profile)
	app = load("res://flight.tscn").instantiate()
	app.profile_path = DECK_PROFILE
	root.add_child(app)
	app.set_physics_process(false)
	app.host = bridge
	app.hosted = true
	app.english = true
	portable = app.portable

	# Seed the second pilot immediately below the first promotion threshold.  The
	# subsequent eight kills and mission win must yield exactly 130 XP and level up.
	app.campaign.pilots.xp[1] = 110
	var view := tick()
	check(portable.active and "pilots" in view.get("keysList", []), "portrait deck publishes pilot entry")

	tap("pilots")
	view = tick()
	check(app.panel.menu == "pilots" and view.get("focus", "") == "pick0" and "confirm" in view.get("keysList", []), "portrait pilot deck opens with active pilot focused")
	tap("pick1")
	view = tick()
	check(app.panel.preview == 1 and app.campaign.pilots.active == 0 and view.get("focus", "") == "pick1", "touch preselects female pilot without committing")
	tap("close")
	check(app.panel.menu == "" and app.campaign.pilots.active == 0, "pilot deck back discards unconfirmed preview")

	tap("pilots")
	tap("pick1")
	tap("confirm")
	check(app.panel.menu == "" and app.campaign.pilots.active == 1 and not bridge.saves.is_empty(), "touch confirmation selects female pilot through save bridge")

	# A rejected write must leave the active pilot unchanged and the deck open so
	# that the player can recover rather than silently losing their choice.
	bridge.canSave = false
	tap("pilots")
	tap("pick0")
	tap("confirm")
	check(app.campaign.pilots.active == 1 and app.panel.menu == "pilots" and not app.saved, "failed pilot selection rolls back and keeps deck available")
	bridge.canSave = true
	tap("close")

	tap("combat")
	app.battle.kills = 8
	app.battle.elapsed = 45.0
	app.change_mode("won")
	view = tick()
	var pilot = app.campaign.pilots
	check(pilot.earned == 130 and pilot.before_level == 1 and pilot.level(1) == 2, "combat settlement grants eight kills plus victory XP and promotes pilot")
	check(view.get("hint", "").contains("+130 XP") and view.get("hint", "").contains("LEVEL UP"), "portrait debrief reports XP and level-up feedback")

	var saved := ConfigFile.new()
	var parsed := not bridge.saves.is_empty() and saved.parse(bridge.saves.back()) == OK
	check(parsed and int(saved.get_value("pilot", "active_pilot", -1)) == 1 and int(saved.get_value("pilot", "xp_1", -1)) == 240, "bridge save payload preserves active pilot and earned XP")

	app.mix.active = false
	app.queue_free()
	await create_timer(.3).timeout
	for frame in 4:
		await process_frame
	quit(0 if issues.is_empty() else 1)
