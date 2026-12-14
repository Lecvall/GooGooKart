extends Resource
## Un échantillon par pas physique. Conserver les doubles du volant pour éviter une dérive du lacet.
@export var points := PackedVector3Array()
@export var volant := PackedFloat64Array()
## Bits 0 à 2 : drift maintenu, appui, frein.
@export var boutons := PackedByteArray()
@export var portes := PackedInt32Array()
@export var profil := Vector4.ZERO

static func chemin(piste: String, cc: int) -> String:
	return "res://bots/tas/%s_%d.res" % [piste, cc]
