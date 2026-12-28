extends Node

signal changed
signal well_day_changed
signal message(text: String)

const Types := preload("res://addons/godot-iap/types.gd")
const PRODUCT := ReleaseConfig.DAILY_WELL_PRODUCT
const ENTITLEMENTS := [PRODUCT, "remove_ads"]

var store_required := OS.has_feature("android") or OS.has_feature("ios")
var price := ""
var busy := false
var _store: Node
var _connected := false
var _buying := false
var _last_day := -1
var _next_check := 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_last_day = Save.well_day()


func _process(_delta: float) -> void:
	var now := Time.get_ticks_msec()
	if now >= _next_check:
		_next_check = now + 1000
		refresh_day()


func refresh_day() -> void:
	var day := Save.well_day()
	if day != _last_day:
		_last_day = day
		well_day_changed.emit()


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_RESUMED:
		refresh_day()
		if _store != null and not busy:
			start()


func daily_available() -> bool:
	return not store_required or Save.data.daily_well_owned or Save.free_sunday()


func start() -> void:
	if not store_required or busy:
		return
	if _store == null:
		_store = get_node_or_null("/root/GodotIapPlugin")
	if _store == null or _store.is_stub_mode():
		return
	if not _store.purchase_updated.is_connected(_on_purchase):
		_store.purchase_updated.connect(_on_purchase)
		_store.purchase_error.connect(_on_error)
		_store.disconnected.connect(_on_disconnected)
	_set_busy(true)
	if not _connected:
		_connected = await _store.init_connection()
	if _connected:
		await _sync(false)
		# The price lookup goes online and holds up the game on Android, so one answer is kept.
		if not Save.data.daily_well_owned and price == "":
			var req := Types.ProductRequest.new()
			req.skus.assign([PRODUCT])
			req.type = Types.ProductQueryType.IN_APP
			for p: Variant in await _store.fetch_products(req):
				if p.id == PRODUCT:
					price = p.display_price
	_set_busy(false)


func retry() -> void:
	if busy:
		return
	await start()
	if not Save.data.daily_well_owned and price == "":
		message.emit("Store unavailable. Try again.")


func available() -> bool:
	return can_restore() and price != ""


func can_restore() -> bool:
	return _connected and not busy and not Save.data.daily_well_owned


func buy() -> void:
	if not available():
		return
	_buying = true
	Counts.add("shop:buy")
	_set_busy(true)
	var platforms := Types.RequestPurchasePropsByPlatforms.new()
	platforms.apple = Types.RequestPurchaseIosProps.new()
	platforms.apple.sku = PRODUCT
	platforms.google = Types.RequestPurchaseAndroidProps.new()
	platforms.google.skus.assign([PRODUCT])
	_store.request_purchase(Types.RequestPurchaseProps.in_app(platforms))


func restore() -> void:
	if not can_restore():
		return
	_set_busy(true)
	var result: Variant = await _store.restore_purchases()
	if result.success:
		await _sync(true)
	elif not "cancel" in str(result.get("code")).to_lower():
		message.emit("Couldn’t check purchases. Try again.")
	_set_busy(false)


func _sync(announce: bool) -> void:
	var result: Dictionary = await _store.get_available_purchases_result()
	if not result.get("success", false):
		if announce:
			message.emit("Couldn’t check purchases. Try again.")
		return
	var owned := false
	for p: Variant in result.get("purchases", []):
		if p.product_id in ENTITLEMENTS and p.purchase_state == Types.PurchaseState.PURCHASED:
			owned = true
			if announce and not Save.data.daily_well_owned:
				Counts.add("shop:restored")
			_set_owned(true)
			if not (p is Types.PurchaseAndroid and p.is_acknowledged_android == true):
				await _store.finish_transaction(p, false)
	if not owned:
		_set_owned(false)
	if announce:
		message.emit("Daily Well restored" if owned else "No purchase found")


func _on_purchase(p: Dictionary) -> void:
	if p.get("productId", "") not in ENTITLEMENTS:
		return
	match p.get("purchaseState", ""):
		"purchased":
			if not Save.data.daily_well_owned:
				Counts.add("shop:bought")
			_set_owned(true)
			await _store.finish_transaction_dict(p, false)
			message.emit("Daily Well unlocked!")
		"pending":
			message.emit("Purchase pending approval")
		_:
			message.emit("Purchase didn’t go through")
	_buying = false
	_set_busy(false)


## The store also reports failed background checks here. Only a purchase the player started gets an answer.
func _on_error(e: Dictionary) -> void:
	if not _buying:
		return
	_buying = false
	_set_busy(false)
	var code := str(e.get("code")).to_lower()
	if "deferred" in code:
		message.emit("Purchase pending approval")
	elif not "cancel" in code:
		message.emit("Purchase didn’t go through")


func _on_disconnected() -> void:
	_connected = false
	price = ""
	_buying = false
	_set_busy(false)


func _set_busy(value: bool) -> void:
	busy = value
	changed.emit()


func _set_owned(value: bool) -> void:
	if Save.data.daily_well_owned != value:
		Save.data.daily_well_owned = value
		Save.flush()
		changed.emit()
