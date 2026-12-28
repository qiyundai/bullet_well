extends Node

signal purchase_updated(purchase: Dictionary)
signal purchase_error(error: Dictionary)
signal disconnected

var display_price := "$2.99"
var requests: Array = []
var finished: Array = []
var products: Array = []
var purchases: Array = []
var read_success := true
var online := true
var restores := 0
var fetches := 0
var reads := 0


func is_stub_mode() -> bool:
	return false


func init_connection() -> bool:
	if not online:
		purchase_error.emit({"code": "billing-unavailable", "method": "initConnection"})
	return online


func fetch_products(req: Variant) -> Array:
	products = req.skus
	fetches += 1
	return [{"id": Iap.PRODUCT, "display_price": display_price}]


func request_purchase(props: Variant) -> void:
	requests.append(props)


func restore_purchases() -> Dictionary:
	restores += 1
	if not online:
		purchase_error.emit({"code": "service-error", "method": "restorePurchases"})
	return {"success": online}


func get_available_purchases_result() -> Dictionary:
	reads += 1
	return {"success": read_success, "purchases": purchases}


func finish_transaction(p: Variant, consumable: bool) -> void:
	finished.append([p.product_id, consumable])


func finish_transaction_dict(p: Dictionary, consumable: bool) -> void:
	finished.append([p.productId, consumable])
