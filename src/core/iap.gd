extends Node
## The one-time "Remove Ads" purchase. Wraps the godot-iap add-on.

signal changed
signal message(text: String)

const Types := preload("res://addons/godot-iap/types.gd")

var price := ""
var busy := false
var _store: Node
var _connected := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS


func start() -> void:
	if _connected or not OS.has_feature("mobile"):
		return
	_store = get_node_or_null("/root/GodotIapPlugin")
	if _store == null or _store.is_stub_mode():
		return
	if not _store.purchase_updated.is_connected(_on_purchase):
		_store.purchase_updated.connect(_on_purchase)
		_store.purchase_error.connect(_on_error)
	if not await _store.init_connection():
		return
	_connected = true
	var req := Types.ProductRequest.new()
	req.skus.assign([ReleaseConfig.REMOVE_ADS_PRODUCT])
	req.type = Types.ProductQueryType.IN_APP
	for p: Variant in await _store.fetch_products(req):
		if p.id == ReleaseConfig.REMOVE_ADS_PRODUCT:
			price = p.display_price
	changed.emit()
	await _sync(false)


## The button only appears when the store really offers the product.
func available() -> bool:
	return _connected and price != "" and not Save.data.no_ads


func can_restore() -> bool:
	return _connected and not Save.data.no_ads


func buy() -> void:
	if busy or not available():
		return
	busy = true
	changed.emit()
	var props := Types.RequestPurchaseProps.new()
	props.type = Types.ProductQueryType.IN_APP
	props.request = Types.RequestPurchasePropsByPlatforms.new()
	props.request.apple = Types.RequestPurchaseIosProps.new()
	props.request.apple.sku = ReleaseConfig.REMOVE_ADS_PRODUCT
	props.request.google = Types.RequestPurchaseAndroidProps.new()
	props.request.google.skus.assign([ReleaseConfig.REMOVE_ADS_PRODUCT])
	await _store.request_purchase(props)


func restore() -> void:
	if busy or not _connected:
		return
	busy = true
	changed.emit()
	var r: Variant = await _store.restore_purchases()
	if r.success:
		await _sync(true)
	busy = false
	changed.emit()


## Reads what the store says is owned. A failed read changes nothing.
func _sync(announce: bool) -> void:
	var r: Dictionary = await _store.get_available_purchases_result()
	if not r.get("success", false):
		return
	var owned := false
	for p: Variant in r.get("purchases", []):
		if p.product_id == ReleaseConfig.REMOVE_ADS_PRODUCT and p.purchase_state == Types.PurchaseState.PURCHASED:
			owned = true
			await _store.finish_transaction(p, false)
	if owned != bool(Save.data.no_ads):
		_set_owned(owned)
	if announce:
		message.emit("Purchase restored" if owned else "Nothing to restore")


func _on_purchase(p: Dictionary) -> void:
	busy = false
	if p.get("productId", "") == ReleaseConfig.REMOVE_ADS_PRODUCT:
		if p.get("purchaseState", "") == "purchased":
			_set_owned(true)
			await _store.finish_transaction_dict(p, false)
			message.emit("Ads removed. Thank you!")
		else:
			message.emit("Purchase pending approval")
	changed.emit()


func _on_error(e: Dictionary) -> void:
	busy = false
	changed.emit()
	if not "cancel" in String(e.get("code", "")).to_lower():
		message.emit("Purchase didn't go through")


func _set_owned(on: bool) -> void:
	Save.data.no_ads = on
	Save.flush()
	changed.emit()
