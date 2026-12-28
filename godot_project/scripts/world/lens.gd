extends CompositorEffect
## Light motion blur and film grain, over the finished picture and below everything that is written on it. Each has a switch in the
## settings. The blur follows how each point of the picture moved, so the car one sits in stays sharp while the street rushes by.

const FILE := "res://assets/shaders/lens.glsl"
const KEEP := "res://assets/shaders/lens_copy.glsl"
static var blur_share := 0.32  # The shutter is open for this share of a frame at 60 pictures a second.
static var grain_share := 0.022

static var pace := 0.0  # 0: nothing is drawn out, 1: all of it. Set by day_light.gd: only at speed, never when one just looks round.
static var last: CompositorEffect  # The one in use.

var blurs := true
var grains := true
var rd: RenderingDevice
var shader: RID
var pipeline: RID
var keeper: RID
var keeping: RID
var smooth: RID
var copy: RID
var copy_size := Vector2i.ZERO

func _init() -> void:
	effect_callback_type = EFFECT_CALLBACK_TYPE_POST_TRANSPARENT
	needs_motion_vectors = true
	last = self
	RenderingServer.call_on_render_thread(_make)

func _make() -> void:
	rd = RenderingServer.get_rendering_device()
	if rd == null:
		return
	shader = rd.shader_create_from_spirv((load(FILE) as RDShaderFile).get_spirv())
	pipeline = rd.compute_pipeline_create(shader)
	keeper = rd.shader_create_from_spirv((load(KEEP) as RDShaderFile).get_spirv())
	keeping = rd.compute_pipeline_create(keeper)
	var s := RDSamplerState.new()
	s.min_filter = RenderingDevice.SAMPLER_FILTER_LINEAR
	s.mag_filter = RenderingDevice.SAMPLER_FILTER_LINEAR
	smooth = rd.sampler_create(s)

func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE and rd:
		for r: RID in [copy, shader, keeper, smooth]:
			if r.is_valid():
				rd.free_rid(r)

## From the settings.
func choose(blur: bool, grain: bool) -> void:
	blurs = blur
	grains = grain
	needs_motion_vectors = blur
	enabled = blur or grain

func _render_callback(_type: int, data: RenderData) -> void:
	var buffers := data.get_render_scene_buffers() as RenderSceneBuffersRD
	if rd == null or not pipeline.is_valid() or buffers == null:
		return
	var size := buffers.get_internal_size()
	if size.x == 0 or size.y == 0:
		return
	if pace <= 0.01 and not grains:
		return
	var picture := buffers.get_color_layer(0)
	if size != copy_size or not copy.is_valid():
		if copy.is_valid():
			rd.free_rid(copy)
		var f := RDTextureFormat.new()
		f.width = size.x
		f.height = size.y
		f.format = RenderingDevice.DATA_FORMAT_R16G16B16A16_SFLOAT
		f.usage_bits = RenderingDevice.TEXTURE_USAGE_SAMPLING_BIT | RenderingDevice.TEXTURE_USAGE_STORAGE_BIT
		copy = rd.texture_create(f, RDTextureView.new())
		copy_size = size
	var keep := UniformSetCacheRD.get_cache(keeper, 0, [_uniform(0, [picture], RenderingDevice.UNIFORM_TYPE_IMAGE), _uniform(1, [copy], RenderingDevice.UNIFORM_TYPE_IMAGE)])
	var moved := buffers.get_velocity_layer(0) if blurs else RID()
	var set_ := UniformSetCacheRD.get_cache(shader, 0, [_uniform(0, [picture], RenderingDevice.UNIFORM_TYPE_IMAGE), _uniform(1, [smooth, copy], RenderingDevice.UNIFORM_TYPE_SAMPLER_WITH_TEXTURE), _uniform(2, [smooth, moved if moved.is_valid() else copy], RenderingDevice.UNIFORM_TYPE_SAMPLER_WITH_TEXTURE)])
	# The same length of the streaks at any number of pictures a second.
	var share := blur_share * pace * clampf(Engine.get_frames_per_second() / 60.0, 0.4, 2.5) if blurs and moved.is_valid() else 0.0
	var push := PackedFloat32Array([size.x, size.y, share, grain_share if grains else 0.0, fmod(Time.get_ticks_msec() * 0.001, 60.0), 0.035, 1.0, 0.0]).to_byte_array()
	var list := rd.compute_list_begin()
	rd.compute_list_bind_compute_pipeline(list, keeping)
	rd.compute_list_bind_uniform_set(list, keep, 0)
	rd.compute_list_dispatch(list, ceili(size.x / 8.0), ceili(size.y / 8.0), 1)
	rd.compute_list_add_barrier(list)
	rd.compute_list_bind_compute_pipeline(list, pipeline)
	rd.compute_list_bind_uniform_set(list, set_, 0)
	rd.compute_list_set_push_constant(list, push, push.size())
	rd.compute_list_dispatch(list, ceili(size.x / 8.0), ceili(size.y / 8.0), 1)
	rd.compute_list_end()

func _uniform(at: int, ids: Array, type: int) -> RDUniform:
	var u := RDUniform.new()
	u.uniform_type = type
	u.binding = at
	for r: RID in ids:
		u.add_id(r)
	return u
