class_name Page extends Screen
## A menu sub-page: wallpaper, header with back and coins, scrolling content.

var list: VBoxContainer


func _init(a: App, title: String) -> void:
	super(a)
	wallpaper()
	frame()
	header(title, a.show_menu)
	list = VBoxContainer.new()


func on_back() -> bool:
	app.show_menu()
	return true


func clear(c: Node) -> void:
	for n in c.get_children():
		c.remove_child(n)
		n.queue_free()
