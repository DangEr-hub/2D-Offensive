if(global.draw_other_models == true){
	draw_spawn_areas(global.MapID);
}


if(PauseMenu == true || RespawnMenu == true){
	if (BackGround >= 0 && surface_exists(BackGround)) {
		draw_surface_stretched(BackGround, camera_get_view_x(CAM), camera_get_view_y(CAM), global.CameraWidth, global.CameraHeight);
	}	
}
