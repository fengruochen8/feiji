extends SceneTree
const DEST="res://../artifacts/v171/framing/"
var board=SubViewport.new()
var bold=SystemFont.new()
func _initialize():call_deferred("go")
func tile(x,y,w,h,ink):
	var rect=ColorRect.new()
	rect.color=Color(ink)
	rect.position=Vector2(x,y)
	rect.size=Vector2(w,h)
	board.add_child(rect)
func label(x,y,s,ink,sz,w=200,align=HORIZONTAL_ALIGNMENT_LEFT):
	var l=Label.new()
	l.text=s
	l.add_theme_font_override("font",bold)
	l.add_theme_font_size_override("font_size",sz)
	l.add_theme_color_override("font_color",Color(ink))
	l.size=Vector2(w,44)
	l.position=Vector2(x,y)
	l.horizontal_alignment=align
	l.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	board.add_child(l)
func go():
	bold.font_names=PackedStringArray(["Microsoft YaHei","Microsoft YaHei UI","Noto Sans CJK SC"])
	bold.font_weight=700
	board.size=Vector2i(1328,452)
	board.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	root.add_child(board)
	tile(0,0,1328,452,"0d172b")
	for i in 2:
		var x=16+656*i
		var accent="ffb55b" if i==0 else "72e8cf"
		tile(x,24,6,26,accent)
		label(x+18,14,"原视角" if i==0 else "新版视角", "fff3d8",24)
		label(x+142,16,"V1.7.0" if i==0 else "V1.7.1 · 拉远并下移","9aaec8",17,225)
		label(x+366,14,"翼展占宽   19.4%" if i==0 else "翼展占宽   16.3%",accent,22,270,HORIZONTAL_ALIGNMENT_RIGHT)
		var img=Image.load_from_file(ProjectSettings.globalize_path(DEST+("chase-121.png" if i==0 else "chase-142.png")))
		var t=TextureRect.new()
		t.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
		t.texture_filter=CanvasItem.TEXTURE_FILTER_NEAREST
		t.texture=ImageTexture.create_from_image(img)
		t.position=Vector2(x,74)
		t.size=Vector2(640,360)
		board.add_child(t)
	for i in 4:await RenderingServer.frame_post_draw
	var err=board.get_texture().get_image().save_png(ProjectSettings.globalize_path(DEST+"compare.png"))
	quit(err)
