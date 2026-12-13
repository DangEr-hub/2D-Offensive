if (room != rm_main_menu) {
    shake_offset_x = 0;
    shake_offset_y = 0;
	view_enabled = true;
	view_visible[0] = true;

	if (CAM != -1) {
		// Polohu ridi oCamera; automaticke sledovani z Room Editoru vypneme.
		camera_set_view_target(CAM, noone);
		camera_set_view_angle(CAM, 0);
		rotation_angle = 0;
		rotation_target = 0;
		rotation_direction = 1;
		var player = get_local_player();
		if (instance_exists(player)) {
			var view_width_px = camera_get_view_width(CAM);
			var view_height_px = camera_get_view_height(CAM);
			x = player.x;
			y = player.y;
			var view_left = clamp(x - view_width_px * .5, 0, max(0, room_width - view_width_px));
			var view_top = clamp(y - view_height_px * .5, 0, max(0, room_height - view_height_px));
			camera_set_view_pos(CAM, view_left, view_top);
		}
	}
}

