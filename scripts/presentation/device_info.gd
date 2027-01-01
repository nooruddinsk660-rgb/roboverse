class_name DeviceInfo
extends RefCounted
## What the phone's graphics and screen are doing, as plain lines for the info
## panel. When something looks wrong on a phone, a screenshot of this panel tells
## me why, without needing a cable or a log.


static func lines(extra: PackedStringArray = PackedStringArray()) -> PackedStringArray:
	var out := PackedStringArray()
	out.append("Godot %s" % Engine.get_version_info().get("string", "?"))
	out.append("System: %s %s" % [OS.get_name(), OS.get_version()])
	out.append("Model: %s" % _or_unknown(OS.get_model_name()))
	out.append("Renderer: %s (%s)" % [_or_unknown(RenderingServer.get_current_rendering_method()),
			_or_unknown(RenderingServer.get_current_rendering_driver_name())])
	out.append("Graphics: %s" % _or_unknown(RenderingServer.get_video_adapter_name()))
	out.append("Vendor: %s" % _or_unknown(RenderingServer.get_video_adapter_vendor()))
	out.append("API: %s" % _or_unknown(RenderingServer.get_video_adapter_api_version()))
	out.append("Window: %s  Screen: %s  DPI: %d" % [
			str(DisplayServer.window_get_size()), str(DisplayServer.screen_get_size()), DisplayServer.screen_get_dpi()])
	out.append("Audio mix rate: %d" % int(AudioServer.get_mix_rate()))
	out.append("FPS: %d" % int(Engine.get_frames_per_second()))
	out.append_array(extra)
	return out


static func _or_unknown(text: String) -> String:
	return text if not text.is_empty() else "unknown"
