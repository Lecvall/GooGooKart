extends Resource
## Un échantillon par pas physique. Conserver les doubles du volant pour éviter une dérive du lacet.
@export var points := PackedVector3Array()
@export var volant := PackedFloat64Array()
## Bits 0 à 2 : drift maintenu, appui, frein.
@export var boutons := PackedByteArray()
@export var portes := PackedInt32Array()
## Deux vecteurs par secteur pour reprendre la conduite après un écart.
@export var secteurs := PackedVector4Array()
@export var profil := Vector4.ZERO

static func suffixe(seconde: bool, relance: bool) -> String:
	return ("_file2" if seconde else "") + ("_relance" if relance else "")

static func chemin(piste: String, cc: int, seconde := false, relance := false) -> String:
	return "res://bots/tas/%s_%d%s.res" % [piste, cc, suffixe(seconde, relance)]
