class_name PaletteEntry
extends RefCounted
## One block button in the palette and whether tapping it would work right now.
## When disabled, `reason` is an EditResult.Reason the UI can explain kindly.

var type: String = ""
var enabled: bool = true
var reason: int = EditResult.Reason.NONE
