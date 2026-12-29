@tool
extends EditorPlugin

var _export: AgeCheckExport


func _enter_tree() -> void:
	_export = AgeCheckExport.new()
	add_export_plugin(_export)


func _exit_tree() -> void:
	remove_export_plugin(_export)


class AgeCheckExport extends EditorExportPlugin:
	# tools/build_licences.py and tests/licences.gd read this line.
	const ANDROID_LIBRARIES := ["com.google.android.play:age-signals:0.0.6"]
	const IOS_LIBRARY := "res://addons/age-check/ios/AgeCheck.xcframework"

	func _get_name() -> String:
		return "AgeCheck"

	func _supports_platform(platform: EditorExportPlatform) -> bool:
		return platform is EditorExportPlatformAndroid or platform is EditorExportPlatformIOS

	func _get_android_libraries(_platform: EditorExportPlatform, _debug: bool) -> PackedStringArray:
		return ["res://addons/age-check/android/AgeCheck.aar"]

	func _get_android_dependencies(_platform: EditorExportPlatform, _debug: bool) -> PackedStringArray:
		return PackedStringArray(ANDROID_LIBRARIES)

	func _export_begin(features: PackedStringArray, _debug: bool, _path: String, _flags: int) -> void:
		if not features.has("ios"):
			return
		if not DirAccess.dir_exists_absolute(IOS_LIBRARY):
			push_error("Run addons/age-check/native/ios/build.sh on a Mac before exporting for iOS")
		# Phones older than iOS 26 don't have this framework.
		add_apple_embedded_platform_linker_flags("-weak_framework DeclaredAgeRange")
