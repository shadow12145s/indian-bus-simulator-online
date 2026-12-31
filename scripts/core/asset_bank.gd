class_name AssetBank
extends RefCounted
## Optional loader for Colab-baked 2K/4K PBR texture packs, HDRI sky panoramas
## and 44.1 kHz stereo WAV audio/music under res://assets/baked/.
## Always falls back safely to null when baked packs are absent (e.g. light headless runs).

const BAKED_ROOT := "res://assets/baked"
const TEX_DIR := "res://assets/baked/textures"
const SKY_DIR := "res://assets/baked/sky"
const AUDIO_DIR := "res://assets/baked/audio"
const MUSIC_DIR := "res://assets/baked/music"

static var _tex_cache: Dictionary = {}
static var _audio_cache: Dictionary = {}
static var _missing_cache: Dictionary = {}

static func has_baked_pack() -> bool:
	return ResourceLoader.exists(TEX_DIR + "/asphalt_albedo.png") or FileAccess.file_exists(TEX_DIR + "/asphalt_albedo.png")

static func load_texture(rel_name: String) -> Texture2D:
	var path := TEX_DIR + "/" + rel_name
	return _load_tex(path)

static func load_sky_panorama(time_id: String, weather_id: String) -> Texture2D:
	var specific := "%s/sky_%s_%s.png" % [SKY_DIR, time_id, weather_id]
	var tex := _load_tex(specific)
	if tex != null:
		return tex
	if weather_id in ["rain", "heavy_rain", "fog"]:
		tex = _load_tex("%s/sky_%s_%s.png" % [SKY_DIR, "overcast", weather_id])
		if tex != null:
			return tex
	return _load_tex("%s/sky_%s_sunny.png" % [SKY_DIR, time_id])

static func load_audio(rel_name: String) -> AudioStream:
	var path := AUDIO_DIR + "/" + rel_name
	return _load_audio(path)

static func load_music(rel_name: String) -> AudioStream:
	var path := MUSIC_DIR + "/" + rel_name
	return _load_audio(path)

static func _load_tex(path: String) -> Texture2D:
	if _tex_cache.has(path):
		return _tex_cache[path]
	if _missing_cache.has(path):
		return null
	if not ResourceLoader.exists(path):
		_missing_cache[path] = true
		return null
	var res := ResourceLoader.load(path)
	if res is Texture2D:
		_tex_cache[path] = res
		return res
	_missing_cache[path] = true
	return null

static func _load_audio(path: String) -> AudioStream:
	if _audio_cache.has(path):
		return _audio_cache[path]
	if _missing_cache.has(path):
		return null
	if not ResourceLoader.exists(path):
		_missing_cache[path] = true
		return null
	var res := ResourceLoader.load(path)
	if res is AudioStream:
		_audio_cache[path] = res
		return res
	_missing_cache[path] = true
	return null

static func apply_pbr_set(mat: StandardMaterial3D, set_name: String, uv_scale: Vector3 = Vector3.ONE, normal_scale: float = 1.0, triplanar: bool = true) -> bool:
	var albedo := load_texture(set_name + "_albedo.png")
	if albedo == null:
		return false
	mat.albedo_texture = albedo
	mat.albedo_color = Color.WHITE
	mat.uv1_scale = uv_scale
	mat.uv1_triplanar = triplanar
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	var normal := load_texture(set_name + "_normal.png")
	if normal != null:
		mat.normal_enabled = true
		mat.normal_texture = normal
		mat.normal_scale = normal_scale
	var rough := load_texture(set_name + "_roughness.png")
	if rough != null:
		mat.roughness = 1.0
		mat.roughness_texture = rough
		mat.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED
	var ao := load_texture(set_name + "_ao.png")
	if ao != null:
		mat.ao_enabled = true
		mat.ao_texture = ao
		mat.ao_light_affect = 0.65
		mat.ao_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED
	return true

static func baked_asset_count() -> Dictionary:
	var counts := {"textures": 0, "skies": 0, "audio": 0, "music": 0}
	for entry in [["textures", TEX_DIR], ["skies", SKY_DIR], ["audio", AUDIO_DIR], ["music", MUSIC_DIR]]:
		var dir := DirAccess.open(str(entry[1]))
		if dir != null:
			dir.list_dir_begin()
			var f := dir.get_next()
			while f != "":
				if not dir.current_is_dir() and not f.ends_with(".import"):
					counts[entry[0]] = int(counts[entry[0]]) + 1
				f = dir.get_next()
			dir.list_dir_end()
	return counts
