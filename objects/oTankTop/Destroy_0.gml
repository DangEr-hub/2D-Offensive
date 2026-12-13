/// @description Insert description here
// You can write your code in this editor
if (!is_undefined(occluder)) {
	occluder.Destroy();
	occluder = undefined;
}
oLightRenderer.lighting.RefreshStaticOccluders();
sprite_explode(30, 10, round(stats.Damage / 10), round(stats.Damage / 100), 5, 10, 5, 0, 0, 1, c_white, 0, -1, image_index);



















