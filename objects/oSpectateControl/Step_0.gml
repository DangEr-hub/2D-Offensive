if(!instance_exists(global.local_player) || (global.local_player.stats.Health_points > 0
&& !(IS_NET && global.local_player.stats.Team == TEAM.NONE))){
	if (instance_exists(menu_button)) with (menu_button) zui_destroy();
	instance_destroy();
	exit;
}

if(!IS_NET && (!instance_exists(oGameController) || !oGameController.round_ended)){
	var living_teammate_found = false;
	for(var bot_index = 0; bot_index < array_length(candidate_bots); bot_index++){
		var candidate_bot = candidate_bots[bot_index];
		if(instance_exists(candidate_bot) && candidate_bot.stats.Team == global.local_player.stats.Team && candidate_bot.stats.Health_points > 0){
			living_teammate_found = true;
			break;
		}
	}
	if(!living_teammate_found && global.player_stats.Lifes <= 0 && !oDraw.spectating){
		round_end("Loss");
		exit;
	}
}

if(!oDraw.spectating) exit;

instance_activate_region(
	camera_get_view_x(CAM) - ACTIVATE_MARGIN,
	camera_get_view_y(CAM) - ACTIVATE_MARGIN,
	camera_get_view_width(CAM) + 2 * ACTIVATE_MARGIN,
	camera_get_view_height(CAM) + 2 * ACTIVATE_MARGIN,
	true
);

if(!instance_exists(oDraw.spectate_target) || oDraw.spectate_target.stats.Health_points <= 0
|| (IS_NET && oDraw.spectate_target.stats.Team == TEAM.NONE)){
	if(!select_next_bot() && !(IS_NET && global.local_player.stats.Team == TEAM.NONE)) show_menu();
	exit;
}

if(mouse_check_button_pressed(mb_left) && device_mouse_y_to_gui(0) < global.GuiH * .78){
	select_next_bot();
}

if (IS_NET ? oNetworkManager.round_resolved : (instance_exists(oGameController) && oGameController.round_ended)) exit;
if (!IS_NET && global.player_stats.Lifes > 0) exit;
if (!keyboard_check_pressed(global.KeyBinds[| KEY.TakeBot])) exit;
var bot = oDraw.spectate_target;
if (!instance_exists(bot) || bot.object_index != oBot || bot.stats.Team != global.local_player.stats.Team || bot.stats.Health_points <= 0) exit;
if (IS_NET) {
    if (oNetworkManager.is_server) server_take_bot(oNetworkManager.my_pid, bot.network_id, bot.network_spawn_sequence);
    else send_bot_take_request(bot.network_id, bot.network_spawn_sequence);
} else take_control_of_bot(bot);
