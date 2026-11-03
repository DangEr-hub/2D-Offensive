
if(transparent == true){
	var viewed_building = global.local_player.current_building_id;
	if (instance_exists(oDraw) && oDraw.spectating && instance_exists(oDraw.spectate_target)) {
		var viewed_roof = global.local_player.roof_at_position(oDraw.spectate_target.x, oDraw.spectate_target.y);
		viewed_building = instance_exists(viewed_roof) ? viewed_roof.building_id : -1;
	}
	target_alpha = viewed_building == building_id ? 0 : 1;
}

image_alpha = lerp(image_alpha, target_alpha, fade_speed);

if(image_alpha < 0.1) image_alpha = 0;
if(image_alpha > 0.9) image_alpha = 1;