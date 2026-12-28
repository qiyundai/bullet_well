extends Node

const Store := preload("res://tests/store.gd")
const Types := preload("res://addons/godot-iap/types.gd")
var fails := 0


func ok(condition: bool, label: String) -> void:
	if not condition:
		fails += 1
		print("FAIL ", label)


func _ready() -> void:
	Save.well_clock = func() -> int: return Time.get_unix_time_from_datetime_string("2026-12-28T00:00:00")
	Iap.refresh_day()
	Save.save_path = "user://test_purchases.json"
	Save.data = Save.defaults()
	Save._sanitize()
	var store := Store.new()
	add_child(store)
	Iap._store = store
	Iap.store_required = true
	var said: Array[String] = []
	Iap.message.connect(func(text: String) -> void: said.append(text))
	store.online = false
	await Iap.start()
	ok(not Iap.daily_available() and not Iap.can_restore() and not Iap.busy, "offline first launch")
	for i in 3:
		Iap._notification(NOTIFICATION_APPLICATION_RESUMED)
	ok(said.is_empty(), "background checks fail quietly")
	await Iap.retry()
	ok(said == ["Store unavailable. Try again."] and not Iap.busy, "a failed retry says so once")
	store.online = true
	store.display_price = ""
	await Iap.start()
	ok(not Iap.available() and Iap.can_restore(), "missing product allows restoration only")
	store.display_price = "CA$3.99"
	await Iap.start()
	ok(store.products == ["daily_well_lifetime"] and Iap.price == store.display_price, "store supplies price")
	var fetches := store.fetches
	var reads := store.reads
	for i in 5:
		Iap._notification(NOTIFICATION_APPLICATION_RESUMED)
	ok(store.fetches == fetches and store.reads == reads + 5 and Iap.available(), "resuming rechecks ownership and keeps the price")
	store.online = false
	said.clear()
	await Iap.restore()
	ok(said == ["Couldn’t check purchases. Try again."] and Iap.available(), "a failed restore says so once")
	store.online = true
	store.restores = 0
	Save.well_clock = func() -> int: return Time.get_unix_time_from_datetime_string("2026-12-27T00:00:00")
	ok(Iap.daily_available() and Iap.can_restore() and not Save.data.daily_well_owned, "free Sunday keeps restore available")
	Save.well_clock = func() -> int: return Time.get_unix_time_from_datetime_string("2026-12-28T00:00:00")
	ok(not Iap.daily_available(), "Sunday does not grant Monday ownership")
	Iap.buy()
	Iap.buy()
	Iap.restore()
	ok(store.requests.size() == 1 and store.restores == 0 and Iap.busy, "one checkout at a time")
	var req: Variant = store.requests[0]
	ok(req.type == Types.ProductQueryType.IN_APP and req.request.apple.sku == Iap.PRODUCT and req.request.google.skus == [Iap.PRODUCT], "one-time purchase on both stores")
	said.clear()
	store.purchase_error.emit({"code": "user-cancelled"})
	ok(not Iap.daily_available() and Iap.available() and said.is_empty(), "cancelled payment allows retry")
	Iap.buy()
	store.purchase_error.emit({"code": "deferred-payment"})
	ok(said == ["Purchase pending approval"] and Iap.available(), "a purchase awaiting approval is not a failure")
	said.clear()
	Iap.buy()
	store.purchase_error.emit({"code": "service-error"})
	ok(said == ["Purchase didn’t go through"] and Iap.available(), "failed payment says so")
	Iap.buy()
	store.purchase_updated.emit({"productId": "other", "purchaseState": "purchased"})
	ok(Iap.busy and not Iap.daily_available(), "unrelated transaction ignored")
	store.purchase_updated.emit({"productId": Iap.PRODUCT, "purchaseState": "pending"})
	ok(not Iap.daily_available() and not Iap.busy and store.finished.is_empty(), "pending purchase grants nothing")
	store.purchase_updated.emit({"productId": Iap.PRODUCT, "purchaseState": "purchased"})
	Save.load_profile()
	ok(Iap.daily_available() and not Iap.available() and store.finished == [[Iap.PRODUCT, false]], "lifetime purchase saved and acknowledged")
	store.read_success = false
	await Iap.start()
	ok(Iap.daily_available(), "failed ownership check keeps cached access")
	store.read_success = true
	await Iap.start()
	ok(not Iap.daily_available(), "successful empty ownership check revokes access")
	var item := Types.PurchaseAndroid.new()
	item.product_id = Iap.PRODUCT
	item.purchase_state = Types.PurchaseState.PENDING
	store.purchases = [item]
	await Iap.restore()
	ok(not Iap.daily_available(), "pending restore remains locked")
	item.purchase_state = Types.PurchaseState.PURCHASED
	await Iap.restore()
	ok(Iap.daily_available() and store.restores == 2 and store.finished.size() == 2, "restore purchase")
	item.product_id = "remove_ads"
	item.is_acknowledged_android = true
	Save.data.daily_well_owned = false
	await Iap.start()
	ok(Iap.daily_available() and store.finished.size() == 2, "legacy purchaser retained without duplicate acknowledgement")
	store.disconnected.emit()
	ok(Iap.daily_available() and not Iap.busy, "disconnection preserves access")
	print("purchases done, fails=", fails)
	get_tree().quit(fails)
