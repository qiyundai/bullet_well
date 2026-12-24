class_name Dialog extends Screen
## A card in the middle of a dimmed screen.

var box: VBoxContainer
var card: PanelContainer


func _init(a: App, alpha := 0.72) -> void:
	super(a)
	dim(alpha)
	frame()
	body.alignment = BoxContainer.ALIGNMENT_CENTER
	card = Kit.panel("card", 28)
	box = Kit.vbox(16)
	card.add_child(box)
	body.add_child(card)


func _ready() -> void:
	card.modulate.a = 0.0
	await get_tree().process_frame
	Kit.pop(card)


func title(text: String, size := 44, color := Kit.CREAM) -> void:
	box.add_child(Kit.centered(Kit.label(text, size, color, true, true)))


func text(t: String, size := 24, color := Kit.MUTED) -> Label:
	var l := Kit.centered(Kit.label(t, size, color, false, true))
	box.add_child(l)
	return l


func action(t: String, color: String, on_press: Callable, icon := "", size := 30) -> Button:
	var b := Kit.button(t, color, on_press, icon, size)
	box.add_child(b)
	if first == null:
		first = b
	return b
