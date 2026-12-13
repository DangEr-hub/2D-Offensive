shutdown_trace("oDraw cleanup begin");

if (wind_sound != -1) audio_stop_sound(wind_sound);
if (river_sound != -1) audio_stop_sound(river_sound);
if (audio_emitter_exists(river_emitter)) audio_emitter_free(river_emitter);
shutdown_trace("oDraw cleanup: ambient audio released");

if(player_has_machine_gun()){
	for(var i = INDEX.slot_scope; i <= INDEX.slot_suppressor; i++){
		global.Inventory[# OtherSlot.Primary, i] = ITEM.None;
	}
	global.Inventory[# OtherSlot.Primary, INDEX.slot_id] = ITEM.None;
	global.Inventory[# OtherSlot.Primary, INDEX.slot_ammo] = 0;
	global.Inventory[# OtherSlot.Primary, INDEX.slot_clip_ammo] = 0;
	global.ItemIndex[# global.Inventory[# OtherSlot.Primary, INDEX.slot_id], ITEMSTATS.MaxAmmo] = 0;
}
with (objZUIMain) zui_destroy();
shutdown_trace("oDraw cleanup: GUI released");
/*surface_free(NightVisionSurface);
surface_free(zoomSurface);
surface_free(GrayScaleSurface);
surface_free(BlurSurface);
surface_free(Surface1);
surface_free(Surface2);*/

ds_list_destroy(hazePoints);
ds_list_destroy(hazeAreas);
shutdown_trace("oDraw cleanup: haze lists released");
//surface_free(hazeSurf);

if surface_exists(post_surface) surface_free(post_surface);
if surface_exists(aimpunch_surface) surface_free(aimpunch_surface);
if surface_exists(aimpunch_temp_surface) surface_free(aimpunch_temp_surface);
if surface_exists(haze_point_surface) surface_free(haze_point_surface);
if surface_exists(haze_final_surface) surface_free(haze_final_surface);
if surface_exists(nightvision_surface) surface_free(nightvision_surface);
if surface_exists(bloom_surface1) surface_free(bloom_surface1);
if surface_exists(bloom_surface2) surface_free(bloom_surface2);
if surface_exists(final_surface) surface_free(final_surface);
if surface_exists(zoomSurface) surface_free(zoomSurface);
if surface_exists(BlackoutSurface) surface_free(BlackoutSurface);
shutdown_trace("oDraw cleanup: postprocess surfaces released");


if (BackGround >= 0 && surface_exists(BackGround)) surface_free(BackGround);

shutdown_trace("oDraw cleanup finished");
