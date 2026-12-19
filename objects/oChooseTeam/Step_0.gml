event_inherited();
if (IS_NET && instance_exists(global.local_player)) {
	var team_limit = max(0, floor(global.MapProperties[# global.MapID, MAP_STAT.max_players]));
	var bot_counts = array_create(TEAM.TERRORIST + 1, 0);
	var bot_ids = ds_map_keys_to_array(oNetworkManager.bot_registry);
	if (!is_array(bot_ids)) bot_ids = [];
	for (var bot_index = 0; bot_index < array_length(bot_ids); bot_index++) {
		var bot_stats = network_actor_stats(bot_ids[bot_index]);
		if (!is_struct(bot_stats)) continue;
		if (variable_struct_exists(bot_stats, "network_removal") && !bot_stats.network_removal.died) continue;
		if (bot_stats.Team == TEAM.POLICE || bot_stats.Team == TEAM.TERRORIST) bot_counts[bot_stats.Team]++;
	}
	for (var team_id = TEAM.POLICE; team_id <= TEAM.TERRORIST; team_id++) {
		var team_button = team_buttons[team_id];
		if (!instance_exists(team_button)) continue;
		var player_count = multiplayer_team_player_count(team_id);
		var free_slots = max(0, team_limit - player_count);
		var can_select = global.local_player.stats.Team == team_id || free_slots > 0;
		team_button.caption = team_id == TEAM.POLICE ? (can_select ? "Police" : "Police full") : (can_select ? "Terrorists" : "Terrorists full");
		team_button.caption_color = can_select ? c_white : c_gray;
		var team_label = team_labels[team_id];
		if (instance_exists(team_label)) {
			team_label.caption = tr("Players") + ": " + string(player_count) + "/" + string(team_limit)
				+ "\n" + tr("Bots") + ": " + string(bot_counts[team_id]);
		}
	}
}
if (chosen_team == TEAM.NONE || !instance_exists(global.local_player)) exit;

if (global.local_player.stats.Team == chosen_team) {
	if (IS_NET && oNetworkManager.round_resolved && instance_exists(oGameController)) {
		oGameController.player_win = oNetworkManager.last_round_winner == chosen_team;
	}
	global.local_player.player_can_shoot = global.local_player.stats.Health_points > 0;
	global.local_player.visible = global.local_player.stats.Health_points > 0;
	oDraw.spectating = false;
	oDraw.spectate_target = noone;
	if (!return_to_respawn && !oDraw.PauseMenu && !oDraw.RespawnMenu && !oDraw.GameEndMenu) {
		oDraw.alarm[0] = -1;
		if (!IS_NET) instance_activate_all();
		instance_activate_object(oCamera);
		with (oCamera) event_perform(ev_other, ev_room_start);
	}
	if (return_to_respawn) oDraw.team_menu_return_respawn = true;
	with (objUIBlack) zui_destroy();
	zui_destroy();
	exit;
}

if (IS_NET && !oNetworkManager.is_server) {
	request_timer++;
	if (request_timer >= 30) {
		request_timer = 0;
		send_team_select_client(chosen_team);
	}
}
