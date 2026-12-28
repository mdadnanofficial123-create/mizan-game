extends SpotLight3D
## The dipped headlights of the vehicle one drives: a real light with real shadows on what stands ahead. The pattern on the road with its
## sharp upper edge comes from headlight.gdshader, as for every other vehicle. A picture in the light itself (`light_projector`) would do
## both, but Godot 4.7.2 loses count of such lights when they go out ("projector_count==0 - BUG!"), so it is not used.

func _init() -> void:
	light_color = Color("fff1d6")
	spot_range = 34.0
	spot_angle = 30.0
	spot_attenuation = 1.0
	spot_angle_attenuation = 0.9
	light_volumetric_fog_energy = 0.7
	light_specular = 0.6
	shadow_enabled = true
	shadow_blur = 1.2
	visible = false

## `on` 0 to 1.
func shine(on: float) -> void:
	if visible != (on > 0.01):
		visible = on > 0.01
	light_energy = 5.0 * on
