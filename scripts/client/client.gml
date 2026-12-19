// Klient: odesilani pozadavku a aplikace stavu ze serveru.
// Synchronizace specificka pouze pro boty je v bot_network.

#region Pripojeni a odpojeni

function connect_to_server(ip, port) {
    with (oNetworkManager) {
		if (settings_restored) singleplayer_settings = network_capture_singleplayer_settings();
		settings_restored = false;
		save_game(); // Uložíme vlastní SP preference ještě před převzetím pravidel hostitele.
		global.sudo = false;
		global.GodMode = false;
		global.PlayerInaccuracy = 1;
		pending_buy_item = ITEM.None;
		pending_pickup = undefined;
        server_ip = ip;
        server_port = port;
        client_socket = network_create_socket(network_type);
		is_server = false;
        
        if (client_socket < 0) {
			network_restore_singleplayer_settings();
            show_debug_message("Failed to create client socket!");return false;
        }
        
        buffer_seek(send_buffer, buffer_seek_start, 0);
        buffer_write(send_buffer, buffer_u8, PACKET.CONNECT_REQUEST);
        buffer_write(send_buffer, buffer_u32, send_sequence++);
        buffer_write(send_buffer, buffer_string, "Player_" + string(irandom(9999)));
		buffer_write(send_buffer, buffer_f32, global.game_struct.Multi_ep);
		buffer_write(send_buffer, buffer_f32, global.game_struct.Multi_rd);
		buffer_write(send_buffer, buffer_u32, global.game_struct.Multi_history.Played_games);

        var result = network_send_udp(client_socket, server_ip, server_port, send_buffer, buffer_tell(send_buffer));
        	
        return true;
    }
}

function handle_client_receive(sender_ip, sender_port) {
    with (oNetworkManager) {
		if (sender_ip != server_ip || sender_port != server_port) return;
		last_server_packet_time = current_time;
        buffer_seek(receive_buffer, buffer_seek_start, 0);
        
        var packet_type = buffer_read(receive_buffer, buffer_u8);
        var sequence = buffer_read(receive_buffer, buffer_u32);
		if (packet_type != PACKET.CONNECT_ACCEPT
		&& (room != rm_ServerTest || !layer_exists("LivingO") || !layer_exists("ItemsO")
		|| !layer_exists("OtherO") || !instance_exists(global.local_player) || !instance_exists(oLightRenderer))) {
			return;
		}
		
        
		if (sequence < match_start_sequence) return;
		if (packet_type == PACKET.INIT && sequence < round_reset_sequence) { send_request_init(); return; }

        switch (packet_type) {
            case PACKET.CONNECT_ACCEPT: handle_connect_accept(); break;
                
			case PACKET.TICK_UPDATE: handle_tick_update_client(sequence); break;
                
            case PACKET.PROJECTILE_SPAWN: handle_projectile_spawn_client(sequence); break;
                
            case PACKET.DISCONNECT: handle_player_disconnect_client(); break;
			
            case PACKET.EQUIP_SYNC: handle_equipment_update_client(); break;
			
			case PACKET.OBJECT_SYNC: handle_object_sync_client(sequence); break;
			
			case PACKET.HIT: handle_hit_client(sequence); break;
			
            case PACKET.WEAPON_SYNC: handle_weapon_update_client(sequence); break;
			
			case PACKET.INIT:
				handle_init_sync_client(sequence);
				if (match_init_pending) {
					match_init_pending = false;
					equipment_sync = true;
					weapon_sync = true;
				}
				break;
			
			case PACKET.WEATHER_SYNC: handle_weather_update_client(); break;
			
			case PACKET.OBJECT_POS_SYNC: handle_object_pos_sync_client(sequence); break;
			
			case PACKET.PLAYER_DEATH: handle_player_death_client(sequence); break;
			
			case PACKET.PLAYER_RESPAWN: handle_player_respawn_client(sequence); break;
			
			case PACKET.PING: handle_ping_response_client(); break;
			
			case PACKET.BIRD_SYNC: handle_bird_sync_client(); break;

			case PACKET.GRENADE_SYNC: handle_grenade_sync_client(sequence); break;

			case PACKET.AIRPLANE_SYNC: handle_airplane_sync_client(sequence); break;

			case PACKET.STATS_SYNC: handle_stats_sync_client(sequence); break;

			case PACKET.ROUND_END: handle_round_end_client(sequence); break;

			case PACKET.BOMB_SYNC: handle_bomb_sync_client(sequence); break;

			case PACKET.ITEM_USE_SYNC: handle_item_use_update_client(); break;

			case PACKET.HOSTAGE_SYNC: handle_hostage_sync_client(sequence); break;

			case PACKET.ITEM_ACTION_SYNC: handle_item_action_client(); break;

			case PACKET.MACHINE_GUN_SYNC: handle_machine_gun_sync_client(sequence); break;

			case PACKET.SUDO_SYNC: handle_sudo_sync_client(); break;
			case PACKET.LASER_SYNC: handle_laser_sync_client(sequence); break;
			case PACKET.BUY_ITEM: handle_buy_result_client(); break;
			case PACKET.MATCH_STATE: handle_match_state_client(sequence); break;
			case PACKET.RATING: handle_ratings_client(sequence); break;
			case PACKET.BOT_SYNC: handle_bot_sync_client(sequence); break;
			case PACKET.TEAM_SELECT: handle_team_select_client(sequence); break;
			
        }
    }
}

function handle_connect_accept() {
    with (oNetworkManager) {
		if (is_connected) return;
        my_pid = buffer_read(receive_buffer, buffer_u8);
		join_spawn = array_create(2);
		join_spawn[0] = buffer_read(receive_buffer, buffer_f16);
		join_spawn[1] = buffer_read(receive_buffer, buffer_f16);
		match_number = buffer_read(receive_buffer, buffer_u32);
		match_start_sequence = buffer_read(receive_buffer, buffer_u32);
		match_init_pending = match_number > 0;
		var settings = network_sudo_settings();
		for (var setting_index = 0; setting_index < array_length(settings); setting_index++) {
			var setting_value = buffer_read(receive_buffer, buffer_f32);
			network_apply_sudo_setting(settings[setting_index][1], setting_value);
		}
        is_connected = true;
		global.MapID = MAP.DesertMP;
		global.player_stats.Player_team = TEAM.NONE;
		global.player_stats.Money = ROUND_STARTING_MONEY;
		global.game_struct.Rounds_win = 0;
		global.game_struct.Rounds_lost = 0;
		global.game_struct.Match_kills = 0;
		global.game_struct.Match_assists = 0;
		global.game_struct.Match_deaths = 0;
		career_stat_totals = array_create(15, 0);
		ds_grid_clear(global.Inventory, 0);
		ds_grid_clear(global.MouseSlot, 0);
		reset_player_door_keys();
		server_disconnect_handled = false;
		last_server_packet_time = current_time;
		instance_activate_object(oCamera);
        show_debug_message("Connected! My player ID: " + string(my_pid));
        room_goto(rm_ServerTest);
    }
}

function client_spawn_disconnected_weapon(drop_x, drop_y, item_id, ammo, clip_ammo, scope, barrel, grip, suppressor) {
	if (item_id <= ITEM.None || item_id >= ITEM.Total) return noone;

	var dropped_weapon = instance_create_layer(drop_x, drop_y, "ItemsO", oItems);
	dropped_weapon.image_index = item_id;
	dropped_weapon.scope_attachment = scope;
	dropped_weapon.barrel_attachment = barrel;
	dropped_weapon.grip_attachment = grip;
	dropped_weapon.suppressor_attachment = suppressor;
	dropped_weapon.Ammo = ammo;
	dropped_weapon.ClipAmmo = clip_ammo;
	dropped_weapon.Amount = 1;
	dropped_weapon.alarm[0] = 1;
	return dropped_weapon;
}

function client_remove_remote_player(pid) {
	with (oNetworkManager) {
		var machine_gun = find_machine_gun_by_pid(pid);
		if (instance_exists(machine_gun)) {
			machine_gun.stats.Object = noone;
			machine_gun.operator_pid = -1;
		}

		var player = find_instance_by_network_id(oPlayer, pid);
		if (instance_exists(player)) instance_destroy(player);

		if (ds_map_exists(player_states, pid)) {
			var player_data = ds_map_find_value(player_states, pid);
			if (ds_exists(player_data, ds_type_map)) ds_map_destroy(player_data);
			ds_map_delete(player_states, pid);
		}
	}
}

function client_drop_cached_remote_weapon(pid) {
	with (oNetworkManager) {
		if (!ds_map_exists(player_states, pid)) return false;

		var player_data = ds_map_find_value(player_states, pid);
		if (!ds_exists(player_data, ds_type_map)) return false;

		var item_id = ds_map_find_value(player_data, "weapon_id");
		if (is_undefined(item_id) || item_id <= ITEM.None || item_id >= ITEM.Total) return false;

		var drop_x = ds_map_find_value(player_data, "x");
		var drop_y = ds_map_find_value(player_data, "y");
		var player = find_instance_by_network_id(oPlayer, pid);
		if (instance_exists(player)) {
			drop_x = player.x;
			drop_y = player.y;
		}
		if (is_undefined(drop_x)) drop_x = 0;
		if (is_undefined(drop_y)) drop_y = 0;

		var ammo = ds_map_find_value(player_data, "weapon_ammo");
		var clip_ammo = ds_map_find_value(player_data, "weapon_clip_ammo");
		var scope = ds_map_find_value(player_data, "weapon_scope");
		var barrel = ds_map_find_value(player_data, "weapon_barrel");
		var grip = ds_map_find_value(player_data, "weapon_grip");
		var suppressor = ds_map_find_value(player_data, "weapon_suppressor");
		if (is_undefined(ammo)) ammo = -1;
		if (is_undefined(clip_ammo)) clip_ammo = -1;
		if (is_undefined(scope)) scope = ITEM.None;
		if (is_undefined(barrel)) barrel = ITEM.None;
		if (is_undefined(grip)) grip = ITEM.None;
		if (is_undefined(suppressor)) suppressor = ITEM.None;

		client_spawn_disconnected_weapon(drop_x, drop_y, item_id, ammo, clip_ammo, scope, barrel, grip, suppressor);
		return true;
	}
}

function handle_server_disconnect() {
    with (oNetworkManager) {
		if (server_disconnect_handled) return;
		server_disconnect_handled = true;
		pending_buy_item = ITEM.None;
		pending_pickup = undefined;
        show_debug_message("Disconnected from server");
		with (oBot) { if (network_visual_only) instance_destroy(); }
		ds_map_clear(bot_registry);

		client_drop_cached_remote_weapon(0);
		client_remove_remote_player(0);
		if (!settings_restored) global.sudo = false;
		network_restore_singleplayer_settings();
        is_connected = false;
        
        if (client_socket >= 0) {
            network_destroy(client_socket);
            client_socket = -1;
        }
    }
}

function disconnect_from_server() {
    with (oNetworkManager) {
        if (client_socket >= 0) {
            // Send disconnect message
            buffer_seek(send_buffer, buffer_seek_start, 0);
            buffer_write(send_buffer, buffer_u8, PACKET.DISCONNECT);
            buffer_write(send_buffer, buffer_u32, send_sequence++);

			var player = find_instance_by_network_id(oPlayer, my_pid);
			var has_inventory_snapshot = instance_exists(player);
			buffer_write(send_buffer, buffer_u8, has_inventory_snapshot);
			if (has_inventory_snapshot) {
				write_weapon_inventory_snapshot(send_buffer, player.WeaponID);
			}
            
            network_send_udp(client_socket, server_ip, server_port, send_buffer, buffer_tell(send_buffer))
            
            // Clean up
            network_destroy(client_socket);
            client_socket = -1;
        }
        
		if (!settings_restored) global.sudo = false;
		network_restore_singleplayer_settings();
		is_connected = false;
        show_debug_message("Disconnected from server");
    }
}

function handle_player_disconnect_client() {
    with (oNetworkManager) {
        var pid = buffer_read(receive_buffer, buffer_u8);
		var is_server_shutdown = buffer_read(receive_buffer, buffer_u8);
        
        show_debug_message("Player " + string(pid) + " disconnected");

		if (pid == my_pid && !is_server_shutdown) {
			if (!settings_restored) global.sudo = false;
			network_restore_singleplayer_settings();
			is_connected = false;
			server_disconnect_handled = true;
			if (client_socket >= 0) {
				network_destroy(client_socket);
				client_socket = -1;
			}
			with (oNetworkManager) instance_destroy();
			room_goto(rm_main_menu);
			return;
		}

		if (is_server_shutdown) {
			if (!settings_restored) global.sudo = false;
			network_restore_singleplayer_settings();
			var has_weapon_snapshot = buffer_read(receive_buffer, buffer_u8);
			if (has_weapon_snapshot) {
				var drop_x = buffer_read(receive_buffer, buffer_f16);
				var drop_y = buffer_read(receive_buffer, buffer_f16);
				var item_id = buffer_read(receive_buffer, buffer_u16);
				var scope = buffer_read(receive_buffer, buffer_u8);
				var barrel = buffer_read(receive_buffer, buffer_u8);
				var grip = buffer_read(receive_buffer, buffer_u8);
				var suppressor = buffer_read(receive_buffer, buffer_u8);
				var ammo = buffer_read(receive_buffer, buffer_s16);
				var clip_ammo = buffer_read(receive_buffer, buffer_s16);
				client_spawn_disconnected_weapon(drop_x, drop_y, item_id, ammo, clip_ammo, scope, barrel, grip, suppressor);
			} else {
				client_drop_cached_remote_weapon(pid);
			}

			server_disconnect_handled = true;
			is_connected = false;
			if (client_socket >= 0) {
				network_destroy(client_socket);
				client_socket = -1;
			}
		}

		client_remove_remote_player(pid);
    }
}

#endregion

#region Sudo a prikazy konzole

// Opačný směr SUDO_SYNC nese pouze požadavek; oprávnění a provedení kontroluje server.
function send_sudo_command_client(command_name, command_value, target_pid){
	with (oNetworkManager) {
		if (!is_connected || is_server || !global.sudo) return false;
		buffer_seek(send_buffer, buffer_seek_start, 0);
		buffer_write(send_buffer, buffer_u8, PACKET.SUDO_SYNC);
		buffer_write(send_buffer, buffer_u32, send_sequence++);
		buffer_write(send_buffer, buffer_string, command_name);
		buffer_write(send_buffer, buffer_f32, command_value);
		buffer_write(send_buffer, buffer_u8, target_pid);
		network_send_udp(client_socket, server_ip, server_port, send_buffer, buffer_tell(send_buffer));
		return true;
	}
	return false;
}

function handle_sudo_sync_client(){
	with(oNetworkManager){
		var plr_id = buffer_read(receive_buffer, buffer_u8);
		var enabled = buffer_read(receive_buffer, buffer_u8) == 1;
		if(plr_id != my_pid) return;

		global.sudo = enabled;
		console_write_debug("[CONSOLE] sudo = " + string(global.sudo));
	}
}

#endregion

#region Zapasy, kola a rating

function handle_round_end_client(packet_sequence) {
	with (oNetworkManager) {
		var winning_team = buffer_read(receive_buffer, buffer_u8);
		var police_score = buffer_read(receive_buffer, buffer_u8);
		var terrorist_score = buffer_read(receive_buffer, buffer_u8);
		var next_round_ms = buffer_read(receive_buffer, buffer_u16);
		if (packet_sequence <= last_match_state_sequence) return;
		last_match_state_sequence = packet_sequence;
		next_round_at = max(police_score, terrorist_score) < (MAX_ROUNDS / 2 + 1) ? current_time + next_round_ms : -1;
		client_apply_round_end(winning_team, police_score, terrorist_score);
	}
}

function client_apply_round_end(winning_team, police_score, terrorist_score, roster = []) {
	with (oNetworkManager) {
		if (police_score + terrorist_score <= last_round_menu_score) return;
		last_round_menu_score = police_score + terrorist_score;
		last_round_winner = winning_team;
		team_round_wins[TEAM.POLICE] = police_score;
		team_round_wins[TEAM.TERRORIST] = terrorist_score;
		var local_player = find_instance_by_network_id(oPlayer, my_pid);
		round_resolved = true;
		reset_player_door_keys();
		global.bomb_planted = false;
		global.bomb_timer = 0;
		global.bomb_planter_pid = -1;
		with (oBomb) {
			instance_destroy();
		}
		with (oPlayer) {
			defusing = false;
			defusing_time = 0;
			defusing_max = DEFUSE_TIME;
			defusing_target = DEFUSE_TARGET.NONE;
			defusing_hostage = noone;
		}

		if (instance_exists(local_player)) {
			local_player.planting = false;
			local_player.planting_pending = false;
			local_player.planting_value = 0;
			local_player.planting_slot = -1;
			if (local_player.stats.Team != TEAM.NONE) {
				global.game_struct.Rounds_win = local_player.stats.Team == TEAM.POLICE ? police_score : terrorist_score;
				global.game_struct.Rounds_lost = local_player.stats.Team == TEAM.POLICE ? terrorist_score : police_score;
			}
			if (instance_exists(oGameController)) {
				oGameController.player_win = winning_team == local_player.stats.Team;
			}
		}

		var game_ended = max(police_score, terrorist_score) >= (MAX_ROUNDS / 2 + 1);
		global.game_struct.Current_round = police_score + terrorist_score + (game_ended ? 0 : 1);
		if (game_ended) update_eggy_rating_system(0, global.MapID, true, roster);
		if (game_ended && !game_win_diamond_granted) {
			if (instance_exists(local_player) && local_player.stats.Team == winning_team) {
				global.player_stats.Diamonds += global.game_struct.Rounds_win*2;
			}
			game_win_diamond_granted = true;
		}
		if (game_ended) save_game();

		if (instance_exists(oDraw)) {
			oDraw.spectating = false;
			oDraw.spectate_target = noone;
			oDraw.GameEndMenu = game_ended;
			oDraw.RespawnMenu = true;
			reset_gui();
		}
		camera_set_view_angle(CAM, 0);
	}
}

function handle_ratings_client(packet_sequence) {
	with (oNetworkManager) {
		var previous_sequence = receive_sequences[? "ratings"];
		if (!is_undefined(previous_sequence) && packet_sequence <= previous_sequence) return;
		receive_sequences[? "ratings"] = packet_sequence;
		var player_count = buffer_read(receive_buffer, buffer_u8);
		for (var i = 0; i < player_count; i++) {
			var pid = buffer_read(receive_buffer, buffer_u8);
			var data = player_states[? pid];
			if (is_undefined(data)) {
				data = ds_map_create();
				player_states[? pid] = data;
			}
			data[? "rating_ep"] = buffer_read(receive_buffer, buffer_f32);
			data[? "rating_rd"] = buffer_read(receive_buffer, buffer_f32);
			data[? "rating_games"] = buffer_read(receive_buffer, buffer_u32);
		}
	}
}

function send_finished_match_ack() {
	buffer_seek(send_buffer, buffer_seek_start, 0);
	buffer_write(send_buffer, buffer_u8, PACKET.MATCH_FINISHED_ACK);
	buffer_write(send_buffer, buffer_u32, send_sequence++);
	buffer_write(send_buffer, buffer_u32, match_number);
	buffer_write(send_buffer, buffer_f32, global.game_struct.Multi_ep);
	buffer_write(send_buffer, buffer_f32, global.game_struct.Multi_rd);
	buffer_write(send_buffer, buffer_u32, global.game_struct.Multi_history.Played_games);
	network_send_udp(client_socket, server_ip, server_port, send_buffer, buffer_tell(send_buffer));
}

function handle_match_state_client(packet_sequence) {
	with (oNetworkManager) {
		if (packet_sequence < max(round_reset_sequence, match_start_sequence)) return;
		if (packet_sequence <= last_match_state_sequence) return;
		last_match_state_sequence = packet_sequence;
		var server_match_number = buffer_read(receive_buffer, buffer_u32);
		var server_match_start = buffer_read(receive_buffer, buffer_u32);
		if (server_match_number < match_number) return;
		if (server_match_number > match_number) {
			match_number = server_match_number;
			match_start_sequence = server_match_start;
			match_init_pending = true;
			restart_multiplayer_match();
			return;
		}
		var authoritative_buy_time = buffer_read(receive_buffer, buffer_u32);
		var server_round_reset = buffer_read(receive_buffer, buffer_u32);
		if (server_round_reset < round_reset_sequence) return;
		if (server_round_reset > round_reset_sequence) {
			round_reset_sequence = server_round_reset;
			pending_pickup = undefined;
			// Neucastnici zustanou spectovat, ale stare vysledky kola uz zavreme.
			if (instance_exists(global.local_player) && global.local_player.stats.Team == TEAM.NONE) {
				oDraw.RespawnMenu = false;
				oDraw.team_menu_return_respawn = false;
				with (oRoundEndMenu) zui_destroy();
				with (oDamageTable) zui_destroy();
				if (!instance_exists(objUIWindow)) with (objUIBlack) zui_destroy();
			}
			// Novy snapshot mohl prijit pred MATCH_STATE; takoveho bota zachovame.
			with (oBot) {
				if (network_spawn_sequence < oNetworkManager.round_reset_sequence) client_remove_bot(id, false);
			}
			var bot_keys = ds_map_keys_to_array(bot_registry);
			if (!is_array(bot_keys)) bot_keys = [];
			for (var bot_index = 0; bot_index < array_length(bot_keys); bot_index++) {
				var bot_id = bot_keys[bot_index];
				var bot_stats = ds_map_find_value(bot_registry, bot_id);
				var removed_at = ds_map_find_value(bot_remove_sequences, bot_id);
				if (is_struct(bot_stats) && (is_undefined(removed_at) || removed_at < round_reset_sequence)) ds_map_delete(bot_registry, bot_id);
			}
			client_request_bot_snapshots();
			instance_activate_object(oItems);
			clear_round_items = true;
			with (global.local_player) weapon_network_propagate();
		}
		global.healing = buffer_read(receive_buffer, buffer_bool);
		global.random_spawn = buffer_read(receive_buffer, buffer_bool);
		var settings = network_sudo_settings();
		for (var setting_index = 0; setting_index < array_length(settings); setting_index++) {
			var setting_value = buffer_read(receive_buffer, buffer_f32);
			network_apply_sudo_setting(settings[setting_index][1], setting_value);
		}
		var police_score = buffer_read(receive_buffer, buffer_u8);
		var terrorist_score = buffer_read(receive_buffer, buffer_u8);
		var server_round_resolved = buffer_read(receive_buffer, buffer_bool);
		var winning_team = buffer_read(receive_buffer, buffer_u8);
		var next_round_ms = buffer_read(receive_buffer, buffer_u16);
		next_round_at = server_round_resolved && max(police_score, terrorist_score) < (MAX_ROUNDS / 2 + 1) ? current_time + next_round_ms : -1;
		var own_stats = ds_map_create();
		for (var stat_index = 0; stat_index < 15; stat_index++) own_stats[? career_stat_keys[stat_index]] = buffer_read(receive_buffer, buffer_u32);
		apply_multiplayer_statistics(own_stats);
		ds_map_destroy(own_stats);
		if (!server_round_resolved && (round_resolved || police_score + terrorist_score > team_round_wins[TEAM.POLICE] + team_round_wins[TEAM.TERRORIST])) {
			instance_activate_object(oCharDead);
			clear_round_corpses = true;
		}
		var item_count = buffer_read(receive_buffer, buffer_u16);
		var item_ids = [];
		var item_generations = [];
		for (var item_index = 0; item_index < item_count; item_index++) {
			array_push(item_ids, buffer_read(receive_buffer, buffer_u16));
			array_push(item_generations, buffer_read(receive_buffer, buffer_u32));
		}
		client_apply_item_roster(packet_sequence, item_ids, item_generations);
		var roster = [];
		if (server_round_resolved && max(police_score, terrorist_score) >= (MAX_ROUNDS / 2 + 1)) {
			var player_count = buffer_read(receive_buffer, buffer_u16);
			var played_rounds = police_score + terrorist_score;
			for (var i = 0; i < player_count; i++) {
				var record = {};
				record.pid = buffer_read(receive_buffer, buffer_u16);
				record.participant = buffer_read(receive_buffer, buffer_u16);
				record.weight = buffer_read(receive_buffer, buffer_f32);
				record.team = buffer_read(receive_buffer, buffer_u8);
				record.ep = buffer_read(receive_buffer, buffer_f32);
				record.rd = buffer_read(receive_buffer, buffer_f32);
				record.kills = array_create(played_rounds, 0);
				record.headshots = array_create(played_rounds, 0);
				for (var round_index = 0; round_index < played_rounds; round_index++) {
					record.kills[round_index] = buffer_read(receive_buffer, buffer_u16);
					record.headshots[round_index] = buffer_read(receive_buffer, buffer_u16);
				}
				array_push(roster, record);
			}
		}
		if (server_round_resolved && winning_team != TEAM.NONE
		&& police_score + terrorist_score > last_round_menu_score) {
			client_apply_round_end(winning_team, police_score, terrorist_score, roster);
		} else {
			team_round_wins[TEAM.POLICE] = police_score;
			team_round_wins[TEAM.TERRORIST] = terrorist_score;
			round_resolved = server_round_resolved;
			last_round_winner = winning_team;
		}
		global.game_struct.Current_round = police_score + terrorist_score
			+ (max(police_score, terrorist_score) >= (MAX_ROUNDS / 2 + 1) ? 0 : 1);
		if (server_round_resolved && max(police_score, terrorist_score) >= (MAX_ROUNDS / 2 + 1)) {
			send_finished_match_ack();
		}
		if (instance_exists(oDraw)) oDraw.buy_time = authoritative_buy_time;
		var local_player = find_instance_by_network_id(oPlayer, my_pid);
		if (!server_round_resolved && instance_exists(local_player) && local_player.stats.Team != TEAM.NONE
		&& !oDraw.PauseMenu && !oDraw.GameEndMenu) local_player.player_can_shoot = true;
		if (instance_exists(local_player) && local_player.stats.Team != TEAM.NONE) {
			global.game_struct.Rounds_win = team_round_wins[local_player.stats.Team];
			global.game_struct.Rounds_lost = team_round_wins[local_player.stats.Team == TEAM.POLICE ? TEAM.TERRORIST : TEAM.POLICE];
		}
	}
}

#endregion

#region Tymy a respawn

function handle_player_respawn_client(packet_sequence) {
    with (oNetworkManager) {
        var player_pid = buffer_read(receive_buffer, buffer_u8);
        var new_hp = buffer_read(receive_buffer, buffer_f16);
        var respawn_pos_x = buffer_read(receive_buffer, buffer_f16);
        var respawn_pos_y = buffer_read(receive_buffer, buffer_f16);
		var max_hp = buffer_read(receive_buffer, buffer_f16);
		if (packet_sequence <= player_life_sequence[player_pid]) return;
		player_life_sequence[player_pid] = packet_sequence;
		client_apply_player_respawn(player_pid, new_hp, respawn_pos_x, respawn_pos_y, max_hp);
	}
}

// Stejny reset vyuzije potvrzeni respawnu i heartbeat, pokud se UDP potvrzeni ztrati.
function client_apply_player_respawn(player_pid, new_hp, respawn_pos_x, respawn_pos_y, max_hp = 100) {
	with (oNetworkManager) {
        var player = find_instance_by_network_id(oPlayer, player_pid);
		var respawn_machine_gun = find_machine_gun_by_pid(player_pid);
		if (instance_exists(respawn_machine_gun)) {
			if (player_pid == my_pid && instance_exists(player)) dismount_local_player_from_machine_gun(player, respawn_machine_gun);
			respawn_machine_gun.stats.Object = noone;
			respawn_machine_gun.operator_pid = -1;
		}
		if (instance_exists(player) && player.moving_state == STATES_PLAYER.machine_gun_state) {
			player.moving_state = STATES_PLAYER.none_state;
			player.network_moving_state = STATES_PLAYER.none_state;
		}
		
		if(player_pid == my_pid){
			pending_buy_item = ITEM.None;
			pending_pickup = undefined;
			oDraw.RespawnMenu = false;
			oDraw.spectating = false;
			oDraw.spectate_target = noone;
			// Respawn paket muze predbehnout MATCH_STATE; zavreni menu na nem nesmi zaviset.
			var round_respawn = IS_NET;
			if (round_respawn && oDraw.PauseMenu) {
				oDraw.PauseMenu = false;
				unpause(oDraw);
			}
			if (round_respawn || !instance_exists(oChooseTeam)) {
				with(objUIBlack){zui_destroy();}
				with(objUIWindow){ zui_destroy();}
			}
			if (round_respawn) {
				oDraw.alarm[0] = -1;
				if (oDraw.BackGround >= 0 && surface_exists(oDraw.BackGround)) surface_free(oDraw.BackGround);
				oDraw.BackGround = -1;
				oDraw.team_menu_requested = false;
				oDraw.team_menu_return_respawn = false;
				with (oSpectateControl) instance_destroy();
			}
        }
        if (instance_exists(player)) {
			// Rozhodujeme pred obnovenim HP a death flagu, nikoliv podle poradi MATCH_STATE.
			if (player.stats.Health_points <= 0 || player.death_handled || player.death_from_server) clear_round_player_weapons(player);
			reset_hit_map(player);
			if (is_server) {
				var player_data = server_get_player_state(player_pid);
				ds_map_set(player_data, "inventory_dropped", false);
			}
            with (player) {
				stats.Max_health_points = IS_NET ? 100 : max_hp;
                stats.Health_points = min(new_hp, stats.Max_health_points);
				stats.Damage_health_points = stats.Health_points;
				stats.Max_stamina_points = IS_NET ? 100 : global.player_stats.Max_stamina;
				stats.Stamina_points = stats.Max_stamina_points;
				stats.Damage_stamina_points = stats.Stamina_points;
				HPTimer = -1;
				body_blood_stains = [];
				Healing = false;
				HealingTime = -1;
				healing_pending = false;
				adrenaline_timer = -1;
				steroids_timer = -1;
                death_from_server = false;
                death_attacker_pid = -1;
				death_handled = false;
				Reloading = false;
				ReloadTime = 0;
				ReloadTimer = -1;
				remote_reload_active = false;
				equip_timer = -1;
				equip_time = 0;
				equip_time_max = -1;
				WeaponNumber = WeaponID == OtherSlot.Shield ? 3 : clamp(WeaponID - OtherSlot.Primary, 0, 2);
				shooting = false;
				shooting_reset_timer = -1;
				burst_fire = false;
				ShootTimer = -1;
				CanShoot = true;
				network_bit_state &= ~PLAYER_FLAGS.RELOADING;
                visible = true;
                KilledByName = "No one";
				KilledByWeapon = "Nothing";
				player_can_shoot = true;
				defusing = false;
				defusing_time = 0;
				defusing_max = DEFUSE_TIME;
				defusing_target = DEFUSE_TARGET.NONE;
				defusing_hostage = noone;
				x = respawn_pos_x;
				y = respawn_pos_y;
                target_x = respawn_pos_x;
                target_y = respawn_pos_y;
				depth = layer_get_depth("LivingO");
            }
		}
	}
}

function send_player_respawn_request() {
    with (oNetworkManager) {
        if (!is_connected || client_socket < 0) return;
		oDraw.RespawnMenu = false;
		with(objUIBlack){zui_destroy();}
		with(objUIWindow){ zui_destroy();}
        buffer_seek(send_buffer, buffer_seek_start, 0);
        buffer_write(send_buffer, buffer_u8, PACKET.PLAYER_RESPAWN);
        buffer_write(send_buffer, buffer_u32, send_sequence++);
        buffer_write(send_buffer, buffer_u8, my_pid);
		buffer_write(send_buffer, buffer_u8, team_round_wins[TEAM.POLICE] + team_round_wins[TEAM.TERRORIST]);

        network_send_udp(client_socket, server_ip, server_port, send_buffer, buffer_tell(send_buffer));
    }
}

function send_team_select_client(selected_team) {
	with (oNetworkManager) {
		if (is_server || !is_connected || client_socket < 0) return;
		buffer_seek(send_buffer, buffer_seek_start, 0);
		buffer_write(send_buffer, buffer_u8, PACKET.TEAM_SELECT);
		buffer_write(send_buffer, buffer_u32, send_sequence++);
		buffer_write(send_buffer, buffer_u8, selected_team);
		network_send_udp(client_socket, server_ip, server_port, send_buffer, buffer_tell(send_buffer));
	}
}

function handle_team_select_client(packet_sequence) {
	with (oNetworkManager) {
		if (buffer_get_size(receive_buffer) - buffer_tell(receive_buffer) < 2) return;
		if (packet_sequence <= (receive_sequences[? "team_select"] ?? -1)) return;
		receive_sequences[? "team_select"] = packet_sequence;
		var selected_team = buffer_read(receive_buffer, buffer_u8);
		var approved = buffer_read(receive_buffer, buffer_bool);
		with (oChooseTeam) {
			if (chosen_team != TEAM.NONE && chosen_team != selected_team) continue;
			chosen_team = approved ? selected_team : TEAM.NONE;
			request_timer = 0;
		}
		if (!approved) console_write_debug(tr("Team_full"));
	}
}

#endregion

#region Stav sveta, hracu a heartbeat

function handle_object_pos_sync_client(packet_sequence) {
    with (oNetworkManager) {
        if (packet_sequence < round_reset_sequence) return;
        var count = buffer_read(receive_buffer, buffer_u16);

        for (var i = 0; i < count; i++) {
            var net_id = buffer_read(receive_buffer, buffer_u16);
            var x_pos  = buffer_read(receive_buffer, buffer_f16);
            var y_pos  = buffer_read(receive_buffer, buffer_f16);

            var inst = find_instance_by_network_id(oItems, net_id);
            if (packet_sequence <= (receive_sequences[? "item:" + string(net_id)] ?? -1)) continue;

            if (instance_exists(inst)) {
                with (inst) {
                    target_x = x_pos;
                    target_y = y_pos;
                }
            }
        }
    }
}

function send_item_pickup_request() {
	with (oNetworkManager) {
		if (!is_connected || is_server || !is_struct(pending_pickup)) return;
		pending_pickup.retry_at = current_time + 250;
		buffer_seek(send_buffer, buffer_seek_start, 0);
		buffer_write(send_buffer, buffer_u8, PACKET.OBJECT_SYNC);
		buffer_write(send_buffer, buffer_u32, send_sequence++);
		buffer_write(send_buffer, buffer_u8, 1);
		buffer_write(send_buffer, buffer_u32, round_reset_sequence);
		buffer_write(send_buffer, buffer_u16, pending_pickup.net_id);
		buffer_write(send_buffer, buffer_u16, oItems);
		buffer_write(send_buffer, buffer_u32, pending_pickup.spawn_sequence);
		buffer_write(send_buffer, buffer_u32, pending_pickup.request_id);
		buffer_write(send_buffer, buffer_bool, pending_pickup.returning);
		network_send_udp(client_socket, server_ip, server_port, send_buffer, buffer_tell(send_buffer));
	}
}

function handle_item_pickup_result_client(packet_sequence) {
	with (oNetworkManager) {
		var pickup_round = buffer_read(receive_buffer, buffer_u32);
		var request_id = buffer_read(receive_buffer, buffer_u32);
		var net_id = buffer_read(receive_buffer, buffer_u16);
		var spawn_sequence = buffer_read(receive_buffer, buffer_u32);
		var approved = buffer_read(receive_buffer, buffer_bool);
		var removed = buffer_read(receive_buffer, buffer_bool);
		var item_id = buffer_read(receive_buffer, buffer_u16);
		var item_ammo = buffer_read(receive_buffer, buffer_s16);
		var item_clip_ammo = buffer_read(receive_buffer, buffer_s16);
		var item_durability = buffer_read(receive_buffer, buffer_f16);
		var item_amount = buffer_read(receive_buffer, buffer_u16);
		var attachments = [];
		for (var attachment_index = 5; attachment_index < 9; attachment_index++) array_push(attachments, buffer_read(receive_buffer, buffer_u8));
		if (pickup_round != round_reset_sequence) return;
		if (removed) {
			var removed_key = "item_removed:" + string(net_id);
			var previous_generation = receive_sequences[? removed_key] ?? -1;
			ds_map_set(receive_sequences, removed_key, max(previous_generation, spawn_sequence));
			var inst = find_instance_by_network_id(oItems, net_id);
			if (instance_exists(inst) && inst.network_spawn_sequence == spawn_sequence) instance_destroy(inst);
		}
		if (!is_struct(pending_pickup) || pending_pickup.request_id != request_id) return;
		if (pending_pickup.returning) {
			if (!approved) pending_pickup = undefined;
			else send_item_pickup_request();
			return;
		}
		if (!approved) { pending_pickup = undefined; return; }
		var received_request = receive_sequences[? "pickup"] ?? -1;
		if (request_id <= received_request) { pending_pickup = undefined; return; }
		ds_map_set(receive_sequences, "pickup", request_id);
		if (instance_exists(global.local_player) && global.local_player.stats.Health_points > 0
		&& gain_item(item_id, item_amount, item_ammo, item_clip_ammo, item_durability, attachments[0], attachments[1], attachments[2], attachments[3], false)) {
			pending_pickup = undefined;
			with (global.local_player) weapon_network_propagate();
		} else {
			// Mezitim se zaplnil inventar: server vrati stejnou vybavu na zem.
			pending_pickup.returning = true;
			send_item_pickup_request();
		}
	}
}

// Novy item po seznamu smi vzniknout; starsi musi byt v seznamu ve stejne generaci.
function client_item_roster_allows(net_id, spawn_sequence) {
	// I novy INIT muze obsahovat stary zaznam; rozhoduje generace samotneho itemu.
	if (spawn_sequence < max(oNetworkManager.round_reset_sequence, oNetworkManager.match_start_sequence)) return false;
	var roster = ds_map_find_value(oNetworkManager.receive_sequences, "item_roster");
	if (is_undefined(roster) || spawn_sequence > roster.sequence) return true;
	for (var item_index = 0; item_index < array_length(roster.ids); item_index++) {
		if (roster.ids[item_index] == net_id && roster.generations[item_index] == spawn_sequence) return true;
	}
	return false;
}

function client_apply_item_roster(packet_sequence, item_ids, item_generations) {
	with (oNetworkManager) {
		if (packet_sequence < max(round_reset_sequence, match_start_sequence)) return;
		var previous_roster = ds_map_find_value(receive_sequences, "item_roster");
		if (!is_undefined(previous_roster) && packet_sequence <= previous_roster.sequence) return;
		ds_map_set(receive_sequences, "item_roster", {sequence: packet_sequence, ids: item_ids, generations: item_generations});
		with (oItems) {
			// Seznam nesmi odstranit item vytvoreny novejsim paketem.
			if (network_id < 0 || network_spawn_sequence < 0 || network_spawn_sequence > packet_sequence) continue;
			if (!client_item_roster_allows(network_id, network_spawn_sequence)) {
				var removed_key = "item_removed:" + string(network_id);
				var previous_generation = oNetworkManager.receive_sequences[? removed_key] ?? -1;
				ds_map_set(oNetworkManager.receive_sequences, removed_key, max(previous_generation, network_spawn_sequence));
				instance_destroy();
			}
		}
		var missing_item = false;
		for (var item_index = 0; item_index < array_length(item_ids); item_index++) {
			var item = find_instance_by_network_id(oItems, item_ids[item_index]);
			if (!instance_exists(item) || item.network_spawn_sequence < item_generations[item_index]) {
				missing_item = true;
				break;
			}
		}
		// Pri dalsi ztrate se dotaz zopakuje s nasledujicim MATCH_STATE.
		if (missing_item && !match_init_pending && current_time >= match_init_retry_at) send_request_init();
	}
}

function handle_object_sync_client(packet_sequence) {
    with (oNetworkManager) {
        var action = buffer_read(receive_buffer, buffer_u8);
		if (action == 4) { handle_item_pickup_result_client(packet_sequence); return; }
		if (action == 3) {
			var spawn_x = buffer_read(receive_buffer, buffer_f32);
			var spawn_y = buffer_read(receive_buffer, buffer_f32);
			var tank_x = buffer_read(receive_buffer, buffer_f32);
			var tank_y = buffer_read(receive_buffer, buffer_f32);
			var tank_angle = buffer_read(receive_buffer, buffer_f32);
			var turret_angle = buffer_read(receive_buffer, buffer_f32);
			var tank_hp = buffer_read(receive_buffer, buffer_f32);
			instance_activate_object(oTank);
			with (oTank) {
				if (abs(start_pos[0] - spawn_x) > .01 || abs(start_pos[1] - spawn_y) > .01) continue;
				if (packet_sequence <= network_last_sequence) return;
				if (network_last_sequence < 0) {
					x = tank_x; y = tank_y;
					image_angle = tank_angle;
					RotationAngle = tank_angle;
				}
				network_last_sequence = packet_sequence;
				network_target_x = tank_x;
				network_target_y = tank_y;
				network_target_angle = tank_angle;
				network_target_rotation = turret_angle;
				if (top_part != noone && top_part != -1) instance_activate_object(top_part);
                if (instance_exists(top_part) && tank_hp >= 0) {
                    if (tank_hp < top_part.stats.Health_points) top_part.HPTimer = game_get_speed(gamespeed_fps) * .5;
                    if (tank_hp > top_part.stats.Health_points) {
                        top_part.stats.Damage_health_points = tank_hp;
                        top_part.HPTimer = -1;
                        // Pri obnoveni HP se presuneme rovnou na novy spawn, bez dojezdu vraku.
                        x = tank_x; y = tank_y;
                        image_angle = tank_angle;
                        RotationAngle = tank_angle;
                        top_part.x = x; top_part.y = y;
                        top_part.RotationAngle = turret_angle;
                        top_part.image_angle = turret_angle;
                        if (!is_undefined(top_part.occluder)) {
                            top_part.occluder.x = x; top_part.occluder.y = y;
                            top_part.occluder.angle = turret_angle;
                            oLightRenderer.lighting.RefreshStaticOccluders();
                        }
                        ds_list_clear(top_part.impact_lines);
                        ds_list_clear(impact_lines);
                        top_part.impact_marks = [];
                        top_part.impact_dirty = true;
                        impact_marks = [];
                        impact_dirty = true;
                    }
                    top_part.stats.Health_points = tank_hp;
                }
				break;
			}
			return;
		}
		if (action == 2) {
			var destructible_type = buffer_read(receive_buffer, buffer_u16);
			if (destructible_type != oBarrel && destructible_type != oGlass) return;
			var destructible_sprite = buffer_read(receive_buffer, buffer_u16);
			var destructible_x = buffer_read(receive_buffer, buffer_f32);
			var destructible_y = buffer_read(receive_buffer, buffer_f32);
			var destructible_image = buffer_read(receive_buffer, buffer_u8);
			var destructible_angle = buffer_read(receive_buffer, buffer_f16);
			var destructible_hp = buffer_read(receive_buffer, buffer_f32);
			var destructible_scale_x = buffer_read(receive_buffer, buffer_f32);
			var destructible_scale_y = buffer_read(receive_buffer, buffer_f32);
			var destructible_depth = buffer_read(receive_buffer, buffer_f32);
			var key = "destructible:" + string(destructible_type) + ":" + string(destructible_x) + ":" + string(destructible_y);
			var previous_sequence = receive_sequences[? key] ?? -1;
			if (packet_sequence <= previous_sequence) return;
			receive_sequences[? key] = packet_sequence;
			instance_activate_object(destructible_type);
			var destructible_inst = noone;
			with (destructible_type) {
				if (abs(x - destructible_x) < .01 && abs(y - destructible_y) < .01) { destructible_inst = id; break; }
			}
			if (!instance_exists(destructible_inst) && destructible_hp > 0) {
				destructible_inst = instance_create_depth(destructible_x, destructible_y, destructible_depth, destructible_type, {image_xscale: destructible_scale_x, image_yscale: destructible_scale_y, image_angle: destructible_angle, sprite_index: destructible_sprite});
				destructible_inst.occluder.angle = destructible_angle;
				oLightRenderer.lighting.RefreshStaticOccluders();
			}
			with (destructible_inst) {
				image_index = destructible_image;
				image_angle = destructible_angle;
				if (destructible_type == oBarrel) {
					stats.Item_id = destructible_image == 1 ? ITEM.nuclear_explosion : ITEM.base_explosion;
					stats.Damage = global.ItemIndex[# stats.Item_id, ITEMSTATS.Damage];
				}
				stats.Health_points = destructible_hp;
				if (destructible_hp <= 0) instance_destroy();
			}
			return;
		}

        switch (action) {
            case 0: { // create
                var net_id  = buffer_read(receive_buffer, buffer_u16);
				var item_spawn_sequence = buffer_read(receive_buffer, buffer_u32);
			var drop_owner_pid = buffer_read(receive_buffer, buffer_u16);
				if (!client_item_roster_allows(net_id, item_spawn_sequence)) return;
				if (item_spawn_sequence <= (receive_sequences[? "item_removed:" + string(net_id)] ?? -1)) return;
                var item_key = "item:" + string(net_id);
                if (packet_sequence < round_reset_sequence || packet_sequence <= (receive_sequences[? item_key] ?? -1)) return;
                ds_map_set(receive_sequences, item_key, packet_sequence);
                var o_index = buffer_read(receive_buffer, buffer_u16);
                var x_pos   = buffer_read(receive_buffer, buffer_f16);
                var y_pos   = buffer_read(receive_buffer, buffer_f16);
                var img_idx = buffer_read(receive_buffer, buffer_u8);
				var scope = buffer_read(receive_buffer, buffer_u8);
				var barrel = buffer_read(receive_buffer, buffer_u8);
				var grip = buffer_read(receive_buffer, buffer_u8);
				var suppressor = buffer_read(receive_buffer, buffer_u8);
				var clip_ammo = buffer_read(receive_buffer, buffer_s16);
				var ammo = buffer_read(receive_buffer, buffer_s16);
				var durability = buffer_read(receive_buffer, buffer_f16);
				var amount  = buffer_read(receive_buffer, buffer_u16);

                var inst = find_instance_by_network_id(oItems, net_id);
				if (!instance_exists(inst)) {
					inst = instance_create_layer(x_pos, y_pos, "ItemsO", o_index);
				}
                inst.network_id = net_id;
				inst.network_spawn_sequence = item_spawn_sequence;
			inst.drop_owner_pid = drop_owner_pid;
			if (drop_owner_pid == my_pid) inst.Visible = true;
				inst.creating_network_item = true;
				inst.x = x_pos;
				inst.y = y_pos;
				inst.target_x = x_pos;
				inst.target_y = y_pos;
                inst.image_index = img_idx;
				inst.scope_attachment = scope;
				inst.barrel_attachment = barrel;
				inst.grip_attachment = grip;
				inst.suppressor_attachment = suppressor;
				inst.ClipAmmo = clip_ammo;
				inst.Ammo = ammo;
				inst.Durability = durability;
				inst.Amount = amount;
                break;
            }
            case 1: { // destroy
				var net_id_destroy = buffer_read(receive_buffer, buffer_u16);
				var o_index_destroy = buffer_read(receive_buffer, buffer_u16);
				var removed_generation = buffer_read(receive_buffer, buffer_u32);
				var removed_key = "item_removed:" + string(net_id_destroy);
				var previous_generation = receive_sequences[? removed_key] ?? -1;
				ds_map_set(receive_sequences, removed_key, max(previous_generation, removed_generation));
				var item_key = "item:" + string(net_id_destroy);
				if (packet_sequence < round_reset_sequence || packet_sequence <= (receive_sequences[? item_key] ?? -1)) return;
				ds_map_set(receive_sequences, item_key, packet_sequence);
				var inst_destroy = find_instance_by_network_id(oItems, net_id_destroy);
				if (instance_exists(inst_destroy) && inst_destroy.network_spawn_sequence == removed_generation) instance_destroy(inst_destroy);
                break;
            }
        }
    }
}

function handle_init_sync_client(packet_sequence) {
    with (oNetworkManager) {
		if (packet_sequence < max(round_reset_sequence, match_start_sequence)) return;
		var items_only = !match_init_pending && ds_map_exists(receive_sequences, "item_init");
		/// Itemy
        var count = buffer_read(receive_buffer, buffer_u16);
        for (var i = 0; i < count; i++) {
            var net_id  = buffer_read(receive_buffer, buffer_u16);
			var item_spawn_sequence = buffer_read(receive_buffer, buffer_u32);
			var drop_owner_pid = buffer_read(receive_buffer, buffer_u16);
            var o_index = buffer_read(receive_buffer, buffer_u16);
            var x_pos   = buffer_read(receive_buffer, buffer_f16);
            var y_pos   = buffer_read(receive_buffer, buffer_f16);
            var img_idx = buffer_read(receive_buffer, buffer_u8);
			var scope = buffer_read(receive_buffer, buffer_u8);
			var barrel = buffer_read(receive_buffer, buffer_u8);
			var grip = buffer_read(receive_buffer, buffer_u8);
			var suppressor = buffer_read(receive_buffer, buffer_u8);
			var clip_ammo = buffer_read(receive_buffer, buffer_s16);
			var ammo = buffer_read(receive_buffer, buffer_s16);
			var durability = buffer_read(receive_buffer, buffer_f16);
			var amount = buffer_read(receive_buffer, buffer_u16);
			var item_key = "item:" + string(net_id);
			if (!client_item_roster_allows(net_id, item_spawn_sequence)) continue;
			if (item_spawn_sequence <= (receive_sequences[? "item_removed:" + string(net_id)] ?? -1)) continue;
			if (packet_sequence <= (receive_sequences[? item_key] ?? -1)) continue;
			ds_map_set(receive_sequences, item_key, packet_sequence);

            var inst = find_instance_by_network_id(oItems, net_id);
			if (!instance_exists(inst)) {
				inst = instance_create_layer(x_pos, y_pos, "ItemsO", o_index);
			}
            inst.network_id = net_id;
			inst.network_spawn_sequence = item_spawn_sequence;
			inst.drop_owner_pid = drop_owner_pid;
			if (drop_owner_pid == my_pid) inst.Visible = true;
			inst.creating_network_item = true;
			inst.x = x_pos;
			inst.y = y_pos;
			inst.target_x = x_pos;
			inst.target_y = y_pos;
            inst.image_index = img_idx;
			inst.scope_attachment = scope;
			inst.barrel_attachment = barrel;
			inst.grip_attachment = grip;
			inst.suppressor_attachment = suppressor;
			inst.ClipAmmo = clip_ammo;
			inst.Ammo = ammo;
			inst.Durability = durability;
			inst.Amount = amount;
        }

		// Opakovany INIT pro ztracene itemy nesmi prehrat stav ostatniho sveta.
		ds_map_set(receive_sequences, "item_init", packet_sequence);
		if (items_only) return;
		// Weather
        global.Weather = buffer_read(receive_buffer, buffer_u8);
		
        // Birds
        var bird_count = buffer_read(receive_buffer, buffer_u8);
        for (var b = 0; b < bird_count; b++) {
            var bird_id = buffer_read(receive_buffer, buffer_u8);
			var bird_state = buffer_read(receive_buffer, buffer_u8);
            var bird_x = buffer_read(receive_buffer, buffer_f16);
            var bird_y = buffer_read(receive_buffer, buffer_f16);
			var bird_dir = buffer_read(receive_buffer, buffer_f16);
			var bird_spd = buffer_read(receive_buffer, buffer_f16);
			var timer = buffer_read(receive_buffer, buffer_s16);
            var move_timer = buffer_read(receive_buffer, buffer_s16);
            var move_x = buffer_read(receive_buffer, buffer_f16);
            var move_y = buffer_read(receive_buffer, buffer_f16);

            instance_activate_object(oBird);
			var bird_inst = find_instance_by_network_id(oBird, bird_id);
			if (!instance_exists(bird_inst)) bird_inst = instance_create_depth(bird_x, bird_y, -100, oBird);
			bird_inst.network_target_x = bird_x;
			bird_inst.network_target_y = bird_y;
            bird_inst.network_id = bird_id;
			bird_inst.is_local = false;
			bird_inst.state = bird_state;
			bird_inst.direction = bird_dir;
			bird_inst.image_angle = bird_dir;
			bird_inst.speed = bird_spd;
			if (bird_state == 1) bird_inst.base_spd_fly = bird_spd / max(global.time_step, 0.001);
			bird_inst.alarm[0] = timer;
            bird_inst.move_timer = move_timer;
            bird_inst.move_pos[0] = move_x;
            bird_inst.move_pos[1] = move_y;
			
			if(bird_state == 1){
				bird_inst.sprite_index = spr_BirdFlying;
				bird_inst.image_speed = 0.75;
				bird_inst.depth = -100;
			}else{
				bird_inst.sprite_index = spr_BirdWalking;
				bird_inst.image_speed = 0.25;
				bird_inst.depth = 100;
			}
			
        }

		// Hráči
		var airplane_count = buffer_read(receive_buffer, buffer_u8);
		for (var a = 0; a < airplane_count; a++) {
			client_read_airplane_state(packet_sequence);
		}

        var player_count = buffer_read(receive_buffer, buffer_u8);
        for (var i = 0; i < player_count; i++) {
            var pid        = buffer_read(receive_buffer, buffer_u8);
            var helmet_id  = buffer_read(receive_buffer, buffer_u8);
            var helmet_dur = buffer_read(receive_buffer, buffer_f16);
            var armour_id  = buffer_read(receive_buffer, buffer_u8);
            var armour_dur = buffer_read(receive_buffer, buffer_f16);
            var shield_id  = buffer_read(receive_buffer, buffer_u8);
            var shield_dur = buffer_read(receive_buffer, buffer_f16);
            var weapon_id  = buffer_read(receive_buffer, buffer_u16);
            var weapon_scope = buffer_read(receive_buffer, buffer_u8);
            var weapon_barrel = buffer_read(receive_buffer, buffer_u8);
            var weapon_grip = buffer_read(receive_buffer, buffer_u8);
			var weapon_suppressor = buffer_read(receive_buffer, buffer_u8);
			var weapon_ammo = buffer_read(receive_buffer, buffer_u16);
			var weapon_clip_ammo = buffer_read(receive_buffer, buffer_u16);
			var item_use_id = buffer_read(receive_buffer, buffer_u16);
			var reload_count = buffer_read(receive_buffer, buffer_u32);

            if (pid == my_pid) continue;

            // ulož vše do player_states
            var player_data = ds_map_find_value(player_states, pid);
            if (is_undefined(player_data)) {
                player_data = ds_map_create();
                ds_map_add(player_states, pid, player_data);
            }
            ds_map_set(player_data, "helmet_id",  helmet_id);
            ds_map_set(player_data, "helmet_dur", helmet_dur);
            ds_map_set(player_data, "armour_id",  armour_id);
            ds_map_set(player_data, "armour_dur", armour_dur);
            ds_map_set(player_data, "shield_id",  shield_id);
            ds_map_set(player_data, "shield_dur", shield_dur);
            ds_map_set(player_data, "weapon_id",  weapon_id);
            ds_map_set(player_data, "weapon_scope", weapon_scope);
            ds_map_set(player_data, "weapon_barrel", weapon_barrel);
            ds_map_set(player_data, "weapon_grip", weapon_grip);
            ds_map_set(player_data, "weapon_suppressor", weapon_suppressor);
			ds_map_set(player_data, "weapon_ammo", weapon_ammo);
			ds_map_set(player_data, "weapon_clip_ammo", weapon_clip_ammo);
			ds_map_set(player_data, "item_use_id", item_use_id);
			var previous_reload_count = ds_map_find_value(player_data, "reload_effect_count");
			ds_map_set(player_data, "reload_effect_count", max(is_undefined(previous_reload_count) ? 0 : previous_reload_count, reload_count));

            var p = find_instance_by_network_id(oPlayer, pid);
            if (instance_exists(p)) {
                with (p) {
                    network_helmet_id  = helmet_id;
                    network_helmet_dur = helmet_dur;
                    network_armour_id  = armour_id;
                    network_armour_dur = armour_dur;
                    network_shield_id  = shield_id;
                    network_shield_dur = shield_dur;
                    network_weapon_id  = weapon_id;
                    network_scope = weapon_scope;
                    network_barrel = weapon_barrel;
					network_grip = weapon_grip;
					network_suppressor = weapon_suppressor;
					network_item_use_id = item_use_id;
				}
            }
        }
    }
}

function send_ping_request() {
    with (oNetworkManager) {
        if (!is_connected || client_socket < 0) return;

        ping_send_time = current_time;

        buffer_seek(send_buffer, buffer_seek_start, 0);
        buffer_write(send_buffer, buffer_u8, PACKET.PING);
        buffer_write(send_buffer, buffer_u32, send_sequence++);
        buffer_write(send_buffer, buffer_u8, 0); // request
        buffer_write(send_buffer, buffer_u32, ping_send_time);

        network_send_udp(client_socket, server_ip, server_port, send_buffer, buffer_tell(send_buffer));

		// UDP může zahodit úvodní RATING. Požádáme znovu, pokud nám rating hráče chybí.
		var rating_missing = false;
		with (oPlayer) {
			if (is_remote && is_undefined(server_player_state_value(network_id, "rating_ep", undefined))) {
				rating_missing = true;
				break;
			}
		}
		if (rating_missing) {
			buffer_seek(send_buffer, buffer_seek_start, 0);
			buffer_write(send_buffer, buffer_u8, PACKET.RATING);
			buffer_write(send_buffer, buffer_u32, send_sequence++);
			network_send_udp(client_socket, server_ip, server_port, send_buffer, buffer_tell(send_buffer));
		}
    }
}

function handle_ping_response_client() {
    with (oNetworkManager) {
        var ping_type = buffer_read(receive_buffer, buffer_u8);
        var sent_timestamp = buffer_read(receive_buffer, buffer_u32);

        if (ping_type == 1) {
            ping_ms = max(0, current_time - sent_timestamp);
        }
    }
}

function send_request_init() {
    with (oNetworkManager) {

        if (!is_connected || client_socket < 0) return;

        buffer_seek(send_buffer, buffer_seek_start, 0);
        match_init_retry_at = current_time + 1000;
        buffer_write(send_buffer, buffer_u8, PACKET.REQUEST_INIT);
        buffer_write(send_buffer, buffer_u32, send_sequence++);
        buffer_write(send_buffer, buffer_u32, match_number);

        network_send_udp(client_socket, server_ip, server_port, send_buffer, buffer_tell(send_buffer));
    }
}

function handle_tick_update_client(packet_sequence) {
    with (oNetworkManager) {
		if (packet_sequence < round_reset_sequence) return;
		if (packet_sequence <= last_tick_sequence) return;
		last_tick_sequence = packet_sequence;
        var player_count = buffer_read(receive_buffer, buffer_u8);
        
        for (var i = 0; i < player_count; i++) {
            var pid = buffer_read(receive_buffer, buffer_u8);
            var x_pos = buffer_read(receive_buffer, buffer_f16);
            var y_pos = buffer_read(receive_buffer, buffer_f16);
            var direction_facing = buffer_read(receive_buffer, buffer_f16);
			var aim_dx = buffer_read(receive_buffer, buffer_f16);
			var aim_dy = buffer_read(receive_buffer, buffer_f16);
			var bit_states = buffer_read(receive_buffer, buffer_u16);
			var moving_state_id = buffer_read(receive_buffer, buffer_u8);
			var team_id = buffer_read(receive_buffer, buffer_u8);
			var hp = buffer_read(receive_buffer, buffer_f16);
			var authoritative_defusing_time = buffer_read(receive_buffer, buffer_f16);
			var authoritative_defusing_max = buffer_read(receive_buffer, buffer_f16);
			moving_state_id = clamp(moving_state_id, STATES_PLAYER.none_state, STATES_PLAYER.mortar_state);
			team_id = clamp(team_id, TEAM.NONE, TEAM.TERRORIST);
			if (packet_sequence <= player_life_sequence[pid]) continue;
			// Heartbeat může přijít později než novější zásah stejného hráče.
			var latest_hit = receive_sequences[? "hit:" + string(pid)] ?? -1;
			var hp_is_current = packet_sequence > latest_hit;
			
            
            // Přeskoč lokálního hráče
            if (pid == my_pid) {
                var local_player = find_instance_by_network_id(oPlayer, my_pid);
                if (instance_exists(local_player) && !is_undefined(local_player.stats)) {
					if (hp_is_current && hp > 0 && (local_player.death_handled || local_player.death_from_server || local_player.stats.Health_points <= 0
					|| (team_id != TEAM.NONE && round_reset_sequence > 0 && player_life_sequence[pid] < round_reset_sequence))) {
						player_life_sequence[pid] = packet_sequence;
						client_apply_player_respawn(pid, hp, x_pos, y_pos);
					}
					global.GodMode = bit_state_has(bit_states, PLAYER_FLAGS.GODMODE);
					var local_team_changed = local_player.stats.Team != team_id;
					local_player.stats.Team = team_id;
					global.player_stats.Player_team = team_id;
					if (ds_map_exists(player_states, pid)) ds_map_set(player_states[? pid], "Team", team_id);
					if (team_id != TEAM.NONE) {
						global.game_struct.Rounds_win = team_round_wins[team_id];
						global.game_struct.Rounds_lost = team_round_wins[team_id == TEAM.POLICE ? TEAM.TERRORIST : TEAM.POLICE];
					}
					// Výsledek kola mohl dorazit dřív než potvrzení nového týmu.
					if (local_team_changed && round_resolved && instance_exists(oGameController)) {
						oGameController.player_win = last_round_winner == team_id;
						if (instance_exists(oDraw) && oDraw.RespawnMenu && !instance_exists(oChooseTeam)) reset_gui();
					}
					if (hp_is_current) {
						if (hp <= 0 && !local_player.death_handled) local_player.death_from_server = true;
						if (hp > local_player.stats.Health_points) {
							local_player.stats.Damage_health_points = hp;
							local_player.HPTimer = -1;
						}
						local_player.stats.Health_points = hp;
					}
					local_player.defusing_time = authoritative_defusing_time;
					local_player.defusing_max = authoritative_defusing_max;
				}
                continue;
            }

			var player_data = ds_map_find_value(player_states, pid);
			if (is_undefined(player_data)) {
				player_data = ds_map_create();
				ds_map_add(player_states, pid, player_data);
			}
			ds_map_set(player_data, "x", x_pos);
			ds_map_set(player_data, "y", y_pos);
			ds_map_set(player_data, "Team", team_id);
            
            // Update or create remote player
            var player = find_instance_by_network_id(oPlayer, pid);   
            if (player == noone) {
                player = create_remote_player(pid, x_pos, y_pos);
            }
            
            if (instance_exists(player)) {
                if (hp_is_current && hp > 0 && (player.death_handled || player.death_from_server || player.stats.Health_points <= 0
				|| (team_id != TEAM.NONE && round_reset_sequence > 0 && player_life_sequence[pid] < round_reset_sequence))) {
                    player_life_sequence[pid] = packet_sequence;
                    client_apply_player_respawn(pid, hp, x_pos, y_pos);
                }
                with (player) {
                    target_x = x_pos;
                    target_y = y_pos;
                    target_direction = direction_facing;
					network_aim_dx = aim_dx;
					network_aim_dy = aim_dy;
                    network_bit_state = bit_states;
					network_moving_state = moving_state_id;
					network_throw_grenade = (bit_states & PLAYER_FLAGS.THROWING_GRENADE) != 0;
					defusing = (bit_states & PLAYER_FLAGS.DEFUSING) != 0;
					defusing_time = authoritative_defusing_time;
					defusing_max = authoritative_defusing_max;
					moving_state = moving_state_id;
					stats.Team = team_id;
					if (hp_is_current && !is_undefined(stats)) {
						if (hp <= 0 && !death_handled) death_from_server = true;
						if (hp > stats.Health_points) {
							stats.Damage_health_points = hp;
							HPTimer = -1;
						}
						stats.Health_points = hp;
					}
                }
            }
        }
		oLightRenderer.tickCounter = buffer_read(receive_buffer, buffer_u8);
		oLightRenderer.CurrentHour = buffer_read(receive_buffer, buffer_u8);
		oLightRenderer.CurrentMinute = buffer_read(receive_buffer, buffer_u8);
		global.bomb_planted = buffer_read(receive_buffer, buffer_bool);
		global.bomb_timer = buffer_read(receive_buffer, buffer_u32);
		global.bomb_planter_pid = buffer_read(receive_buffer, buffer_s16);
		var tick_bomb_x = buffer_read(receive_buffer, buffer_f16);
		var tick_bomb_y = buffer_read(receive_buffer, buffer_f16);
		if (round_resolved) global.bomb_planted = false;
		if (!global.bomb_planted) with (oBomb) instance_destroy();
		if (global.bomb_planted && !instance_exists(oBomb) && layer_exists("ItemsO")) {
			instance_create_layer(tick_bomb_x, tick_bomb_y, "ItemsO", oBomb);
		}

		var tick_local_player = find_instance_by_network_id(oPlayer, my_pid);
		if (global.bomb_planted && instance_exists(tick_local_player) && tick_local_player.planting_pending) {
			with (tick_local_player) {
				if (global.bomb_planter_pid == network_id
				&& planting_slot >= 0
				&& global.Inventory[# planting_slot, INDEX.slot_id] == ITEM.Bomb) {
					ItemAmountSubstract(planting_slot, 1);
				}
				planting = false;
				planting_pending = false;
				planting_value = 0;
				planting_slot = -1;
				CanShoot = true;
				player_can_shoot = true;
			}
		}
    }
}

function send_tick_update_client() {
    with (oNetworkManager) {
        if (!is_connected || client_socket < 0) return;
        
        var player = find_instance_by_network_id(oPlayer, my_pid);
        if (!instance_exists(player)) return;
        
        buffer_seek(send_buffer, buffer_seek_start, 0);
        buffer_write(send_buffer, buffer_u8, PACKET.TICK_UPDATE);
        buffer_write(send_buffer, buffer_u32, send_sequence++);
        
        with (player) {
            buffer_write(other.send_buffer, buffer_f16, x);
            buffer_write(other.send_buffer, buffer_f16, y);
            buffer_write(other.send_buffer, buffer_f16, RotationAngle);
			buffer_write(other.send_buffer, buffer_f16, crosshair_x - x);
			buffer_write(other.send_buffer, buffer_f16, crosshair_y - y);
			
			var bit_states = 0;
			if(global.GodMode == true){bit_states |= PLAYER_FLAGS.GODMODE;}
			if(Moving == true){bit_states |= PLAYER_FLAGS.MOVING;}
			if(Reloading == true){bit_states |= PLAYER_FLAGS.RELOADING; }
			if(Flashed == true){bit_states |= PLAYER_FLAGS.FLASHED; }
			if(moving_state == STATES_PLAYER.prone_state){bit_states |= PLAYER_FLAGS.PRONE; }
			if(EquippedGrenadeTimer > -1){bit_states |= PLAYER_FLAGS.THROWING_GRENADE; }
			if(planting){bit_states |= PLAYER_FLAGS.PLANTING; }
			if(defusing){bit_states |= PLAYER_FLAGS.DEFUSING; }
			if(Healing){bit_states |= PLAYER_FLAGS.HEALING; }
			if(walking){bit_states |= PLAYER_FLAGS.WALKING; }
			if(running){bit_states |= PLAYER_FLAGS.RUNNING; }
				
			buffer_write(other.send_buffer, buffer_u16, bit_states);
			buffer_write(other.send_buffer, buffer_u8, moving_state);
			buffer_write(other.send_buffer, buffer_u8, stats.Team);
			buffer_write(other.send_buffer, buffer_f16, stats.Health_points);
			buffer_write(other.send_buffer, buffer_bool, find_item(ITEM.defuse_kit) != -1);
			buffer_write(other.send_buffer, buffer_u8, defusing_target);
        }
        
        network_send_udp(client_socket, server_ip, server_port, send_buffer, buffer_tell(send_buffer));
    }
}

function handle_weather_update_client(){
    with (oNetworkManager) {
        global.Weather = buffer_read(receive_buffer, buffer_u8);
	}
}

function send_heartbeat() {
    with (oNetworkManager) {
        if (!is_connected || client_socket < 0) return;
        
        buffer_seek(send_buffer, buffer_seek_start, 0);
        buffer_write(send_buffer, buffer_u8, PACKET.HEARTBEAT);
        buffer_write(send_buffer, buffer_u32, send_sequence++);
        
        network_send_udp(client_socket, server_ip, server_port, send_buffer, buffer_tell(send_buffer));
    }
}

#endregion

#region Statistiky a penize

function handle_stats_sync_client(packet_sequence){
	with(oNetworkManager){
		if (packet_sequence < round_reset_sequence) return;
		var previous_sequence = receive_sequences[? "stats"] ?? -1;
		if (packet_sequence <= previous_sequence) return;
		receive_sequences[? "stats"] = packet_sequence;
		var previous_hostage_penalty = server_player_stat_value(player_stats[? my_pid], "Hostage_penalty");
		var previous_kill_reward = server_player_stat_value(player_stats[? my_pid], "Kill_reward");
		var previous_round_reward = server_player_stat_value(player_stats[? my_pid], "Round_reward");
		var old_keys = ds_map_keys_to_array(player_stats);
		if (!is_array(old_keys)) old_keys = [];
		for(var old_index = 0; old_index < array_length(old_keys); old_index++){
			var old_stats = ds_map_find_value(player_stats, old_keys[old_index]);
			if(ds_exists(old_stats, ds_type_map)) ds_map_destroy(old_stats);
		}
		ds_map_clear(player_stats);

		var player_count = buffer_read(receive_buffer, buffer_u8);
		for(var player_index = 0; player_index < player_count; player_index++){
			var pid = buffer_read(receive_buffer, buffer_u8);
			var stats = ds_map_create();
			ds_map_add(stats, "Kills", buffer_read(receive_buffer, buffer_u16));
			ds_map_add(stats, "Assists", buffer_read(receive_buffer, buffer_u16));
			ds_map_add(stats, "Deaths", buffer_read(receive_buffer, buffer_u16));
			ds_map_add(stats, "Money", buffer_read(receive_buffer, buffer_s32));
			ds_map_add(stats, "InaccuracyModifier", buffer_read(receive_buffer, buffer_f32));
			ds_map_add(stats, "Headshots", buffer_read(receive_buffer, buffer_u32));
			ds_map_add(stats, "Headshot_hits", buffer_read(receive_buffer, buffer_u32));
			ds_map_add(stats, "Hit_shots", buffer_read(receive_buffer, buffer_u32));
			ds_map_add(stats, "Hostage_penalty", buffer_read(receive_buffer, buffer_u32));
			ds_map_add(stats, "Kill_reward", buffer_read(receive_buffer, buffer_u32));
			ds_map_add(stats, "Round_reward", buffer_read(receive_buffer, buffer_u32));
			for (var career_index = 0; career_index < 15; career_index++) ds_map_add(stats, career_stat_keys[career_index], buffer_read(receive_buffer, buffer_u32));
			for (var limit_index = 0; limit_index < 7; limit_index++) ds_map_add(stats, "round_buy_" + string(limit_index), buffer_read(receive_buffer, buffer_u8));
			team_bomb_bought = buffer_read(receive_buffer, buffer_bool);
			ds_map_add(player_stats, pid, stats);
			var player_obj = find_instance_by_network_id(oPlayer, pid);
			if (instance_exists(player_obj)) {
				player_obj.stats.Kills = ds_map_find_value(stats, "Kills");
				player_obj.stats.Assists = ds_map_find_value(stats, "Assists");
				player_obj.stats.Deaths = ds_map_find_value(stats, "Deaths");
				player_obj.inaccuracy_modifier = ds_map_find_value(stats, "InaccuracyModifier");
			}
			if (pid == my_pid) {
				apply_multiplayer_statistics(stats);
				global.player_stats.Money = ds_map_find_value(stats, "Money");
				// Součet pokut přežije ztrátu UDP; opakovaný snapshot už nic nezobrazí.
				var hostage_penalty = max(0, ds_map_find_value(stats, "Hostage_penalty") - previous_hostage_penalty);
				if (hostage_penalty > 0 && instance_exists(oDraw) && is_struct(oDraw.money_pos)) {
					damage_indicator("- " + string(hostage_penalty), oDraw.money_pos.xx, oDraw.money_pos.yy, c_red, spr_Coin, 0);
				}
				var kill_reward = max(0, ds_map_find_value(stats, "Kill_reward") - previous_kill_reward);
				if (kill_reward > 0 && instance_exists(oDraw) && is_struct(oDraw.money_pos)) {
					damage_indicator("+ " + string(kill_reward), oDraw.money_pos.xx, oDraw.money_pos.yy, MAIN_COLOR, spr_Coin, 0);
				}
				global.PlayerInaccuracy = ds_map_find_value(stats, "InaccuracyModifier");
				var round_reward = max(0, ds_map_find_value(stats, "Round_reward") - previous_round_reward);
				if (round_reward > 0 && instance_exists(oDraw) && is_struct(oDraw.money_pos)) {
					damage_indicator("+ " + string(round_reward), oDraw.money_pos.xx, oDraw.money_pos.yy, MAIN_COLOR, spr_Coin, 0);
				}
				global.game_struct.Match_kills = ds_map_find_value(stats, "Kills");
				global.game_struct.Match_assists = ds_map_find_value(stats, "Assists");
				global.game_struct.Match_deaths = ds_map_find_value(stats, "Deaths");
			}
		}
	}
}

#endregion

#region Predmety, nakupy a vybaveni

function send_item_use_update_client(item_use_id) {
	with (oNetworkManager) {
		if (is_server || !is_connected || client_socket < 0) return;

		buffer_seek(send_buffer, buffer_seek_start, 0);
		buffer_write(send_buffer, buffer_u8, PACKET.ITEM_USE_SYNC);
		buffer_write(send_buffer, buffer_u32, send_sequence++);
		buffer_write(send_buffer, buffer_u16, item_use_id);
		network_send_udp(client_socket, server_ip, server_port, send_buffer, buffer_tell(send_buffer));
	}
}

function handle_item_use_update_client() {
	with (oNetworkManager) {
		var pid = buffer_read(receive_buffer, buffer_u8);
		var item_use_id = buffer_read(receive_buffer, buffer_u16);
		if (pid == my_pid) return;

		var player_data = ds_map_find_value(player_states, pid);
		if (is_undefined(player_data)) {
			player_data = ds_map_create();
			ds_map_add(player_states, pid, player_data);
		}
		ds_map_set(player_data, "item_use_id", item_use_id);

		var player = find_instance_by_network_id(oPlayer, pid);
		if (instance_exists(player)) {
			if (player.stats.Health_points <= 0) item_use_id = ITEM.None;
			if (player.network_item_action_timer > -1) {
				player.network_item_use_restore_id = item_use_id;
			} else {
				player.network_item_use_id = item_use_id;
			}
		}
	}
}

function send_item_action_complete_client(item_id, value = 0, target_slot = 255) {
	with (oNetworkManager) {
		if (is_server || !is_connected || client_socket < 0) return;

		buffer_seek(send_buffer, buffer_seek_start, 0);
		buffer_write(send_buffer, buffer_u8, PACKET.ITEM_ACTION_SYNC);
		buffer_write(send_buffer, buffer_u32, send_sequence++);
		buffer_write(send_buffer, buffer_u16, item_id);
		buffer_write(send_buffer, buffer_f16, value);
		buffer_write(send_buffer, buffer_u8, target_slot);
		network_send_udp(client_socket, server_ip, server_port, send_buffer, buffer_tell(send_buffer));
	}
}

function handle_item_action_client() {
	with (oNetworkManager) {
		var pid = buffer_read(receive_buffer, buffer_u8);
		var item_id = buffer_read(receive_buffer, buffer_u16);
		var amount = buffer_read(receive_buffer, buffer_f16);
		var value = buffer_read(receive_buffer, buffer_f16);
		var target_slot = buffer_read(receive_buffer, buffer_u8);
		var player = find_instance_by_network_id(oPlayer, pid);

		if (item_id == ITEM.dilatation_pill) {
			global.time_step = .5;
			if (instance_exists(global.local_player)) {
				global.local_player.dilatation_timer = DILATATION_TIME;
			}
		}

		if (!instance_exists(player)) return;

		with (player) {
			if (is_local && item_id == ITEM.adrenaline) adrenaline_timer = value;
			if (is_local && item_id == ITEM.steroids) steroids_timer = value;
			if (is_remote && item_id != ITEM.HealingKit) {
				if (network_item_action_timer <= -1) network_item_use_restore_id = network_item_use_id;
				network_item_use_id = item_id;
				network_item_action_timer = 0.25 * game_get_speed(gamespeed_fps);
			}

			if (item_id == ITEM.HealingKit) {
				stats.Health_points = value;
				stats.Damage_health_points = value;
				Healing = false;
				HealingTime = -1;
				HealingItemId = ITEM.None;
				healing_pending = false;
				healing_request_timer = 0;
				CanShoot = true;

				if (amount > 0) {
					body_blood_stains = [];
					if (Visible) damage_indicator("+" + string(round(amount)), x, y - 30, c_green, spr_Icons, ICON.health);
				}
			} else if (is_caliber_box_item(item_id)) {
				if (is_local) {
					if (target_slot == OtherSlot.Primary || target_slot == OtherSlot.Secondary) {
						global.Inventory[# target_slot, INDEX.slot_clip_ammo] = round(value);
					}
				}
				if (amount > 0) {
					damage_indicator("+" + string(round(amount)), x, y - 30, c_white, spr_Icons, ICON.ammo);
				}
			}
		}
	}
}

function send_buy_request_client(){
	with(oNetworkManager){
		if(!is_connected || client_socket < 0 || pending_buy_item == ITEM.None) return;
		buffer_seek(send_buffer, buffer_seek_start, 0);
		buffer_write(send_buffer, buffer_u8, PACKET.BUY_ITEM);
		buffer_write(send_buffer, buffer_u32, send_sequence++);
		buffer_write(send_buffer, buffer_u32, round_reset_sequence);
		buffer_write(send_buffer, buffer_u16, pending_buy_id);
		buffer_write(send_buffer, buffer_u16, pending_buy_item);
		network_send_udp(client_socket, server_ip, server_port, send_buffer, buffer_tell(send_buffer));
		pending_buy_timer = 0;
	}
}

function handle_buy_result_client(){
	with(oNetworkManager){
		var request_id = buffer_read(receive_buffer, buffer_u16);
		var item_id = buffer_read(receive_buffer, buffer_u16);
		var approved = buffer_read(receive_buffer, buffer_bool);
		var money = buffer_read(receive_buffer, buffer_s32);
		if(request_id != pending_buy_id || item_id != pending_buy_item) return;
		pending_buy_item = ITEM.None;
		global.player_stats.Money = money;
		if(approved && instance_exists(global.local_player) && global.local_player.stats.Health_points > 0) grant_bought_item(item_id);
	}
}

function handle_equipment_update_client() {
    with (oNetworkManager) {
        var player_count = buffer_read(receive_buffer, buffer_u8);
        
        for (var i = 0; i < player_count; i++) {
            var pid = buffer_read(receive_buffer, buffer_u8);
            var helmet_id  = buffer_read(receive_buffer, buffer_u8);
            var helmet_dur = buffer_read(receive_buffer, buffer_f16);
            var armour_id  = buffer_read(receive_buffer, buffer_u8);
            var armour_dur = buffer_read(receive_buffer, buffer_f16);
            var shield_id  = buffer_read(receive_buffer, buffer_u8);
            var shield_dur = buffer_read(receive_buffer, buffer_f16);
            
            // Skip local player (we already have our own equipment)
            if (pid == my_pid) {continue;}
			var existing_player = find_instance_by_network_id(oPlayer, pid);
			if (instance_exists(existing_player) && existing_player.stats.Health_points <= 0) {
				helmet_id = ITEM.None;
				armour_id = ITEM.None;
				shield_id = ITEM.None;
			}
            
            // Store in player_states
            var player_data = ds_map_find_value(player_states, pid);
            if (is_undefined(player_data)) {
                player_data = ds_map_create();
                ds_map_add(player_states, pid, player_data);
            }
            
            ds_map_set(player_data, "helmet_id", helmet_id);
            ds_map_set(player_data, "helmet_dur", helmet_dur);
            ds_map_set(player_data, "armour_id", armour_id);
            ds_map_set(player_data, "armour_dur", armour_dur);
            ds_map_set(player_data, "shield_id", shield_id);
            ds_map_set(player_data, "shield_dur", shield_dur);
            
            // Update remote player object
            var player = find_instance_by_network_id(oPlayer, pid);
            if (instance_exists(player)) {
                with (player) {
                    network_helmet_id = helmet_id;
                    network_helmet_dur = helmet_dur;
                    network_armour_id = armour_id;
                    network_armour_dur = armour_dur;
                    network_shield_id = shield_id;
                    network_shield_dur = shield_dur;
                }
            }
        }
    }
}

function handle_weapon_update_client(packet_sequence) {
    with (oNetworkManager) {
        if (packet_sequence < round_reset_sequence) return;
        var player_count = buffer_read(receive_buffer, buffer_u8);
        
        for (var i = 0; i < player_count; i++) {
            var pid = buffer_read(receive_buffer, buffer_u8);
            var weapon_id  = buffer_read(receive_buffer, buffer_u16);
            var weapon_scope = buffer_read(receive_buffer, buffer_u8);
            var weapon_barrel = buffer_read(receive_buffer, buffer_u8);
            var weapon_grip = buffer_read(receive_buffer, buffer_u8);
            var weapon_suppressor = buffer_read(receive_buffer, buffer_u8);
            var weapon_ammo = buffer_read(receive_buffer, buffer_u16);
            var weapon_clip_ammo = buffer_read(receive_buffer, buffer_u16);
			var reload_count = buffer_read(receive_buffer, buffer_u32);
			var reload_item = buffer_read(receive_buffer, buffer_u16);
            var weapon_key = "weapon:" + string(pid);
            if (packet_sequence <= (receive_sequences[? weapon_key] ?? -1)) continue;
            ds_map_set(receive_sequences, weapon_key, packet_sequence);
            
            // Přeskoč local player (víme weapon)
            if (pid == my_pid) {continue;}
			var existing_player = find_instance_by_network_id(oPlayer, pid);
			if (instance_exists(existing_player) && existing_player.stats.Health_points <= 0) weapon_id = ITEM.None;
            
			//Uložíme weapon_id na serveru pro PID hráče
            var player_data = ds_map_find_value(player_states, pid);
            if (is_undefined(player_data)) {
                player_data = ds_map_create();
                ds_map_add(player_states, pid, player_data);
            }
			var previous_reload_count = ds_map_find_value(player_data, "reload_effect_count");
			if (is_undefined(previous_reload_count)) previous_reload_count = 0;
			if (reload_count > previous_reload_count) {
				ds_map_set(player_data, "reload_effect_count", reload_count);
				// Opožděné dokončení z minulého života nesmí vykreslit zásobník po respawnu.
				if (packet_sequence > player_life_sequence[pid]) create_remote_reload_particle(existing_player, reload_item);
			}
            ds_map_set(player_data, "weapon_id", weapon_id);
            ds_map_set(player_data, "weapon_scope", weapon_scope);
            ds_map_set(player_data, "weapon_barrel", weapon_barrel);
            ds_map_set(player_data, "weapon_grip", weapon_grip);
            ds_map_set(player_data, "weapon_suppressor", weapon_suppressor);
            ds_map_set(player_data, "weapon_ammo", weapon_ammo);
            ds_map_set(player_data, "weapon_clip_ammo", weapon_clip_ammo);
            
            // Update remote player
            var player = find_instance_by_network_id(oPlayer, pid);
            if (instance_exists(player)) {
                with (player) {
                    network_weapon_id = weapon_id;
                    network_scope = weapon_scope;
                    network_barrel = weapon_barrel;
                    network_grip = weapon_grip;
                    network_suppressor = weapon_suppressor;
                }
            }
        }
    }
}

function send_equipment_update_client() {
    with (oNetworkManager) {
        if (!is_connected || client_socket < 0) return;
        
        var player = find_instance_by_network_id(oPlayer, my_pid);
        if (!instance_exists(player)) return;
        
        buffer_seek(send_buffer, buffer_seek_start, 0);
        buffer_write(send_buffer, buffer_u8, PACKET.EQUIP_SYNC);
        buffer_write(send_buffer, buffer_u32, send_sequence++);
        
        with (player) {
            buffer_write(other.send_buffer, buffer_u8, global.Inventory[# OtherSlot.Helmet, INDEX.slot_id]);
            buffer_write(other.send_buffer, buffer_f16, global.Inventory[# OtherSlot.Helmet, INDEX.slot_durability]);
            buffer_write(other.send_buffer, buffer_u8, global.Inventory[# OtherSlot.Armour, INDEX.slot_id]);
            buffer_write(other.send_buffer, buffer_f16, global.Inventory[# OtherSlot.Armour, INDEX.slot_durability]);
            buffer_write(other.send_buffer, buffer_u8, global.Inventory[# OtherSlot.Shield, INDEX.slot_id]);
            buffer_write(other.send_buffer, buffer_f16, global.Inventory[# OtherSlot.Shield, INDEX.slot_durability]);
        }
        
        network_send_udp(client_socket, server_ip, server_port, send_buffer, buffer_tell(send_buffer));
    }
}

function send_weapon_update_client() {
    with (oNetworkManager) {
        if (!is_connected || client_socket < 0) return;
        
        var player = find_instance_by_network_id(oPlayer, my_pid);
        if (!instance_exists(player)) return;
        
        buffer_seek(send_buffer, buffer_seek_start, 0);
        buffer_write(send_buffer, buffer_u8, PACKET.WEAPON_SYNC);
        buffer_write(send_buffer, buffer_u32, send_sequence++);
        buffer_write(send_buffer, buffer_u32, round_reset_sequence);
        
        with (player) {
            buffer_write(other.send_buffer, buffer_u16, global.Inventory[# WeaponID, INDEX.slot_id]);
            buffer_write(other.send_buffer, buffer_u8, global.Inventory[# WeaponID, INDEX.slot_scope]);
            buffer_write(other.send_buffer, buffer_u8, global.Inventory[# WeaponID, INDEX.slot_barrel]);
            buffer_write(other.send_buffer, buffer_u8, global.Inventory[# WeaponID, INDEX.slot_grip]);
			buffer_write(other.send_buffer, buffer_u8, global.Inventory[# WeaponID, INDEX.slot_suppressor]);
			buffer_write(other.send_buffer, buffer_u16, global.Inventory[# WeaponID, INDEX.slot_ammo]);
			buffer_write(other.send_buffer, buffer_u16, global.Inventory[# WeaponID, INDEX.slot_clip_ammo]);
			write_weapon_inventory_snapshot(other.send_buffer, WeaponID);
		}
        
        network_send_udp(client_socket, server_ip, server_port, send_buffer, buffer_tell(send_buffer));
    }
}

function write_weapon_slots_snapshot(target_buffer, active_slot) {
	buffer_write(target_buffer, buffer_u8, active_slot);

	var weapon_slots = [OtherSlot.Primary, OtherSlot.Secondary];
	for (var slot_index = 0; slot_index < array_length(weapon_slots); slot_index++) {
		var slot = weapon_slots[slot_index];
		buffer_write(target_buffer, buffer_u16, global.Inventory[# slot, INDEX.slot_id]);
		buffer_write(target_buffer, buffer_u8, global.Inventory[# slot, INDEX.slot_scope]);
		buffer_write(target_buffer, buffer_u8, global.Inventory[# slot, INDEX.slot_barrel]);
		buffer_write(target_buffer, buffer_u8, global.Inventory[# slot, INDEX.slot_grip]);
		buffer_write(target_buffer, buffer_u8, global.Inventory[# slot, INDEX.slot_suppressor]);
		buffer_write(target_buffer, buffer_s16, global.Inventory[# slot, INDEX.slot_ammo]);
		buffer_write(target_buffer, buffer_s16, global.Inventory[# slot, INDEX.slot_clip_ammo]);
		buffer_write(target_buffer, buffer_f16, global.Inventory[# slot, INDEX.slot_durability]);
		buffer_write(target_buffer, buffer_u16, global.Inventory[# slot, INDEX.SlotAmount]);
	}
}

function write_weapon_inventory_snapshot(target_buffer, active_slot) {
	write_weapon_slots_snapshot(target_buffer, active_slot);

	var equipment_slots = [OtherSlot.Helmet, OtherSlot.Armour, OtherSlot.Shield];
	for (var equipment_index = 0; equipment_index < array_length(equipment_slots); equipment_index++) {
		var equipment_slot = equipment_slots[equipment_index];
		buffer_write(target_buffer, buffer_u16, global.Inventory[# equipment_slot, INDEX.slot_id]);
		buffer_write(target_buffer, buffer_f16, global.Inventory[# equipment_slot, INDEX.slot_durability]);
		buffer_write(target_buffer, buffer_u16, global.Inventory[# equipment_slot, INDEX.SlotAmount]);
	}
	var carried_items = get_death_drop_items(global.local_player, true);
	buffer_write(target_buffer, buffer_u8, array_length(carried_items));
	for (var carried_index = 0; carried_index < array_length(carried_items); carried_index++) {
		var carried = carried_items[carried_index];
		buffer_write(target_buffer, buffer_u8, carried[0]);
		buffer_write(target_buffer, buffer_u16, carried[1]);
		buffer_write(target_buffer, buffer_s16, carried[2]);
		buffer_write(target_buffer, buffer_s16, carried[3]);
		buffer_write(target_buffer, buffer_f16, carried[4]);
		buffer_write(target_buffer, buffer_u16, carried[5]);
		for (var attachment_index = 6; attachment_index < 10; attachment_index++) buffer_write(target_buffer, buffer_u8, carried[attachment_index]);
	}
	// Posledni grant pickupu, ktery uz tento snapshot opravdu obsahuje.
	var pickup_receipt = oNetworkManager.receive_sequences[? "pickup"] ?? -1;
	buffer_write(target_buffer, buffer_u32, pickup_receipt + 1);
}

#endregion

#region Prijem strel

/* Tracer networking functions */
function handle_projectile_spawn_client(packet_sequence) {
    with (oNetworkManager) {
        var proj_id   = buffer_read(receive_buffer, buffer_u16);
        var owner_pid = buffer_read(receive_buffer, buffer_u16);
        var x_pos     = buffer_read(receive_buffer, buffer_f16);
        var y_pos     = buffer_read(receive_buffer, buffer_f16);
        var angle       = buffer_read(receive_buffer, buffer_f16);
        var spd       = buffer_read(receive_buffer, buffer_f16);
		var index	  = buffer_read(receive_buffer, buffer_u8);
        var bx     = buffer_read(receive_buffer, buffer_f16);
        var by     = buffer_read(receive_buffer, buffer_f16);
		var dmg       = buffer_read(receive_buffer, buffer_f16);
		var item_id   = buffer_read(receive_buffer, buffer_u16);
		var owner_visible = buffer_read(receive_buffer, buffer_u8);
		var owner_name    = buffer_read(receive_buffer, buffer_string);
		var max_dist = buffer_read(receive_buffer, buffer_f16);
		var homing_id = index == 1 ? buffer_read(receive_buffer, buffer_u16) : 65535;

        if (ds_map_exists(projectiles_seen, projectile_network_key(owner_pid, proj_id))) return;
        if (owner_pid == my_pid) return;

        ds_map_set(projectiles_seen, projectile_network_key(owner_pid, proj_id), current_time);
		var p = find_network_actor(owner_pid)

        // Spawn traceru
		var tracer_object = create_bullet_tracer(
			[x_pos, y_pos],
			[bx, by],
			index,
			[
				item_id,
				angle,
				spd,
				max_dist
			],
			p,
			dmg,
			-1,
			[owner_name, owner_visible],
			find_network_actor(homing_id),
			[instance_exists(p) ? p.x : x_pos, instance_exists(p) ? p.y : y_pos],
			true,
			[false, true],
			[proj_id, owner_pid]
		);
		if(instance_exists(p)){
			if(p.object_index == oBot) {
				if (packet_sequence >= p.network_spawn_sequence) bot_network_shoot_effects(p, item_id);
			}
			else p.network_shoot_timer = 2;
		}
    }
}

#endregion

#region Zasahy a umrti

function send_bird_death_request(net_id, damage) {
    with (oNetworkManager) {
        if (!is_connected || client_socket < 0) return;

        buffer_seek(send_buffer, buffer_seek_start, 0);
        buffer_write(send_buffer, buffer_u8, PACKET.BIRD_SYNC);
        buffer_write(send_buffer, buffer_u32, send_sequence++);
        buffer_write(send_buffer, buffer_u8, 1); // destroy
        buffer_write(send_buffer, buffer_u8, net_id);
		buffer_write(send_buffer, buffer_f16, damage);

        network_send_udp(client_socket, server_ip, server_port, send_buffer, buffer_tell(send_buffer));
    }
}

function handle_player_death_client(packet_sequence) {
    with (oNetworkManager) {
        var attacker_pid = buffer_read(receive_buffer, buffer_u16);
        var victim_pid = buffer_read(receive_buffer, buffer_u8);
        var weapon_id = buffer_read(receive_buffer, buffer_u16);
        var attacker_name = buffer_read(receive_buffer, buffer_string);
        var weapon_name = buffer_read(receive_buffer, buffer_string);
		if (packet_sequence <= player_life_sequence[victim_pid]) return;
		player_life_sequence[victim_pid] = packet_sequence;

        var victim = find_instance_by_network_id(oPlayer, victim_pid);
        if (instance_exists(victim)) {
            with (victim) {
                stats.Health_points = 0;
				network_weapon_id = ITEM.None;
				network_item_use_id = ITEM.None;
				network_helmet_id = ITEM.None;
				network_armour_id = ITEM.None;
				network_shield_id = ITEM.None;
                death_from_server = true;
                death_attacker_pid = attacker_pid;
                KilledByName = attacker_name;
                KilledByWeapon = weapon_id > ITEM.None && weapon_id < ITEM.Total
                    ? tr_name(weapon_id) : weapon_name;
            }
			if (victim_pid == my_pid && victim.death_handled && instance_exists(oDraw)) {
				oDraw.KilledByName = victim.KilledByName;
				oDraw.KilledByWeapon = victim.KilledByWeapon;
			}
        }
		var victim_data = ds_map_find_value(player_states, victim_pid);
		if (!is_undefined(victim_data)) {
			ds_map_set(victim_data, "weapon_id", ITEM.None);
			ds_map_set(victim_data, "item_use_id", ITEM.None);
			ds_map_set(victim_data, "helmet_id", ITEM.None);
			ds_map_set(victim_data, "armour_id", ITEM.None);
			ds_map_set(victim_data, "shield_id", ITEM.None);
		}
    }
}

function handle_hit_client(packet_sequence) {
	with (oNetworkManager) {
		var attacker_pid = buffer_read(receive_buffer, buffer_u16);
		var victim_pid = buffer_read(receive_buffer, buffer_u16);
		var damage = buffer_read(receive_buffer, buffer_f16);
		var weapon_id = buffer_read(receive_buffer, buffer_u16);
		var hitbox_type = buffer_read(receive_buffer, buffer_u8);
		var impact_x = buffer_read(receive_buffer, buffer_f16);
		var impact_y = buffer_read(receive_buffer, buffer_f16);
		var hit_spd_mod = buffer_read(receive_buffer, buffer_f16);
		var aimpunch_modifier = buffer_read(receive_buffer, buffer_f16);
		var armour_dur = buffer_read(receive_buffer, buffer_f16);
		var helmet_dur = buffer_read(receive_buffer, buffer_f16);
		var shield_dur = buffer_read(receive_buffer, buffer_f16);
		var hp_after = buffer_read(receive_buffer, buffer_f32);
		var victim = find_network_actor(victim_pid);
		if (!instance_exists(victim)) return;
		var victim_bot = victim.object_index == oBot;
		if (victim_bot && packet_sequence < victim.network_spawn_sequence) return;
		if (!victim_bot && packet_sequence <= player_life_sequence[victim_pid]) return;
		var sequence_key = "hit:" + string(victim_pid);
		var previous_sequence = ds_map_find_value(receive_sequences, sequence_key);
		if (!is_undefined(previous_sequence) && packet_sequence <= previous_sequence) return;
		ds_map_set(receive_sequences, sequence_key, packet_sequence);
		if (attacker_pid == my_pid && victim_pid != my_pid && damage > 0 && victim.Visible && !position_under_visible_roof(victim.x, victim.y) && instance_exists(oCrosshair)) oCrosshair.HitMarker = hitbox_type <= HITBOX.HeadProne ? 4 : 0;
		var previous_hp = victim.stats.Health_points;
		var previous_durability = victim_bot ? [victim.ArmourDurability[0], victim.ArmourDurability[1], victim.ArmourDurability[2]] : [];
		hit_remote_object(damage, victim, hitbox_type, [impact_x, impact_y], hit_spd_mod, aimpunch_modifier, [armour_dur, helmet_dur, shield_dur], attacker_pid, weapon_id);
		if (victim_bot) {
			if (packet_sequence > victim.network_group_sequences[2]) {
				victim.network_group_sequences[2] = packet_sequence;
				victim.stats.Health_points = hp_after;
			} else {
				victim.stats.Health_points = previous_hp;
				victim.ArmourDurability = previous_durability;
			}
			if (victim.stats.Health_points <= 0) {
				ds_map_set(bot_remove_sequences, victim_pid, packet_sequence);
				client_remove_bot(victim, true);
			}
		} else if (packet_sequence > last_tick_sequence) {
			victim.stats.Health_points = hp_after;
			// Smrt musí proběhnout i tehdy, když se samostatný UDP paket ztratí.
			if (hp_after <= 0 && !victim.death_handled) victim.death_from_server = true;
		}
	}
}

function handle_hit_packet_client() {
    with (oNetworkManager) {
        var attacker_pid = buffer_read(receive_buffer, buffer_u8);
		var victim_pid   = buffer_read(receive_buffer, buffer_u8);
		var damage       = buffer_read(receive_buffer, buffer_f16);
		var weapon_id    = buffer_read(receive_buffer, buffer_u16);
        var hitbox_type    = buffer_read(receive_buffer, buffer_u8);
		var impact_x     = buffer_read(receive_buffer, buffer_f16);
		var impact_y     = buffer_read(receive_buffer, buffer_f16);
		var hit_spd_mod = buffer_read(receive_buffer, buffer_f16);
		var aimpunch_modifier = buffer_read(receive_buffer, buffer_f16);
		var armour_dur = buffer_read(receive_buffer, buffer_f16);
		var helmet_dur = buffer_read(receive_buffer, buffer_f16);
		var shield_dur = buffer_read(receive_buffer, buffer_f16);

        if (victim_pid != my_pid) {
            return;
        }

        var player = find_instance_by_network_id(oPlayer, my_pid);
        if (instance_exists(player)) {
			hit_remote_object(damage, player, hitbox_type, [impact_x, impact_y], hit_spd_mod, aimpunch_modifier, [armour_dur, helmet_dur, shield_dur], attacker_pid, weapon_id);
        }
    }
}

#endregion

#region Granaty, miny a exploze

function send_grenade_spawn_request(image_id, grenade_speed, target_x, target_y, item_id, throw_move_x, throw_move_y) {
    with (oNetworkManager) {
        if (!is_connected || client_socket < 0) return;

        buffer_seek(send_buffer, buffer_seek_start, 0);
        buffer_write(send_buffer, buffer_u8, PACKET.GRENADE_SYNC);
        buffer_write(send_buffer, buffer_u32, send_sequence++);
        buffer_write(send_buffer, buffer_u8, GRENADE_SYNC_ACTION.REQUEST_SPAWN);
        buffer_write(send_buffer, buffer_u8, image_id);
        buffer_write(send_buffer, buffer_f16, grenade_speed);
        buffer_write(send_buffer, buffer_f16, target_x);
        buffer_write(send_buffer, buffer_f16, target_y);
        buffer_write(send_buffer, buffer_u16, item_id);
        buffer_write(send_buffer, buffer_f16, throw_move_x);
        buffer_write(send_buffer, buffer_f16, throw_move_y);

        network_send_udp(client_socket, server_ip, server_port, send_buffer, buffer_tell(send_buffer));
    }
}

function handle_grenade_sync_client(packet_sequence) {
    with (oNetworkManager) {
        var action = buffer_read(receive_buffer, buffer_u8);

        switch (action) {
            case GRENADE_SYNC_ACTION.ROSTER:
				var previous_roster = ds_map_find_value(receive_sequences, "grenade_roster");
				if (!is_undefined(previous_roster) && packet_sequence <= previous_roster.sequence) return;
				var active_count = buffer_read(receive_buffer, buffer_u16);
				var active_ids = [];
				for (var active_index = 0; active_index < active_count; active_index++) array_push(active_ids, buffer_read(receive_buffer, buffer_u16));
				ds_map_set(receive_sequences, "grenade_roster", {sequence: packet_sequence, ids: active_ids});
				var synced_types = [oGrenade, oLandMine, oMolotovImpact];
				for (var type_index = 0; type_index < 3; type_index++){
					with (synced_types[type_index]) {
						if (network_id >= 0 && !array_contains(active_ids, network_id)) {
							var previous_state = ds_map_find_value(oNetworkManager.receive_sequences, "grenade:" + string(network_id));
							if (is_undefined(previous_state) || previous_state < packet_sequence) {
								ds_map_set(oNetworkManager.receive_sequences, "grenade:" + string(network_id), packet_sequence);
								instance_destroy();
							}
						}
					}
				}
				return;
            case GRENADE_SYNC_ACTION.MINE_STATE:
				client_read_mine_state(packet_sequence);
				return;
			case GRENADE_SYNC_ACTION.REMOVE:
				var removed_id = buffer_read(receive_buffer, buffer_u16);
				if (!accept_grenade_sequence(removed_id, packet_sequence)) return;
				var removed_grenade = find_instance_by_network_id(oGrenade, removed_id);
				if (instance_exists(removed_grenade)) instance_destroy(removed_grenade);
				var removed_mine = find_instance_by_network_id(oLandMine, removed_id);
				if (instance_exists(removed_mine)) instance_destroy(removed_mine);
				return;
            case GRENADE_SYNC_ACTION.PROJECTILE_EXPLODE:
				var exploded_projectile = buffer_read(receive_buffer, buffer_s32);
				var explosion_owner = buffer_read(receive_buffer, buffer_u16);
				var explosion_x = buffer_read(receive_buffer, buffer_f32);
				var explosion_y = buffer_read(receive_buffer, buffer_f32);
				var explosion_item = buffer_read(receive_buffer, buffer_u16);
				var explosion_damage = buffer_read(receive_buffer, buffer_f32);
				var previous_explosion = ds_map_find_value(receive_sequences, "explosion");
				if (!is_undefined(previous_explosion) && packet_sequence <= previous_explosion) return;
				ds_map_set(receive_sequences, "explosion", packet_sequence);
                // Pozde doruceny spawn uz nesmi obnovit vybuchlou strelu.
                if (exploded_projectile >= 0) ds_map_set(projectiles_seen, projectile_network_key(explosion_owner, exploded_projectile), current_time);
				if (exploded_projectile >= 0) with (oBulletTracer) {
					if (bullet_network_id == exploded_projectile && stats.Owner_id == explosion_owner && image_index == 1) instance_destroy();
				}
				create_grenade_explosion_visual(explosion_x, explosion_y, explosion_item, explosion_damage);
				return;
            case GRENADE_SYNC_ACTION.SPAWN:
                var net_id = buffer_read(receive_buffer, buffer_u16);
                var owner_pid = buffer_read(receive_buffer, buffer_u16);
                var x_pos = buffer_read(receive_buffer, buffer_f16);
                var y_pos = buffer_read(receive_buffer, buffer_f16);
                var grenade_dir = buffer_read(receive_buffer, buffer_f16);
                var grenade_speed = buffer_read(receive_buffer, buffer_f16);
                var image_id = buffer_read(receive_buffer, buffer_u8);
                var item_id = buffer_read(receive_buffer, buffer_u16);
                var owner_name = buffer_read(receive_buffer, buffer_string);
				var grenade_z = buffer_read(receive_buffer, buffer_f16);
				var grenade_zspeed = buffer_read(receive_buffer, buffer_f16);
				var explode_timer = buffer_read(receive_buffer, buffer_f16);
				var explosion_timer = buffer_read(receive_buffer, buffer_f16);
				var grenade_stuck = buffer_read(receive_buffer, buffer_bool);
				var stuck_actor_id = buffer_read(receive_buffer, buffer_u16);
				var stuck_x = buffer_read(receive_buffer, buffer_f16);
				var stuck_y = buffer_read(receive_buffer, buffer_f16);
				if (!accept_grenade_sequence(net_id, packet_sequence)) return;

                var grenade = find_instance_by_network_id(oGrenade, net_id);

                var owner = find_network_actor(owner_pid);
                var grenade_depth = 0;
                if (instance_exists(owner)) {
                    grenade_depth = owner.depth + 1;
                }

                if (!instance_exists(grenade)) grenade = instance_create_depth(x_pos, y_pos, grenade_depth, oGrenade);
				grenade.x = x_pos; grenade.y = y_pos;
				grenade.z = grenade_z; grenade.zspeed = grenade_zspeed;
				grenade.ExplodeTimer = explode_timer; grenade.ExplosionTimer = explosion_timer;
				grenade.stuck = grenade_stuck;
				grenade.stuck_to = find_network_actor(stuck_actor_id);
				grenade.stuck_offset_x = stuck_x; grenade.stuck_offset_y = stuck_y;
                grenade.network_id = net_id;
                grenade.network_owner_pid = owner_pid;
                if (owner_pid == my_pid) grenade.Visible = true;
                grenade.network_authority = false;
                grenade.network_visual_only = true;
                grenade.image_index = image_id;
                grenade.stats = {
                    Object_index: owner_pid >= 256 ? oBot : oPlayer,
                    Owner_id: owner_pid,
                    Owner_name: owner_name,
                    Speed: grenade_speed,
                    Object: owner,
                    Item_id: item_id,
                    Direction: grenade_dir
                };
            break;

            case GRENADE_SYNC_ACTION.EXPLODE:
                var explode_net_id = buffer_read(receive_buffer, buffer_u16);
                var explode_x = buffer_read(receive_buffer, buffer_f16);
                var explode_y = buffer_read(receive_buffer, buffer_f16);
                var explode_item_id = buffer_read(receive_buffer, buffer_u16);
                var explode_damage = buffer_read(receive_buffer, buffer_f16);
				if (!accept_grenade_sequence(explode_net_id, packet_sequence)) return;

                var visual_grenade = find_instance_by_network_id(oGrenade, explode_net_id);
                if (instance_exists(visual_grenade)) {
                    instance_destroy(visual_grenade);
                }
				var visual_mine = find_instance_by_network_id(oLandMine, explode_net_id);
				if (instance_exists(visual_mine)) instance_destroy(visual_mine);

				create_grenade_explosion_visual(explode_x, explode_y, explode_item_id, explode_damage, explode_net_id);
			break;

			case GRENADE_SYNC_ACTION.MOLOTOV_STATE:
				var impact_count = buffer_read(receive_buffer, buffer_u8);
				for(var impact_i = 0; impact_i < impact_count; impact_i++){
					var impact_net_id = buffer_read(receive_buffer, buffer_u16);
					var impact_x = buffer_read(receive_buffer, buffer_f16);
					var impact_y = buffer_read(receive_buffer, buffer_f16);
					var impact_age = buffer_read(receive_buffer, buffer_f16);
					if (!accept_grenade_sequence(impact_net_id, packet_sequence)) continue;

					var stale_grenade = find_instance_by_network_id(oGrenade, impact_net_id);
					if(instance_exists(stale_grenade)){
						instance_destroy(stale_grenade);
					}

					create_grenade_explosion_visual(
						impact_x,
						impact_y,
						ITEM.molotov,
						global.ItemIndex[# ITEM.molotov, ITEMSTATS.Damage],
						impact_net_id,
						impact_age
					);
				}
			break;
		}
    }
}

function accept_grenade_sequence(net_id, packet_sequence) {
	var sequence_key = "grenade:" + string(net_id);
	var previous_sequence = ds_map_find_value(oNetworkManager.receive_sequences, sequence_key);
	var roster = ds_map_find_value(oNetworkManager.receive_sequences, "grenade_roster");
	if (!is_undefined(roster) && packet_sequence < roster.sequence && !array_contains(roster.ids, net_id)) return false;
	if (!is_undefined(previous_sequence) && packet_sequence <= previous_sequence) return false;
	ds_map_set(oNetworkManager.receive_sequences, sequence_key, packet_sequence);
	return true;
}

function client_read_mine_state(packet_sequence) {
	with (oNetworkManager) {
		var net_id = buffer_read(receive_buffer, buffer_u16);
		var owner_id = buffer_read(receive_buffer, buffer_u16);
		var pos_x = buffer_read(receive_buffer, buffer_f32);
		var pos_y = buffer_read(receive_buffer, buffer_f32);
		var item_id = buffer_read(receive_buffer, buffer_u16);
		var mine_angle = buffer_read(receive_buffer, buffer_f16);
		var triggered = buffer_read(receive_buffer, buffer_bool);
		var trigger_time = buffer_read(receive_buffer, buffer_f16);
		var alpha_time = buffer_read(receive_buffer, buffer_f16);
		if (!accept_grenade_sequence(net_id, packet_sequence)) return;
		var mine = find_instance_by_network_id(oLandMine, net_id);
		if (!instance_exists(mine)) mine = instance_create_layer(pos_x, pos_y, "ItemsO", oLandMine, {network_id: net_id, network_replica: true});
		mine.network_owner_pid = owner_id;
		if (owner_id == my_pid) mine.Visible = true;
		mine.ImageIndex = global.ItemIndex[# item_id, ITEMSTATS.BulletCasingID];
		mine.image_index = mine.ImageIndex;
		mine.image_angle = mine_angle;
		mine.explode = triggered;
		mine.image_timer = trigger_time;
		mine.alpha_timer = alpha_time;
		mine.stats.Item_id = item_id;
		mine.stats.Owner_id = owner_id;
		mine.stats.Object = find_network_actor(owner_id);
		mine.stats.Object_index = owner_id >= 256 && owner_id != 65535 ? oBot : oPlayer;
		mine.alarm[0] = -1;
	}
}

#endregion

#region Bomba a rukojmi

function handle_hostage_sync_client(packet_sequence) {
	with (oNetworkManager) {
		var action = buffer_read(receive_buffer, buffer_u8);
		var point_x = buffer_read(receive_buffer, buffer_f32);
		var point_y = buffer_read(receive_buffer, buffer_f32);
		var interest_point = noone;
		with (oInterestPoint) {
			if (abs(x - point_x) < .01 && abs(y - point_y) < .01) interest_point = id;
		}
		if (!instance_exists(interest_point)) return;
		var state_key = "interest:" + string(point_x) + ":" + string(point_y);
		var previous_sequence = ds_map_find_value(receive_sequences, state_key);
		if (!is_undefined(previous_sequence) && packet_sequence <= previous_sequence) return;
		ds_map_set(receive_sequences, state_key, packet_sequence);
		with (interest_point) update_interest();
		var hostage = interest_point.interest_hostage;
		if (hostage != noone) instance_activate_object(hostage);

		if (action == HOSTAGE_SYNC_ACTION.STATE) {
			var hostage_alive = buffer_read(receive_buffer, buffer_bool);
			if (!hostage_alive) {
				if (instance_exists(hostage)) instance_destroy(hostage);
				interest_point.interest_hostage = noone;
				return;
			}
			if (!instance_exists(hostage)) {
				hostage = instance_create_layer(point_x, point_y, "LivingO", oHostage);
				hostage.interest_point = interest_point;
				interest_point.interest_hostage = hostage;
			}
			hostage.network_target_x = buffer_read(receive_buffer, buffer_f32);
			hostage.network_target_y = buffer_read(receive_buffer, buffer_f32);
			hostage.network_target_angle = buffer_read(receive_buffer, buffer_f16);
			hostage.rescue_completed = buffer_read(receive_buffer, buffer_bool);
			var rescuer_pid = buffer_read(receive_buffer, buffer_u8);
			if (!hostage.rescuing || rescuer_pid == 255 || hostage.rescue_completed || round_resolved) {
				hostage.x = hostage.network_target_x;
				hostage.y = hostage.network_target_y;
				hostage.RotationAngle = hostage.network_target_angle;
				hostage.image_angle = hostage.RotationAngle;
			}
			hostage.rescuing_player = rescuer_pid == 255 ? noone : find_instance_by_network_id(oPlayer, rescuer_pid);
			hostage.rescuing = instance_exists(hostage.rescuing_player);
			return;
		}
		switch (action) {
			case HOSTAGE_SYNC_ACTION.TAKEN:
				var rescuer_pid = buffer_read(receive_buffer, buffer_u8);
				var rescuer = find_instance_by_network_id(oPlayer, rescuer_pid);
				if (instance_exists(hostage) && instance_exists(rescuer)) {
					hostage.rescuing = true;
					hostage.rescuing_player = rescuer;
				}
			break;
			case HOSTAGE_SYNC_ACTION.DAMAGE:
				var particle_count = buffer_read(receive_buffer, buffer_u8);
				var body_part = buffer_read(receive_buffer, buffer_u8);
				var impact_x = buffer_read(receive_buffer, buffer_f16);
				var impact_y = buffer_read(receive_buffer, buffer_f16);
				var spray_dir = buffer_read(receive_buffer, buffer_f16);
				if (instance_exists(hostage)) hostage_hit_particles(body_part, particle_count, impact_x, impact_y, spray_dir, hostage.Visible);
			break;
		}
	}
}

function send_bomb_plant_request(plant_x, plant_y) {
	with (oNetworkManager) {
		if (is_server || !is_connected || client_socket < 0) return;

		buffer_seek(send_buffer, buffer_seek_start, 0);
		buffer_write(send_buffer, buffer_u8, PACKET.BOMB_SYNC);
		buffer_write(send_buffer, buffer_u32, send_sequence++);
		buffer_write(send_buffer, buffer_u8, BOMB_SYNC_ACTION.REQUEST_PLANT);
		buffer_write(send_buffer, buffer_f16, plant_x);
		buffer_write(send_buffer, buffer_f16, plant_y);
		network_send_udp(client_socket, server_ip, server_port, send_buffer, buffer_tell(send_buffer));
	}
}

function handle_bomb_sync_client(packet_sequence) {
	with (oNetworkManager) {
		var action = buffer_read(receive_buffer, buffer_u8);
		if (action != BOMB_SYNC_ACTION.PLANTED || round_resolved || packet_sequence <= last_tick_sequence || packet_sequence <= last_match_state_sequence) return;

		var planter_pid = buffer_read(receive_buffer, buffer_u8);
		var plant_x = buffer_read(receive_buffer, buffer_f16);
		var plant_y = buffer_read(receive_buffer, buffer_f16);
		var bomb_timer = buffer_read(receive_buffer, buffer_u32);
		var bomb_angle = buffer_read(receive_buffer, buffer_u16);

		var planted_bomb = instance_find(oBomb, 0);
		if (!instance_exists(oBomb) && layer_exists("ItemsO")) {
			planted_bomb = instance_create_layer(plant_x, plant_y, "ItemsO", oBomb);
		}
		if (instance_exists(planted_bomb)) {
			planted_bomb.image_angle = bomb_angle;
		}
		global.bomb_planted = true;
		global.bomb_timer = bomb_timer;
		global.bomb_planter_pid = planter_pid;

		var local_player = find_instance_by_network_id(oPlayer, my_pid);
		if (instance_exists(local_player) && local_player.network_id == planter_pid) {
			with (local_player) {
				if (planter_pid == network_id
				&& planting_slot >= 0
				&& global.Inventory[# planting_slot, INDEX.slot_id] == ITEM.Bomb) {
					ItemAmountSubstract(planting_slot, 1);
				}
				planting = false;
				planting_pending = false;
				planting_value = 0;
				planting_slot = -1;
				CanShoot = true;
				player_can_shoot = true;
			}
		}

		var planter = find_instance_by_network_id(oPlayer, planter_pid);
		if (instance_exists(planter)) {
			planter.planting = false;
			planter.planting_value = 0;
		}
	}
}

#endregion

#region Kulomety

function send_machine_gun_request_client(action, gun) {
	with (oNetworkManager) {
		if (!is_connected || client_socket < 0 || !instance_exists(gun)) return;

		buffer_seek(send_buffer, buffer_seek_start, 0);
		buffer_write(send_buffer, buffer_u8, PACKET.MACHINE_GUN_SYNC);
		buffer_write(send_buffer, buffer_u32, send_sequence++);
		buffer_write(send_buffer, buffer_u8, action);
		buffer_write(send_buffer, buffer_f16, gun.x);
		buffer_write(send_buffer, buffer_f16, gun.y);
		network_send_udp(client_socket, server_ip, server_port, send_buffer, buffer_tell(send_buffer));
	}
}

function handle_machine_gun_sync_client(packet_sequence) {
	with (oNetworkManager) {
		var action = buffer_read(receive_buffer, buffer_u8);
		var gun_x = buffer_read(receive_buffer, buffer_f16);
		var gun_y = buffer_read(receive_buffer, buffer_f16);
		var gun = find_machine_gun_at(gun_x, gun_y);
		if (!instance_exists(gun)) return;

		if (action == MACHINE_GUN_SYNC_ACTION.AMMO) {
			gun.stats.Ammo = buffer_read(receive_buffer, buffer_u16);
			gun.stats.Clip_ammo = buffer_read(receive_buffer, buffer_u16);
			if (gun.operator_pid == my_pid && instance_exists(global.local_player)) {
				global.Inventory[# OtherSlot.Primary, INDEX.slot_ammo] = gun.stats.Ammo;
				global.Inventory[# OtherSlot.Primary, INDEX.slot_clip_ammo] = gun.stats.Clip_ammo;
			}
			return;
		}

		if (action != MACHINE_GUN_SYNC_ACTION.STATE) return;
		var gun_angle = buffer_read(receive_buffer, buffer_f16);
		var operator_pid = buffer_read(receive_buffer, buffer_s32);
		var ammo = buffer_read(receive_buffer, buffer_u16);
		var clip_ammo = buffer_read(receive_buffer, buffer_u16);
		var scope = buffer_read(receive_buffer, buffer_u8);
		var barrel = buffer_read(receive_buffer, buffer_u8);
		var grip = buffer_read(receive_buffer, buffer_u8);
		var suppressor = buffer_read(receive_buffer, buffer_u8);

		var state_key = "machine_gun:" + string(gun_x) + ":" + string(gun_y);
		if (packet_sequence <= (receive_sequences[? state_key] ?? -1)) return;
		receive_sequences[? state_key] = packet_sequence;
		// Opozdene potvrzeni obsazeni nesmi znovu pripojit mrtveho nebo respawnuteho hrace.
		if (operator_pid >= 0 && operator_pid < 256
		&& packet_sequence <= player_life_sequence[operator_pid]) operator_pid = -1;

		var previous_pid = gun.operator_pid;
		var previous_operator = gun.stats.Object;
		if (!instance_exists(previous_operator) && previous_pid >= 0) {
			previous_operator = find_network_actor(previous_pid);
		}
		if (instance_exists(previous_operator) && previous_operator.network_id != operator_pid) {
			if (previous_operator.object_index == oBot) {
				previous_operator.machine_gun_object = noone;
				previous_operator.State = STATES.Idle;
			} else if (previous_operator.network_id == my_pid) {
				dismount_local_player_from_machine_gun(previous_operator, gun);
			} else {
				previous_operator.moving_state = STATES_PLAYER.none_state;
				previous_operator.network_moving_state = STATES_PLAYER.none_state;
				previous_operator.network_weapon_id = ITEM.None;
			}
		}

		gun.image_angle = gun_angle;
		gun.operator_pid = operator_pid;
		gun.stats.Object = noone;
		gun.stats.Ammo = ammo;
		gun.stats.Clip_ammo = clip_ammo;
		gun.stats.Slot_scope = scope;
		gun.stats.Slot_barrel = barrel;
		gun.stats.Slot_grip = grip;
		gun.stats.Slot_suppressor = suppressor;

		if (operator_pid < 0) return;
		var player = find_network_actor(operator_pid);
		if (!instance_exists(player)) return;

		gun.stats.Object = player;
		if (player.object_index == oBot) {
			player.machine_gun_object = gun;
			player.State = STATES.MACHINE_GUN;
		} else if (operator_pid == my_pid) {
			mount_local_player_to_machine_gun(player, gun);
		} else {
			var mount_pos = local_to_world(0, 96, gun.image_angle, gun);
			player.x = mount_pos[0];
			player.y = mount_pos[1];
			player.target_x = player.x;
			player.target_y = player.y;
			player.moving_state = STATES_PLAYER.machine_gun_state;
			player.network_moving_state = STATES_PLAYER.machine_gun_state;
			player.network_weapon_id = ITEM.basic_machine_gun;
			player.network_scope = scope;
			player.network_barrel = barrel;
			player.network_grip = grip;
			player.network_suppressor = suppressor;
		}
	}
}

#endregion

#region Laser emitters

function send_laser_active_request(laser_inst, requested_active) {
	with (oNetworkManager) {
		if (!is_connected || is_server || !instance_exists(laser_inst)) return;
		buffer_seek(send_buffer, buffer_seek_start, 0);
		buffer_write(send_buffer, buffer_u8, PACKET.LASER_SYNC);
		buffer_write(send_buffer, buffer_u32, send_sequence++);
		buffer_write(send_buffer, buffer_u8, 1); // Switch request
		buffer_write(send_buffer, buffer_f32, laser_inst.x);
		buffer_write(send_buffer, buffer_f32, laser_inst.y);
		buffer_write(send_buffer, buffer_bool, requested_active);
		network_send_udp(client_socket, server_ip, server_port, send_buffer, buffer_tell(send_buffer));
	}
}

function handle_laser_sync_client(packet_sequence) {
	with (oNetworkManager) {
		if (buffer_read(receive_buffer, buffer_u8) != 0) return;
		var emitter_x = buffer_read(receive_buffer, buffer_f32);
		var emitter_y = buffer_read(receive_buffer, buffer_f32);
		var synced_active = buffer_read(receive_buffer, buffer_bool);
		var synced_laser_time = buffer_read(receive_buffer, buffer_u16);
		var synced_laser_timer = buffer_read(receive_buffer, buffer_f32);
		var synced_l_spd = buffer_read(receive_buffer, buffer_f16);
		var synced_emitting_time = buffer_read(receive_buffer, buffer_u16);
		var synced_emitting_timer = buffer_read(receive_buffer, buffer_f32);
		var synced_l_dist = buffer_read(receive_buffer, buffer_f16);
		var synced_l_n = buffer_read(receive_buffer, buffer_u8);
		var synced_points = [];
		var synced_stops = [];
		for (var ray_index = 0; ray_index < synced_l_n; ray_index++) {
			array_push(synced_points, buffer_read(receive_buffer, buffer_f16));
			array_push(synced_stops, buffer_read(receive_buffer, buffer_f16));
		}
		var laser_inst = find_laser_emitter_at(emitter_x, emitter_y);
		if (!instance_exists(laser_inst) || packet_sequence <= laser_inst.laser_last_sync_sequence) return;
		var laser_was_emitting = laser_inst.active && laser_inst.emitting_timer > 0;
		laser_inst.laser_last_sync_sequence = packet_sequence;
		laser_inst.active = synced_active;
		laser_inst.laser_time = synced_laser_time;
		laser_inst.laser_timer = synced_laser_timer;
		laser_inst.l_spd = synced_l_spd;
		laser_inst.emitting_time = synced_emitting_time;
		laser_inst.emitting_timer = synced_emitting_timer;
		laser_inst.l_dist = synced_l_dist;
		laser_inst.l_n = synced_l_n;
		laser_inst.l_points = synced_points;
		laser_inst.l_stops = synced_stops;
		// Stav cestoval priblizne polovinu RTT. Neporovnavame hodiny ruznych pocitacu.
		var latency_frames = clamp(ping_ms / 2000, 0, .5) * game_get_speed(gamespeed_fps);
		with (laser_inst) advance_network_visual(latency_frames);
		if (laser_inst.active && laser_inst.emitting_timer > 0 && !laser_was_emitting) {
			var listener_target = get_audio_listener_target();
			if (instance_exists(listener_target) && point_distance(laser_inst.x, laser_inst.y, listener_target.x, listener_target.y) <= 384) {
				play_sound(laser_inst.x, laser_inst.y, snd_Laser);
			}
		}
	}
}

#endregion

#region Ptaci

function handle_bird_sync_client() {
	instance_activate_object(oBird);
    with (oNetworkManager) {
        var action = buffer_read(receive_buffer, buffer_u8);

        switch (action) {
            case 0:
                var net_id = buffer_read(receive_buffer, buffer_u8);
				var bird_state = buffer_read(receive_buffer, buffer_u8);
                var x_pos = buffer_read(receive_buffer, buffer_f16);
                var y_pos = buffer_read(receive_buffer, buffer_f16);
				var dir = buffer_read(receive_buffer, buffer_f16);
				var spd = buffer_read(receive_buffer, buffer_f16);
				var timer = buffer_read(receive_buffer, buffer_s16);

                var bird_inst = find_instance_by_network_id(oBird, net_id);
				if (!instance_exists(bird_inst)) bird_inst = instance_create_depth(x_pos, y_pos, -100, oBird);
				bird_inst.network_target_x = x_pos;
				bird_inst.network_target_y = y_pos;
                bird_inst.network_id = net_id;
				bird_inst.is_local = false;
				bird_inst.state = bird_state;
				bird_inst.direction = dir;
				bird_inst.image_angle = dir;
				bird_inst.speed = spd;
				if (bird_state == 1) bird_inst.base_spd_fly = spd / max(global.time_step, 0.001);
				bird_inst.alarm[0] = timer;
				
                if(bird_state == 1){
                        bird_inst.sprite_index = spr_BirdFlying;
                        bird_inst.image_speed = 0.75;
                        bird_inst.depth = -100;
                }else{
                        bird_inst.sprite_index = spr_BirdWalking;
                        bird_inst.image_speed = 0.25;
                        bird_inst.depth = 100;
                }
				
            break;
            case 1: 
                var net_id_destroy = buffer_read(receive_buffer, buffer_u8);
				var damage = buffer_read(receive_buffer, buffer_f16);
				var make_snd = buffer_read(receive_buffer, buffer_u8);
                var inst_destroy = find_instance_by_network_id(oBird, net_id_destroy);

				var BloodSplashNumber = round(damage / 5);
				var BloodParticleNumber = round(damage / 2);
				if (instance_exists(inst_destroy)) {
					if(make_snd == true){
						create_blood(BloodSplashNumber, inst_destroy.x, inst_destroy.y, c_red, BloodParticleNumber);		
						play_sound(inst_destroy.x, inst_destroy.y, snd_BirdDeath, find_instance_by_network_id(oPlayer, oNetworkManager.my_pid));
					}
                    instance_destroy(inst_destroy);
                }
            break;
			
			case 2:
                net_id = buffer_read(receive_buffer, buffer_u8);
				bird_state = buffer_read(receive_buffer, buffer_u8);
				dir = buffer_read(receive_buffer, buffer_f16);
				spd = buffer_read(receive_buffer, buffer_f16);
				timer = buffer_read(receive_buffer, buffer_s16);

                bird_inst = find_instance_by_network_id(oBird, net_id);
                if (instance_exists(bird_inst)) {
					bird_inst.direction = dir;
					bird_inst.image_angle = dir;
					bird_inst.speed = spd;
					if (bird_state == 1) bird_inst.base_spd_fly = spd / max(global.time_step, 0.001);
					bird_inst.state = bird_state;
					bird_inst.alarm[0] = timer;
					bird_inst.image_index = 0;
					
					if(bird_state == 1){
						bird_inst.sprite_index = spr_BirdFlying;
						bird_inst.image_speed = 0.75;
						bird_inst.depth = -100;
					}else{
						bird_inst.sprite_index = spr_BirdWalking;
						bird_inst.image_speed = 0.25;
						bird_inst.depth = 100;
					}
                }
			break;
			
            case 3:
	            net_id = buffer_read(receive_buffer, buffer_u8);
	            var move_timer = buffer_read(receive_buffer, buffer_s16);
	            var move_x = buffer_read(receive_buffer, buffer_f16);
	            var move_y = buffer_read(receive_buffer, buffer_f16);

	            bird_inst = find_instance_by_network_id(oBird, net_id);
	            if (instance_exists(bird_inst)) {
	                bird_inst.move_timer = move_timer;
	                bird_inst.move_pos[0] = move_x;
	                bird_inst.move_pos[1] = move_y;
	            }
			break;

			case 4:
	            net_id = buffer_read(receive_buffer, buffer_u8);
				bird_state = buffer_read(receive_buffer, buffer_u8);
	            var bird_x = buffer_read(receive_buffer, buffer_f16);
	            var bird_y = buffer_read(receive_buffer, buffer_f16);
				dir = buffer_read(receive_buffer, buffer_f16);
				spd = buffer_read(receive_buffer, buffer_f16);
				timer = buffer_read(receive_buffer, buffer_s16);
	            move_timer = buffer_read(receive_buffer, buffer_s16);
	            move_x = buffer_read(receive_buffer, buffer_f16);
	            move_y = buffer_read(receive_buffer, buffer_f16);

	            bird_inst = find_instance_by_network_id(oBird, net_id);
	            if (instance_exists(bird_inst)) {
					bird_inst.network_target_x = bird_x;
					bird_inst.network_target_y = bird_y;
					bird_inst.direction = dir;
					bird_inst.image_angle = dir;
					bird_inst.speed = spd;
					if (bird_state == 1) bird_inst.base_spd_fly = spd / max(global.time_step, 0.001);
					bird_inst.state = bird_state;
					bird_inst.alarm[0] = timer;
	                bird_inst.move_timer = move_timer;
	                bird_inst.move_pos[0] = move_x;
	                bird_inst.move_pos[1] = move_y;

					if(bird_state == 1){
						bird_inst.sprite_index = spr_BirdFlying;
						bird_inst.image_speed = 0.75;
						bird_inst.depth = -100;
					}else{
						bird_inst.sprite_index = spr_BirdWalking;
						bird_inst.image_speed = 0.25;
						bird_inst.depth = 100;
					}
	            }
			break;
        }
    }
}

#endregion

#region Letadla

function send_airplane_damage_request(net_id, damage, hit_x, hit_y) {
    with (oNetworkManager) {
        if (!is_connected || client_socket < 0 || net_id < 0) return;

        buffer_seek(send_buffer, buffer_seek_start, 0);
        buffer_write(send_buffer, buffer_u8, PACKET.AIRPLANE_SYNC);
        buffer_write(send_buffer, buffer_u32, send_sequence++);
        buffer_write(send_buffer, buffer_u8, AIRPLANE_SYNC_ACTION.REQUEST_DAMAGE);
        buffer_write(send_buffer, buffer_u16, net_id);
        buffer_write(send_buffer, buffer_f16, damage);
        buffer_write(send_buffer, buffer_f16, hit_x);
        buffer_write(send_buffer, buffer_f16, hit_y);

        network_send_udp(client_socket, server_ip, server_port, send_buffer, buffer_tell(send_buffer));
    }
}

function client_read_airplane_state(packet_sequence) {
	with (oNetworkManager) {
		var net_id = buffer_read(receive_buffer, buffer_u16);
		var pos_x = buffer_read(receive_buffer, buffer_f32);
		var pos_y = buffer_read(receive_buffer, buffer_f32);
		var flight_dir = buffer_read(receive_buffer, buffer_f16);
		var hp = buffer_read(receive_buffer, buffer_f16);
		var drop_timer = buffer_read(receive_buffer, buffer_s16);
		var flight_speed = buffer_read(receive_buffer, buffer_f16);

		var sequence_key = "airplane:" + string(net_id);
		var previous_sequence = receive_sequences[? sequence_key];
		if (!is_undefined(previous_sequence) && packet_sequence <= previous_sequence) return;
		receive_sequences[? sequence_key] = packet_sequence;

		// Paket nese polohu na serveru; odhadneme posun za cestu ke klientovi.
		var latency_frames = clamp(ping_ms / 2000, 0, .15) * game_get_speed(gamespeed_fps);
		var latency_travel = flight_speed * latency_frames;
		pos_x += lengthdir_x(latency_travel, flight_dir);
		pos_y += lengthdir_y(latency_travel, flight_dir);

		var plane = find_instance_by_network_id(oAirPlane, net_id);
		if (!instance_exists(plane)) {
			plane = instance_create_depth(pos_x, pos_y, -1500, oAirPlane);
			plane.network_id = net_id;
			plane.direction = flight_dir;
			plane.image_angle = flight_dir;
		}
		plane.network_target_x = pos_x;
		plane.network_target_y = pos_y;
		plane.network_target_direction = flight_dir;
		plane.network_move_speed = flight_speed;
		plane.stats.Health_points = hp;
		plane.alarm[0] = drop_timer;
	}
}

function handle_airplane_sync_client(packet_sequence) {
    with (oNetworkManager) {
        var action = buffer_read(receive_buffer, buffer_u8);

        switch (action) {
            case AIRPLANE_SYNC_ACTION.SPAWN:
            case AIRPLANE_SYNC_ACTION.UPDATE:
                client_read_airplane_state(packet_sequence);
            break;

            case AIRPLANE_SYNC_ACTION.DESTROY:
                var net_id = buffer_read(receive_buffer, buffer_u16);
                var explode_visual = buffer_read(receive_buffer, buffer_u8);
                var x_pos = buffer_read(receive_buffer, buffer_f16);
                var y_pos = buffer_read(receive_buffer, buffer_f16);
                var item_id = buffer_read(receive_buffer, buffer_u16);
                var damage = buffer_read(receive_buffer, buffer_f16);

                var sequence_key = "airplane:" + string(net_id);
                var previous_sequence = receive_sequences[? sequence_key];
                if (!is_undefined(previous_sequence) && packet_sequence <= previous_sequence) return;
                receive_sequences[? sequence_key] = packet_sequence;

                var plane = find_instance_by_network_id(oAirPlane, net_id);
                if (instance_exists(plane)) {
                    instance_destroy(plane);
                }

                if (explode_visual) {
                    create_grenade_explosion_visual(x_pos, y_pos, item_id, damage);
                }
            break;

            case AIRPLANE_SYNC_ACTION.BOMB_SPAWN:
                var bomb_id = buffer_read(receive_buffer, buffer_u16);
                var plane_id = buffer_read(receive_buffer, buffer_u16);
                x_pos = buffer_read(receive_buffer, buffer_f16);
                y_pos = buffer_read(receive_buffer, buffer_f16);
                item_id = buffer_read(receive_buffer, buffer_u16);
                damage = buffer_read(receive_buffer, buffer_f16);

                var bomb = find_instance_by_network_id(oMissile, bomb_id);
                if (!instance_exists(bomb)) {
                    bomb = instance_create_layer(x_pos, y_pos, "OtherO", oMissile);
                }

                with (bomb) {
                    network_id = bomb_id;
                    network_authority = false;
                    network_visual_only = true;
                    stats.Item_id = item_id;
                    stats.Damage = damage;
                    stats.Owner_name = "Aircraft";
                    stats.Object = noone;
                }
            break;

            case AIRPLANE_SYNC_ACTION.BOMB_EXPLODE:
                bomb_id = buffer_read(receive_buffer, buffer_u16);
                x_pos = buffer_read(receive_buffer, buffer_f16);
                y_pos = buffer_read(receive_buffer, buffer_f16);
                item_id = buffer_read(receive_buffer, buffer_u16);
                damage = buffer_read(receive_buffer, buffer_f16);

                bomb = find_instance_by_network_id(oMissile, bomb_id);
                if (instance_exists(bomb)) {
                    instance_destroy(bomb);
                }

                create_grenade_explosion_visual(x_pos, y_pos, item_id, damage);
            break;
        }
    }
}

#endregion
