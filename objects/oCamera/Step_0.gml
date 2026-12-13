// Step Event of oCamera
if(instance_exists(global.local_player) && instance_exists(oDraw)){
	if (oDraw.PauseMenu == false && (oDraw.RespawnMenu == false || oDraw.spectating)) {
		if (oDraw.spectating && instance_exists(oDraw.spectate_target)) {
			camera_set_xy(oDraw.spectate_target.x, oDraw.spectate_target.y,
				oDraw.spectate_target.crosshair_x, oDraw.spectate_target.crosshair_y, Speed);
		} else if (!global.my_console[? "active"]) {
			var player = global.local_player;
			var can_follow = player.player_can_shoot || player.moving_state == STATES_PLAYER.car_state;
			if (!IS_NET) {
				// Kamera sleduje hrace i pri docasnem zakazu strelby.
				can_follow = player.stats.Health_points > 0 && player.stats.Team != TEAM.NONE
					&& !instance_exists(oChooseTeam) && !instance_exists(oInventory)
					&& !instance_exists(oBuyMenu) && !instance_exists(oWeaponAttachments)
					&& !instance_exists(oTerminal) && !instance_exists(oMortarMenu);
			}
            // Mys prevedeme do sveta bez otresu, jinak by se shake vracel do sledovani.
            var follow_mouse_x = camera_get_view_x(CAM) - shake_offset_x
                + device_mouse_x_to_gui(0) / display_get_gui_width() * camera_get_view_width(CAM);
            var follow_mouse_y = camera_get_view_y(CAM) - shake_offset_y
                + device_mouse_y_to_gui(0) / display_get_gui_height() * camera_get_view_height(CAM);
			if (can_follow) camera_set_xy(player.x, player.y, follow_mouse_x, follow_mouse_y, Speed);
		}
	}
}


