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


func is_stub_mode() -> bool:
	return false


func init_connection() -> bool:
	return online


func fetch_products(req: Variant) -> Array:
	products = req.skus
	return [{"id": Iap.PRODUCT, "display_price": display_price}]


func request_purchase(props: Variant) -> void:
	requests.append(props)


func restore_purchases() -> Dictionary:
	restores += 1
	return {"success": online}


func get_available_purchases_result() -> Dictionary:
	return {"success": read_success, "purchases": purchases}


func finish_transaction(p: Variant, consumable: bool) -> void:
	finished.append([p.product_id, consumable])


func finish_transaction_dict(p: Dictionary, consumable: bool) -> void:
	finished.append([p.productId, consumable])
