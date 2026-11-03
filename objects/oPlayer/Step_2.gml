if(is_local == true){
	// Po případném odstrčení během Stepu ponecháme řidiče přesně ve středu auta.
	if (moving_state == STATES_PLAYER.car_state && instance_exists(car_object)) {
		x = car_object.x;
		y = car_object.y;
	}
	// Stav budovy vychází z konečné pozice hráče, i po odstrčení nebo respawnu.
	current_building_id = -1;
	var player_roof = roof_at_position(x, y);
	if(player_roof != noone){
		current_building_id = player_roof.building_id;
	}

	var knife_offset_x = 40;
	var knife_offset_y = -5;

	if(knife_attack_timer != -1 || Flashed == true){
		knife_offset_x = 30;
		knife_offset_y = 35;
	}
	
	if(moving_state == STATES_PLAYER.prone_state){
		knife_offset_x = 100;
		knife_offset_y = -3;
		
		if(knife_attack_timer != -1 || Flashed == true){
			knife_offset_x = 100;
			knife_offset_y = 34;
		}
	}
	var knife_x = x + lengthdir_x(knife_offset_x, RotationAngle) - lengthdir_y(knife_offset_y, RotationAngle);
	var knife_y = y + lengthdir_y(knife_offset_x, RotationAngle) + lengthdir_x(knife_offset_y, RotationAngle);

	// Update the knife's position
	Knife.x = knife_x;
	Knife.y = knife_y;
}


