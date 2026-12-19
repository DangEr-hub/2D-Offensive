if (VisibilityTimer > 0) {
	VisibilityTimer--;
} else {
	Visible = false;
}

if (check_vis_timer > 0) {
	check_vis_timer--;
} else if (instance_exists(global.local_player)) {
	check_vis_timer = check_vis_time;
	var observer = global.local_player;
	if (instance_exists(oDraw) && oDraw.spectating && instance_exists(oDraw.spectate_target)) observer = oDraw.spectate_target;
	var in_fov = object_in_fov(observer);

	if (in_fov
	&& collision_line(x, y, observer.x, observer.y, oParentTile, true, false) == noone
	&& collision_line(x, y, observer.x, observer.y, oSmokeTile, true, false) == noone) {
		Visible = true;
		VisibilityTimer = VISIBILITY_TIME * 5;
	}
}

tick_timer--;

if (tick_timer <= 0) {
	tick_timer = tick_interval;
	tick_pulse_timer = tick_pulse_duration;
	play_sound(x, y, snd_Beep);
}

if (tick_pulse_timer > 0) {
	image_index = 1;
	tick_pulse_timer--;
} else {
	image_index = 0;
}

if (tick_light != undefined) {
	tick_light.x = x;
	tick_light.y = y;
	tick_light.alpha = image_index == 1 && Visible;
}
