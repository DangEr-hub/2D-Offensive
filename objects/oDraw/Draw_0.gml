if(global.draw_other_models == true){
	draw_spawn_areas(global.MapID);
}

if (global.draw_fov && instance_exists(global.local_player)) {
	var previous_color = draw_get_color();
	draw_set_color(c_aqua);
	with (global.local_player) {
		draw_triangle(cx, cy, ax, ay, bx, by, true);
	}
	draw_set_color(previous_color);
}

if(PauseMenu == true || RespawnMenu == true){
	if (BackGround >= 0 && surface_exists(BackGround)) {
		draw_surface_stretched(BackGround, camera_get_view_x(CAM), camera_get_view_y(CAM), global.CameraWidth, global.CameraHeight);
	}	
}
