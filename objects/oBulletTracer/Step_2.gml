if (!Visible) {
	var observer = global.local_player;
	if (instance_exists(oDraw) && oDraw.spectating && instance_exists(oDraw.spectate_target)) observer = oDraw.spectate_target;
	if (object_in_fov(observer)) Visible = true;
}
if (is_struct(LightObject)) LightObject.visible = Visible;
if (is_struct(infra_vision_light)) infra_vision_light.visible = Visible;

if(stats.Penetration_damage > 100){
	instance_destroy(id);
}
