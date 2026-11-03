event_inherited();
if (MuzzleFlashLight != undefined) MuzzleFlashLight.Destroy();
if(surface_exists(body_surface)){
	surface_free(body_surface);
}
if(infra_vision_light != undefined){
	infra_vision_light.Destroy();
}
if(FlashLight != undefined){
	FlashLight.Destroy();
}
var Keys = ds_map_keys_to_array(HitMap);
for (var i = 0; i < array_length(Keys); i++) {
    ds_map_destroy(HitMap[? Keys[i]]);
}
ds_map_destroy(HitMap);
