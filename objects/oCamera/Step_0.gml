// Step Event of oCamera
if(instance_exists(global.local_player) && instance_exists(oDraw)){
	if (oDraw.PauseMenu == false && (oDraw.RespawnMenu == false || oDraw.spectating)) {
		if (oDraw.spectating && instance_exists(oDraw.spectate_target)) {
			camera_set_xy(oDraw.spectate_target.x, oDraw.spectate_target.y,
				oDraw.spectate_target.crosshair_x, oDraw.spectate_target.crosshair_y, Speed);
		} else if ((global.local_player.player_can_shoot || global.local_player.moving_state == STATES_PLAYER.car_state) && !global.my_console[? "active"]) {
		    camera_set_xy(global.local_player.x, global.local_player.y, mouse_x, mouse_y, Speed);
	    }
	}
}


