event_inherited();
if (is_struct(MuzzleFlashLight)) MuzzleFlashLight.Destroy();
if(surface_exists(body_surface)){
	surface_free(body_surface);
}
if(is_struct(infra_vision_light)){
	infra_vision_light.Destroy();
}
if(is_struct(FlashLight)){
	FlashLight.Destroy();
}
var Keys = ds_map_keys_to_array(HitMap);
if (!is_array(Keys)) Keys = [];
for (var i = 0; i < array_length(Keys); i++) {
    ds_map_destroy(HitMap[? Keys[i]]);
}
ds_map_destroy(HitMap);
