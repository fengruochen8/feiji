extends SceneTree

const Bindings=preload("res://ui/bindings.gd")
class FakePanel extends RefCounted:
	var menu=""
class FakeUI extends RefCounted:
	var column=640.
	var H=720.
var failed=[]
var save_calls=0
var english=false
var panel=null
var state="start"

func check(value:bool,label:String):
	if value:print("PASS ",label)
	else:
		print("FAIL ",label)
		failed.append(label)

func save_choices():save_calls+=1

func key_event(code:int,shift=false,ctrl=false)->InputEventKey:
	var event=InputEventKey.new()
	event.pressed=true
	event.keycode=code
	event.shift_pressed=shift
	event.ctrl_pressed=ctrl
	return event

func _initialize():call_deferred("run")
func run():
	var c=Bindings.new()
	panel=FakePanel.new()
	check(c.bindings==Bindings.DEFAULTS and c.steer and not c.swapped,"defaults match desktop control plan")
	var ui=FakeUI.new()
	check(not c.tab_rect(ui,0).intersects(c.tab_rect(ui,1)),"control tabs do not overlap")
	check(c.hit(ui,c.row_rect(ui,0).get_center())=="controls_bind_move_left" and c.hit(ui,c.steer_rect(ui).get_center())=="controls_steer" and c.hit(ui,c.swap_rect(ui).get_center())=="controls_swap" and c.hit(ui,c.reset_rect(ui).get_center())=="controls_reset","key and mouse controls have separate hit targets")
	c.activate(self,"controls_open")
	check(panel.menu=="controls","controls open into the settings page")
	c.activate(self,"controls_close")
	check(panel.menu=="options","controls close returns to options")
	state="pause"
	c.activate(self,"controls_open")
	c.activate(self,"controls_close")
	check(panel.menu=="","controls close returns to pause overlay")
	state="start"
	check(c.action_for(KEY_A)=="move_left" and c.key_label("boost")=="E","actions and labels resolve")
	var config=ConfigFile.new()
	c.write(config)
	var loaded=Bindings.new()
	loaded.read(config)
	check(loaded.bindings==c.bindings and loaded.steer and not loaded.swapped,"control profile round trips")
	config.set_value("controls","bind_gun",KEY_ESCAPE)
	config.set_value("controls","bind_boost","invalid")
	config.set_value("controls","bind_brake",KEY_A)
	loaded.read(config)
	check(loaded.bindings.gun==KEY_J and loaded.bindings.boost==KEY_E and loaded.bindings.brake!=KEY_A,"reserved, malformed and duplicate profile keys fall back safely")
	check(c.action_for(KEY_LEFT)=="move_left" and c.action_for(KEY_UP)=="boost" and c.title("gun",true)=="Cannon","arrow aliases and portable titles resolve")
	var fake=self
	c.activate(fake,"controls_bind_boost")
	check(c.waiting=="boost","binding slot enters capture")
	check(c.picker_page==0 and c.hit(ui,c.picker_key_rect(ui,4).get_center())=="controls_key_"+str(KEY_E),"virtual picker exposes the current E binding")
	c.activate(fake,"controls_key_page4")
	check(c.picker_page==4 and c.hit(ui,c.picker_key_rect(ui,2).get_center())=="controls_key_"+str(KEY_SPACE),"virtual picker exposes space and navigation keys")
	c.activate(fake,"controls_key_"+str(KEY_Q))
	check(c.bindings.boost==KEY_Q and c.bindings.brake==KEY_E and c.waiting=="","virtual duplicate key swaps through the standard binding flow")
	check(save_calls==1,"virtual key swap saves the new controls")
	c.activate(fake,"controls_bind_gun")
	c.activate(fake,"controls_cancel")
	check(c.waiting=="" and c.bindings.gun==KEY_J,"virtual picker cancel leaves the binding unchanged")
	c.activate(fake,"controls_bind_boost")
	c.capture(fake,key_event(KEY_E))
	check(c.bindings.boost==KEY_E and c.bindings.brake==KEY_Q and c.waiting=="","physical duplicate key swaps instead of losing a command")
	check(save_calls==2,"physical and virtual key swaps both save controls")
	c.activate(fake,"controls_bind_gun")
	c.capture(fake,key_event(KEY_ESCAPE))
	check(c.bindings.gun==KEY_J and c.waiting=="","escape cancels capture")
	c.activate(fake,"controls_bind_gun")
	c.capture(fake,key_event(KEY_ENTER))
	check(c.waiting=="gun" and c.bindings.gun==KEY_J,"reserved key stays out of bindings")
	c.capture(fake,key_event(KEY_L, true))
	check(c.waiting=="gun" and c.bindings.gun==KEY_J,"modified key stays out of bindings")
	c.capture(fake,key_event(KEY_L))
	check(c.bindings.gun==KEY_L and c.waiting=="","plain key binds to action")
	c.activate(fake,"controls_bind_roll")
	c.capture(fake,key_event(KEY_LEFT))
	check(c.bindings.move_left==KEY_A and c.bindings.roll==KEY_LEFT,"binding a secondary arrow preserves standard A")
	c.activate(fake,"controls_steer")
	c.activate(fake,"controls_swap")
	check(not c.steer and c.swapped and c.mouse_name(true,false).contains("导弹"),"mouse steering and primary mapping toggle")
	c.activate(fake,"controls_reset")
	check(c.bindings==Bindings.DEFAULTS and c.steer and not c.swapped,"restore defaults resets full control profile")
	if failed.is_empty():print("PASS bindings suite")
	else:
		for label in failed:push_error(label)
	quit(0 if failed.is_empty() else 1)
