// Autoritativni server: prijem pozadavku, herni pravidla a odesilani stavu klientum.
// Synchronizace specificka pouze pro boty je v bot_network.

#region Pripojeni a prijem paketu

function start_server() {
    with (oNetworkManager) {
		singleplayer_settings = undefined; // Host používá a ukládá vlastní nastavení.
		global.sudo = false;
        server_socket = network_create_socket_ext(network_type, server_port);
        
        if (server_socket < 0) {
            show_debug_message("Failed to create server socket!");
            return false;
        }
		// Kameru probudime jeste v menu, aby presla do serverove mistnosti.
		instance_activate_object(oCamera);
		global.MapID = MAP.DesertMP;
		global.player_stats.Player_team = TEAM.NONE;
		global.player_stats.Money = ROUND_STARTING_MONEY;
		global.game_struct.Rounds_win = 0;
		global.game_struct.Rounds_lost = 0;
		global.game_struct.Current_round = 1;
		global.game_struct.Win_streak = array_create(2, 0);
		global.game_struct.Loss_streak = array_create(2, 0);
		global.game_struct.Match_kills = 0;
		global.game_struct.Match_assists = 0;
		global.game_struct.Match_deaths = 0;
		career_stat_totals = array_create(15, 0);
		ds_grid_clear(global.Inventory, 0);
		ds_grid_clear(global.MouseSlot, 0);
		reset_player_door_keys();
        
        is_server = true;
        is_connected = true;
        my_pid = 0; // Server is player 0        
        show_debug_message("Server started on port " + string(server_port));
        
        return true;
    }
    return false;
}

function handle_server_receive(sender_ip, sender_port) {
    with (oNetworkManager) {
        buffer_seek(receive_buffer, buffer_seek_start, 0);
        var packet_type = buffer_read(receive_buffer, buffer_u8);
        var sequence = buffer_read(receive_buffer, buffer_u32);
		if (packet_type != PACKET.CONNECT_REQUEST
		&& (room != rm_ServerTest || !layer_exists("LivingO") || !layer_exists("ItemsO")
		|| !layer_exists("OtherO") || !instance_exists(global.local_player) || !instance_exists(oLightRenderer))) {
			return;
		}

        var key = sender_ip + ":" + string(sender_port);
		if (packet_type != PACKET.CONNECT_REQUEST) {
			if (!ds_map_exists(clients, key)) return;
			ds_map_set(client_timeout, key, current_time);
		}

		// Old gameplay packets can arrive after the new room has loaded.
		if (match_number > 0 && packet_type != PACKET.CONNECT_REQUEST
		&& packet_type != PACKET.REQUEST_INIT && packet_type != PACKET.HEARTBEAT
		&& packet_type != PACKET.PING && packet_type != PACKET.DISCONNECT
		&& packet_type != PACKET.MATCH_FINISHED_ACK) {
			var init_sequence = server_player_state_value(clients[? key], "match_init_sequence", -1);
			if (init_sequence < 0 || sequence <= init_sequence) return;
		}

        switch (packet_type) {
            case PACKET.CONNECT_REQUEST: handle_connect_request(sender_ip, sender_port); break;

            case PACKET.TICK_UPDATE: handle_tick_update_server(key); break;

            case PACKET.PROJECTILE_SPAWN: handle_projectile_spawn_server(key); break;

			case PACKET.OBJECT_SYNC: handle_object_sync_server(key); break;

            case PACKET.HEARTBEAT: break;
				
			case PACKET.EQUIP_SYNC: handle_equipment_update_server(key); break;

			case PACKET.DISCONNECT: handle_client_disconnect(key, true); break;

            case PACKET.HIT: handle_hit_server(key); break;
			
			case PACKET.WEAPON_SYNC: handle_weapon_update_server(key, sequence); break;
			
			case PACKET.REQUEST_INIT: handle_init_sync_server(key, sequence); break;

			case PACKET.MATCH_FINISHED_ACK: server_ack_finished_match(key); break;

			case PACKET.RATING: server_send_ratings(key); break;
			
			case PACKET.PLAYER_RESPAWN: handle_player_respawn_server(key); break;
			
			case PACKET.PING: handle_ping_server(sender_ip, sender_port); break;
			
			case PACKET.BIRD_SYNC: handle_bird_sync_server(key); break;

			case PACKET.GRENADE_SYNC: handle_grenade_sync_server(key); break;

			case PACKET.AIRPLANE_SYNC: handle_airplane_sync_server(key); break;

			case PACKET.BOMB_SYNC: handle_bomb_sync_server(key); break;

			case PACKET.ITEM_USE_SYNC: handle_item_use_update_server(key); break;

			case PACKET.ITEM_ACTION_SYNC: handle_item_action_server(key); break;

			case PACKET.MACHINE_GUN_SYNC: handle_machine_gun_sync_server(key); break;
			case PACKET.LASER_SYNC: handle_laser_sync_server(key); break;
			case PACKET.BUY_ITEM: handle_buy_request_server(key); break;
			case PACKET.TEAM_SELECT: handle_team_select_server(key); break;
			case PACKET.SUDO_SYNC: handle_sudo_command_server(key, sequence); break;
			case PACKET.BOT_SYNC: handle_bot_sync_server(key); break;
			
        }
    }
}

function sent_server_udp(server_socket, socket_key, send_buffer){
	var parts = string_split(socket_key, ":");
	var ip = parts[0];
	var port = real(parts[1]);
	network_send_udp(server_socket, ip, port, send_buffer, buffer_tell(send_buffer));

}

#endregion

#region Pripojeni a odpojeni hracu

function handle_connect_request(sender_ip, sender_port) {
    with (oNetworkManager) {
		if (room != rm_ServerTest || !instance_exists(global.local_player)) return;
		buffer_read(receive_buffer, buffer_string); // Jméno v původním CONNECT_REQUEST.
		var rating_ep = buffer_read(receive_buffer, buffer_f32);
		var rating_rd = buffer_read(receive_buffer, buffer_f32);
		var rating_games = buffer_read(receive_buffer, buffer_u32);
        var client_key = sender_ip + ":" + string(sender_port);
        var pid = -1;

        if (ds_map_exists(clients, client_key)) {
            pid = ds_map_find_value(clients, client_key);
        } else {
            for (var candidate_pid = 1; candidate_pid <= max_clients; candidate_pid++) {
                var pid_used = false;
                var clients_count = ds_map_size(clients);

                if (clients_count > 0) {
                    var key = ds_map_find_first(clients);
                    for (var i = 0; i < clients_count; i++) {
                        if (ds_map_find_value(clients, key) == candidate_pid) {
                            pid_used = true;
                            break;
                        }
                        key = ds_map_find_next(clients, key);
                    }
                }

                if (!pid_used) {
                    pid = candidate_pid;
                    break;
                }
            }

            if (pid == -1) {
                show_debug_message("Connection rejected: server is full");
                return;
            }

            ds_map_add(clients, client_key, pid);
        }

		if (!ds_map_exists(player_stats, pid)) {
			var stats = ds_map_create();
			ds_map_set(stats, "Kills", 0);
			ds_map_set(stats, "Assists", 0);
			ds_map_set(stats, "Deaths", 0);
			ds_map_set(stats, "Money", ROUND_STARTING_MONEY);
			ds_map_set(stats, "InaccuracyModifier", 1);
			ds_map_add(player_stats, pid, stats);
		}

        ds_map_set(client_timeout, client_key, current_time);

		var player_data = server_get_player_state(pid);
		var new_rating = !ds_map_exists(player_data, "rating_ep");
		if (new_rating) {
			ds_map_set(player_data, "rating_ep", rating_ep);
			ds_map_set(player_data, "rating_rd", max(.001, rating_rd));
			ds_map_set(player_data, "rating_games", rating_games);
		}
		if (!ds_map_exists(player_data, "x")) {
			var spawn_pos = server_choose_player_spawn(global.local_player.respawn_x, global.local_player.respawn_y);
			ds_map_set(player_data, "x", spawn_pos[0]);
			ds_map_set(player_data, "y", spawn_pos[1]);
		}

        buffer_seek(send_buffer, buffer_seek_start, 0);
        buffer_write(send_buffer, buffer_u8, PACKET.CONNECT_ACCEPT);
        buffer_write(send_buffer, buffer_u32, send_sequence++);
        buffer_write(send_buffer, buffer_u8, pid);
		buffer_write(send_buffer, buffer_f16, player_data[? "x"]);
		buffer_write(send_buffer, buffer_f16, player_data[? "y"]);
		buffer_write(send_buffer, buffer_u32, match_number);
		buffer_write(send_buffer, buffer_u32, max(0, match_start_sequence));
		var settings = network_sudo_settings();
		for (var setting_index = 0; setting_index < array_length(settings); setting_index++) buffer_write(send_buffer, buffer_f32, variable_global_get(settings[setting_index][1]));
        network_send_udp(server_socket, sender_ip, sender_port, send_buffer, buffer_tell(send_buffer));
		if (new_rating) server_send_ratings();
    }
}

function server_drop_disconnected_inventory(player_data, drop_x, drop_y, drop_owner_pid) {
	if (server_player_stat_value(player_data, "inventory_dropped")) return;
	var local_inventory = player_data == oNetworkManager.player_states[? oNetworkManager.my_pid];
	var carried_items = local_inventory ? get_death_drop_items(global.local_player, true) : ds_map_find_value(player_data, "inventory_items");
	if (!is_array(carried_items)) return;
	// Smrt a nasledne odpojeni nesmi vytvorit stejny inventar podruhe.
	ds_map_set(player_data, "inventory_dropped", true);
	var pickup_result = ds_map_find_value(player_data, "pickup_result");
	if (is_struct(pickup_result)) pickup_result.dropped = true;
	var retained_items = [];
	for (var carried_index = 0; carried_index < array_length(carried_items); carried_index++) {
		var carried = carried_items[carried_index];
		var item_id = carried[1];
		if (item_id == ITEM.HealingKit) {
			// Healing kit se po smrti nezahazuje, musi zustat i v serverove evidenci.
			array_push(retained_items, carried);
			continue;
		}
		if (!local_inventory && (carried[0] == OtherSlot.Primary || carried[0] == OtherSlot.Secondary)) {
			var prefix = carried[0] == OtherSlot.Primary ? "primary" : "secondary";
			var active_slot = ds_map_find_value(player_data, "active_weapon_slot");
			if (active_slot == carried[0]) prefix = "weapon";
			item_id = server_player_stat_value(player_data, prefix + "_id");
			carried[2] = server_player_stat_value(player_data, prefix + "_ammo");
			carried[3] = server_player_stat_value(player_data, prefix + "_clip_ammo");
			var sockets = ["scope", "barrel", "grip", "suppressor"];
			for (var socket_index = 0; socket_index < 4; socket_index++) {
				var attachment_id = ds_map_find_value(player_data, prefix + "_" + sockets[socket_index]);
				if (!is_undefined(attachment_id)) carried[6 + socket_index] = attachment_id;
			}
		}
		if (item_id <= ITEM.None || item_id >= ITEM.Total) continue;
		if (carried[0] == OtherSlot.Helmet) carried[4] = server_player_stat_value(player_data, "helmet_dur");
		if (carried[0] == OtherSlot.Armour) carried[4] = server_player_stat_value(player_data, "armour_dur");
		if (carried[0] == OtherSlot.Shield) carried[4] = server_player_stat_value(player_data, "shield_dur");
		ItemDrop(item_id, drop_x, drop_y, carried[2], carried[3], carried[4], max(1, carried[5]), carried[6], carried[7], carried[8], carried[9], drop_owner_pid);
	}
	ds_map_set(player_data, "inventory_items", retained_items);
}

function server_kick_player(target_pid) {
	with (oNetworkManager) {
		if (!is_server || target_pid == my_pid || floor(target_pid) != target_pid) return false;
		var keys = ds_map_keys_to_array(clients);
		if (!is_array(keys)) keys = [];
		for (var i = 0; i < array_length(keys); i++) {
			var socket_key = keys[i];
			if (clients[? socket_key] != target_pid) continue;

			// Stejny DISCONNECT jako pri odchodu. Kopie snizi sanci ztraty oznameni.
			buffer_seek(send_buffer, buffer_seek_start, 0);
			buffer_write(send_buffer, buffer_u8, PACKET.DISCONNECT);
			buffer_write(send_buffer, buffer_u32, send_sequence++);
			buffer_write(send_buffer, buffer_u8, target_pid);
			buffer_write(send_buffer, buffer_u8, false);
			repeat (3) sent_server_udp(server_socket, socket_key, send_buffer);
			handle_client_disconnect(socket_key);
			return true;
		}
	}
	return false;
}

function handle_client_disconnect(socket_id, read_inventory_snapshot = false) {
    with (oNetworkManager) {
        if (ds_map_exists(clients, socket_id)) {
            var pid = ds_map_find_value(clients, socket_id);
            show_debug_message("Player " + string(pid) + " disconnected");

			var player_data = ds_map_find_value(player_states, pid);
			if (is_undefined(player_data)) {
				player_data = ds_map_create();
				ds_map_add(player_states, pid, player_data);
			}

			if (read_inventory_snapshot) {
				var has_inventory_snapshot = buffer_read(receive_buffer, buffer_u8);
				if (has_inventory_snapshot) server_read_weapon_inventory_snapshot(player_data);
			}

			server_release_machine_gun(pid);

			var player = find_instance_by_network_id(oPlayer, pid);
			var drop_x = ds_map_find_value(player_data, "x");
			var drop_y = ds_map_find_value(player_data, "y");
			if (is_undefined(drop_x)) drop_x = 0;
			if (is_undefined(drop_y)) drop_y = 0;
			if (instance_exists(player)) {
				drop_x = player.x;
				drop_y = player.y;
			}

			server_drop_disconnected_inventory(player_data, drop_x, drop_y, pid);
            
            // Zachováme výsledky před zrušením PID; nové připojení se stejným PID je jiný účastník.
			server_record_rating_actor(pid, true, true);
            // Remove player data
            ds_map_delete(clients, socket_id);
            ds_map_delete(client_timeout, socket_id);
			ds_map_destroy(player_data);
            ds_map_delete(player_states, pid);
			if(ds_map_exists(player_stats, pid)){
				var disconnected_stats = ds_map_find_value(player_stats, pid);
				if(ds_exists(disconnected_stats, ds_type_map)) ds_map_destroy(disconnected_stats);
				ds_map_delete(player_stats, pid);
			}
            
            // Destroy player object
			if (instance_exists(player)) instance_destroy(player);
			// Notify other clients
			player_disconnect_broadcast(pid);
			server_fill_bot_teams();
			server_check_round_end();
        }
    }
}

function check_client_timeouts() {
    with (oNetworkManager) {
        var socket_key = ds_map_find_first(client_timeout);
        var to_remove = ds_list_create();
        
        for (var i = 0; i < ds_map_size(client_timeout); i++) {
            var last_time = ds_map_find_value(client_timeout, socket_key);
            
            if (current_time - last_time > timeout_threshold) {
                ds_list_add(to_remove, socket_key);
            }
            
            socket_key = ds_map_find_next(client_timeout, socket_key);
        }
        
        // Remove timed out clients
        for (var i = 0; i < ds_list_size(to_remove); i++) {
            handle_client_disconnect(ds_list_find_value(to_remove, i));
        }
        
        ds_list_destroy(to_remove);
    }
}

function player_disconnect_broadcast(pid) {
    with (oNetworkManager) {
        buffer_seek(send_buffer, buffer_seek_start, 0);
        buffer_write(send_buffer, buffer_u8, PACKET.DISCONNECT);
        buffer_write(send_buffer, buffer_u32, send_sequence++);
        buffer_write(send_buffer, buffer_u8, pid);
		buffer_write(send_buffer, buffer_u8, false); // Not a server shutdown.
        
        var socket_key = ds_map_find_first(clients);
        for (var i = 0; i < ds_map_size(clients); i++) {
            sent_server_udp(server_socket, socket_key, send_buffer)
            socket_key = ds_map_find_next(clients, socket_key);
        }
    }
}

#endregion

#region Sudo a prikazy konzole

function server_set_client_sudo(plr_id, enabled){
	with(oNetworkManager){
		if(!is_server) return false;

		var socket_key = ds_map_find_first(clients);
		while(!is_undefined(socket_key)){
			if(ds_map_find_value(clients, socket_key) == plr_id){
				ds_map_set(server_get_player_state(plr_id), "sudo", enabled);
				buffer_seek(send_buffer, buffer_seek_start, 0);
				buffer_write(send_buffer, buffer_u8, PACKET.SUDO_SYNC);
				buffer_write(send_buffer, buffer_u32, send_sequence++);
				buffer_write(send_buffer, buffer_u8, plr_id);
				buffer_write(send_buffer, buffer_u8, enabled ? 1 : 0);
				sent_server_udp(server_socket, socket_key, send_buffer);
				return true;
			}
			socket_key = ds_map_find_next(clients, socket_key);
		}
	}
	return false;
}

// Příkaz povolí server podle oprávnění uloženého u odesílatele, ne podle klientského flagu.
function handle_sudo_command_server(socket_key, packet_sequence){
	with (oNetworkManager) {
		var command_name = buffer_read(receive_buffer, buffer_string);
		var command_value = buffer_read(receive_buffer, buffer_f32);
		var target_pid = buffer_read(receive_buffer, buffer_u8);
		var sender_pid = ds_map_find_value(clients, socket_key);
		var sender_data = server_get_player_state(sender_pid);
		if (ds_map_find_value(sender_data, "sudo") != true) return;
		var previous_sequence = ds_map_find_value(sender_data, "sudo_sequence");
		if (!is_undefined(previous_sequence) && packet_sequence <= previous_sequence) return;
		ds_map_set(sender_data, "sudo_sequence", packet_sequence);
		server_apply_console_command(command_name, command_value, target_pid);
	}
}

function server_apply_console_command(command_name, command_value, target_pid){
	if (!IS_NET || !oNetworkManager.is_server || !console_command_is_networked(command_name)) return false;
	var settings = network_sudo_settings();
	for (var setting_index = 0; setting_index < array_length(settings); setting_index++) {
		if (settings[setting_index][0] != command_name) continue;
		var setting_value = command_name == "set time speed" ? max(1, command_value)
			: (command_name == "set fov angle" ? (command_value mod 360)
			: (command_name == "set hitbox alpha" ? clamp(command_value, 0, 1) : return_logical_value(command_value)));
		network_apply_sudo_setting(settings[setting_index][1], setting_value);
		server_broadcast_match_state();
		return true;
	}
	if (command_name == "kick player") return server_kick_player(target_pid);
	var target_player = find_instance_by_network_id(oPlayer, target_pid);
	if (!instance_exists(target_player)) return false;
	var target_data = server_get_player_state(target_pid);
	switch (command_name) {
		case "godmode":
			var enabled = return_logical_value(command_value) == 1;
			ds_map_set(target_data, "godmode", enabled);
			var target_state = server_player_state_value(target_pid, "state", 0) & ~PLAYER_FLAGS.GODMODE;
			if (enabled) target_state |= PLAYER_FLAGS.GODMODE;
			ds_map_set(target_data, "state", target_state);
			target_player.network_bit_state = target_state;
			if (target_pid == oNetworkManager.my_pid) global.GodMode = enabled;
			break;
		case "set buy time":
			oDraw.buy_time = max(command_value * game_get_speed(gamespeed_fps), 0);
			server_broadcast_match_state();
			break;
		case "set money":
		case "set inaccuracy modifier":
			var target_stats = ds_map_find_value(oNetworkManager.player_stats, target_pid);
			if (is_undefined(target_stats)) return false;
			if (command_name == "set money") {
				command_value = round(command_value);
				ds_map_set(target_stats, "Money", command_value);
				target_player.stats.Money = command_value;
				if (target_pid == oNetworkManager.my_pid) global.player_stats.Money = command_value;
			} else {
				command_value = max(0, command_value);
				ds_map_set(target_stats, "InaccuracyModifier", command_value);
				target_player.inaccuracy_modifier = command_value;
				if (target_pid == oNetworkManager.my_pid) global.PlayerInaccuracy = command_value;
			}
			send_stats_broadcast();
			break;
		case "give item":
			var item_id = clamp(round(command_value), ITEM.None + 1, ITEM.Total - 1);
			ItemDrop(item_id, target_player.x, target_player.y);
			break;
		case "set weather":
			global.Weather = clamp(round(command_value), WEATHER.SUN, WEATHER.SNOW);
			if (global.Weather != WEATHER.RAIN) audio_stop_sound(snd_Rain);
			send_weather_broadcast();
			break;
		case "set time":
			if (!instance_exists(oLightRenderer)) return false;
			var time_minutes = max(0, floor(command_value)) mod (24 * 60);
			oLightRenderer.CurrentHour = floor(time_minutes / 60);
			oLightRenderer.CurrentMinute = time_minutes mod 60;
			break;
	}
	return true;
}

#endregion

#region Zapasy, kola a rating

function server_send_ratings(socket_key = "") {
	with (oNetworkManager) {
		var ids = ds_map_keys_to_array(player_states);
		if (!is_array(ids)) ids = [];
		buffer_seek(send_buffer, buffer_seek_start, 0);
		buffer_write(send_buffer, buffer_u8, PACKET.RATING);
		buffer_write(send_buffer, buffer_u32, send_sequence++);
		buffer_write(send_buffer, buffer_u8, array_length(ids));
		for (var i = 0; i < array_length(ids); i++) {
			var pid = ids[i];
			buffer_write(send_buffer, buffer_u8, pid);
			buffer_write(send_buffer, buffer_f32, server_player_state_value(pid, "rating_ep", convert_to_eggy_scale(MIN_EP)));
			buffer_write(send_buffer, buffer_f32, server_player_state_value(pid, "rating_rd", convert_to_eggy_scale(RD_START, true)));
			buffer_write(send_buffer, buffer_u32, server_player_state_value(pid, "rating_games", 0));
		}
		if (socket_key != "") {
			sent_server_udp(server_socket, socket_key, send_buffer);
		} else {
			var keys = ds_map_keys_to_array(clients);
			if (!is_array(keys)) keys = [];
			for (var i = 0; i < array_length(keys); i++) sent_server_udp(server_socket, keys[i], send_buffer);
		}
	}
}

// Jedna položka je nepřerušená účast v jednom týmu. Archiv používá stávající ERS roster.
function server_record_rating_actor(actor_id, close_record = false, departed = false) {
	with (oNetworkManager) {
		if (!is_server || server_match_finished() && !close_record) return;
		var actor_stats = network_actor_stats(actor_id);
		if (!is_struct(actor_stats)) return;
		var score_data = actor_id < 256 ? player_stats[? actor_id] : undefined;
		var kills = actor_id < 256 ? (score_data[? "rating_kills"] ?? array_create(MAX_ROUNDS + 1, 0))
			: (variable_struct_exists(actor_stats, "rating_kills") ? actor_stats.rating_kills : array_create(MAX_ROUNDS + 1, 0));
		var headshots = actor_id < 256 ? (score_data[? "rating_headshots"] ?? array_create(MAX_ROUNDS + 1, 0))
			: (variable_struct_exists(actor_stats, "rating_headshots") ? actor_stats.rating_headshots : array_create(MAX_ROUNDS + 1, 0));
		var record_index = variable_struct_exists(actor_stats, "ers_record") ? actor_stats.ers_record : -1;
		if (close_record) {
			if (record_index < 0) return;
			var record = final_rating_roster[record_index];
			record.weight = max(0, current_time - record.started);
			for (var round_index = 0; round_index <= MAX_ROUNDS; round_index++) {
				record.kills[round_index] = max(0, kills[round_index] - record.base_kills[round_index]);
				record.headshots[round_index] = max(0, headshots[round_index] - record.base_headshots[round_index]);
			}
			actor_stats.ers_record = -1;
			if (departed) for (var entry_index = 0; entry_index < array_length(final_rating_roster); entry_index++) {
				if (final_rating_roster[entry_index].participant == record.participant) final_rating_roster[entry_index].pid = 65535;
			}
			return;
		}
		if (record_index >= 0 || (actor_stats.Team != TEAM.POLICE && actor_stats.Team != TEAM.TERRORIST)) return;
		var participant = variable_struct_exists(actor_stats, "ers_participant") ? actor_stats.ers_participant : array_length(final_rating_roster);
		var record = {pid: actor_id, participant: participant, team: actor_stats.Team,
			ep: actor_id < 256 ? server_player_state_value(actor_id, "rating_ep", global.game_struct.Multi_ep) : actor_stats.Rank_ep,
			rd: actor_id < 256 ? server_player_state_value(actor_id, "rating_rd", global.game_struct.Multi_rd) : actor_stats.Rank_rd,
			started: current_time, weight: 0, kills: array_create(MAX_ROUNDS + 1, 0), headshots: array_create(MAX_ROUNDS + 1, 0),
			base_kills: array_create(MAX_ROUNDS + 1, 0), base_headshots: array_create(MAX_ROUNDS + 1, 0)};
		array_copy(record.base_kills, 0, kills, 0, MAX_ROUNDS + 1);
		array_copy(record.base_headshots, 0, headshots, 0, MAX_ROUNDS + 1);
		actor_stats.ers_record = array_length(final_rating_roster);
		actor_stats.ers_participant = participant;
		array_push(final_rating_roster, record);
	}
}

function server_finish_multiplayer_rating() {
	with (oNetworkManager) {
		apply_multiplayer_statistics(player_stats[? my_pid]);
		var ids = ds_map_keys_to_array(player_states);
		if (!is_array(ids)) ids = [];
		for (var i = 0; i < array_length(ids); i++) {
			var pid = ids[i];
			if (server_player_state_value(pid, "Team", TEAM.NONE) == TEAM.NONE) continue;
			server_record_rating_actor(pid, true);
			var player_data = player_states[? pid];
			ds_map_set(player_data, "rating_finished_match", true);
		}
		var bot_ids = ds_map_keys_to_array(bot_registry);
		if (!is_array(bot_ids)) bot_ids = [];
		for (var i = 0; i < array_length(bot_ids); i++) server_record_rating_actor(bot_ids[i], true);
		var match_duration = max(1, current_time - rating_match_started);
		for (var i = 0; i < array_length(final_rating_roster); i++) final_rating_roster[i].weight /= match_duration;
		update_eggy_rating_system(0, global.MapID, true, final_rating_roster);
	}
}

function server_send_match_state(socket_key) {
	with (oNetworkManager) {
		if (!is_server || !instance_exists(oDraw)) return;
		if (clear_round_items) return;
		buffer_seek(send_buffer, buffer_seek_start, 0);
		buffer_write(send_buffer, buffer_u8, PACKET.MATCH_STATE);
		buffer_write(send_buffer, buffer_u32, send_sequence++);
		buffer_write(send_buffer, buffer_u32, match_number);
		buffer_write(send_buffer, buffer_u32, max(0, match_start_sequence));
		buffer_write(send_buffer, buffer_u32, max(0, ceil(oDraw.buy_time)));
		buffer_write(send_buffer, buffer_u32, round_reset_sequence);
		buffer_write(send_buffer, buffer_bool, global.healing);
		buffer_write(send_buffer, buffer_bool, global.random_spawn);
		var settings = network_sudo_settings();
		for (var setting_index = 0; setting_index < array_length(settings); setting_index++) buffer_write(send_buffer, buffer_f32, variable_global_get(settings[setting_index][1]));
		buffer_write(send_buffer, buffer_u8, team_round_wins[TEAM.POLICE]);
		buffer_write(send_buffer, buffer_u8, team_round_wins[TEAM.TERRORIST]);
		buffer_write(send_buffer, buffer_bool, round_resolved);
		buffer_write(send_buffer, buffer_u8, last_round_winner);
		buffer_write(send_buffer, buffer_u16, next_round_at < 0 ? 0 : clamp(ceil(next_round_at - current_time), 0, 10000));
		// Vlastní konečné statistiky dorazí i při ztrátě posledního STATS_SYNC.
		var recipient_stats = player_stats[? clients[? socket_key]];
		for (var stat_index = 0; stat_index < 15; stat_index++) buffer_write(send_buffer, buffer_u32, server_player_stat_value(recipient_stats, career_stat_keys[stat_index]));
		// Strucny seznam napravi ztracene create/delete pakety bez posilani cele vybavy.
		var item_ids = ds_map_keys_to_array(item_registry);
		if (!is_array(item_ids)) item_ids = [];
		buffer_write(send_buffer, buffer_u16, array_length(item_ids));
		for (var item_index = 0; item_index < array_length(item_ids); item_index++) {
			var item_data = item_registry[? item_ids[item_index]];
			buffer_write(send_buffer, buffer_u16, item_ids[item_index]);
			buffer_write(send_buffer, buffer_u32, item_data[? "spawn_sequence"]);
		}
		if (server_match_finished()) {
			var recipient_pid = clients[? socket_key];
			var eligible = server_player_state_value(recipient_pid, "rating_finished_match", false);
			var player_count = eligible ? array_length(final_rating_roster) : 0;
			buffer_write(send_buffer, buffer_u16, player_count);
			var played_rounds = team_round_wins[TEAM.POLICE] + team_round_wins[TEAM.TERRORIST];
			for (var i = 0; i < player_count; i++) {
				var record = final_rating_roster[i];
				buffer_write(send_buffer, buffer_u16, record.pid);
				buffer_write(send_buffer, buffer_u16, record.participant);
				buffer_write(send_buffer, buffer_f32, record.weight);
				buffer_write(send_buffer, buffer_u8, record.team);
				buffer_write(send_buffer, buffer_f32, record.ep);
				buffer_write(send_buffer, buffer_f32, record.rd);
				for (var round_index = 0; round_index < played_rounds; round_index++) {
					buffer_write(send_buffer, buffer_u16, record.kills[round_index]);
					buffer_write(send_buffer, buffer_u16, record.headshots[round_index]);
				}
			}
		}
		sent_server_udp(server_socket, socket_key, send_buffer);
	}
}

function server_broadcast_match_state() {
	with (oNetworkManager) {
		if (!is_server) return;
		var socket_key = ds_map_find_first(clients);
		for (var client_index = 0; client_index < ds_map_size(clients); client_index++) {
			server_send_match_state(socket_key);
			socket_key = ds_map_find_next(clients, socket_key);
		}
	}
}

function server_match_finished() {
	return oNetworkManager.round_resolved
		&& max(oNetworkManager.team_round_wins[TEAM.POLICE], oNetworkManager.team_round_wins[TEAM.TERRORIST]) >= (MAX_ROUNDS / 2 + 1);
}

function server_request_new_match() {
	with (oNetworkManager) {
		if (!is_server || new_match_requested || !server_match_finished()) return;
		new_match_requested = true;
		server_broadcast_match_state();
	}
}

function server_ack_finished_match(socket_key) {
	if (buffer_read(receive_buffer, buffer_u32) != match_number || !server_match_finished()) return;
	var data = server_get_player_state(clients[? socket_key]);
	data[? "match_finished_ack"] = true;
	data[? "rating_ep"] = buffer_read(receive_buffer, buffer_f32);
	data[? "rating_rd"] = max(.001, buffer_read(receive_buffer, buffer_f32));
	data[? "rating_games"] = buffer_read(receive_buffer, buffer_u32);
}

function server_try_start_new_match() {
	var keys = ds_map_keys_to_array(clients);
	if (!is_array(keys)) keys = [];
	for (var i = 0; i < array_length(keys); i++) {
		if (!server_player_state_value(clients[? keys[i]], "match_finished_ack", false)) return;
	}
	new_match_requested = false;
	match_number++;
	restart_multiplayer_match();
}

function server_check_round_end() {
	if (!instance_exists(oNetworkManager) || !oNetworkManager.is_server || oNetworkManager.round_resolved) return false;
	if (instance_exists(oDraw) && oDraw.bomb_detonation_pending) return false;

	var police_alive = server_living_player_count(TEAM.POLICE);
	var terrorists_alive = server_living_player_count(TEAM.TERRORIST);
	if (server_team_player_count(TEAM.POLICE) == 0 || server_team_player_count(TEAM.TERRORIST) == 0) return false;
	var winning_team = -1;

	if (police_alive <= 0 && terrorists_alive > 0) {
		winning_team = TEAM.TERRORIST;
	}
	if (terrorists_alive <= 0 && police_alive > 0 && !global.bomb_planted) {
		winning_team = TEAM.POLICE;
	}

	if (winning_team != -1) {
		global.bomb_planted = false;
		global.bomb_timer = 0;
		global.bomb_planter_pid = -1;
		with (oBomb) instance_destroy();

		if (instance_exists(oDraw)) {
			oDraw.bomb_detonation_pending = false;
			oDraw.round_end_timer = -1;
		}

		return round_end(winning_team == TEAM.POLICE ? "Win" : "Loss", winning_team);
	}

	return false;
}

function server_try_unlock_round(start_next_round = false) {
	if (!instance_exists(oNetworkManager) || !oNetworkManager.is_server || !oNetworkManager.round_resolved) return;
	if (max(oNetworkManager.team_round_wins[TEAM.POLICE], oNetworkManager.team_round_wins[TEAM.TERRORIST]) >= (MAX_ROUNDS / 2 + 1)) return;
	// Kolo muze spustit jen server po vyprseni odpocitavani.
	if (!start_next_round || oNetworkManager.next_round_at < 0 || current_time < oNetworkManager.next_round_at) return;
	oNetworkManager.round_resolved = false;
	oNetworkManager.next_round_at = -1;
	oNetworkManager.team_bomb_bought = false;
	var score_ids = ds_map_keys_to_array(oNetworkManager.player_stats);
	if (!is_array(score_ids)) score_ids = [];
	for (var score_index = 0; score_index < array_length(score_ids); score_index++) {
		var score_data = oNetworkManager.player_stats[? score_ids[score_index]];
		for (var limit_index = 0; limit_index < 7; limit_index++) ds_map_set(score_data, "round_buy_" + string(limit_index), 0);
	}
	oNetworkManager.round_reset_sequence = oNetworkManager.send_sequence;
	instance_activate_object(oItems);
	oNetworkManager.clear_round_items = true;
	server_reset_destructibles();
	server_reset_bots();
        server_reset_tanks();
	// Pozice a animace se obnovi vsem, zbrane ztraci pouze mrtvi.
	with (oPlayer) {
		if (stats.Team == TEAM.NONE) continue;
		var player_died = stats.Health_points <= 0 || death_handled || death_from_server;
		server_release_machine_gun(network_id);
		if (player_died) clear_round_player_weapons(id);
		var spawn_pos = server_choose_player_spawn(respawn_x, respawn_y, stats.Team);
		client_apply_player_respawn(network_id, 100, spawn_pos[0], spawn_pos[1]);
		XSpeed = 0; YSpeed = 0; Moving = false;
		RelativeSpeedX = 0; RelativeSpeedY = 0;
		player_can_shoot = true;
		var player_data = server_get_player_state(network_id);
		var carried_items = ds_map_find_value(player_data, "inventory_items");
		if (player_died && is_array(carried_items)) {
			for (var carried_index = array_length(carried_items) - 1; carried_index >= 0; carried_index--) {
				if (global.ItemIndex[# carried_items[carried_index][1], ITEMSTATS.Type] == "Weapon") array_delete(carried_items, carried_index, 1);
			}
		}
		ds_map_set(player_data, "hp", stats.Health_points);
		ds_map_set(player_data, "max_hp", stats.Max_health_points);
		ds_map_set(player_data, "hp_regen_at", current_time + 500);
		ds_map_set(player_data, "adrenaline_until", 0);
		ds_map_set(player_data, "steroids_until", 0);
		ds_map_set(player_data, "state", 0);
		ds_map_set(player_data, "moving_state", moving_state);
		ds_map_set(player_data, "defusing_time", 0);
		ds_map_set(player_data, "defusing_max", DEFUSE_TIME);
		ds_map_set(player_data, "defusing_target", DEFUSE_TARGET.NONE);
		if (player_died) {
			var weapon_keys = ["weapon_id", "weapon_scope", "weapon_barrel", "weapon_grip", "weapon_suppressor", "weapon_ammo", "weapon_clip_ammo"];
			for (var key_index = 0; key_index < array_length(weapon_keys); key_index++) ds_map_set(player_data, weapon_keys[key_index], 0);
			var slot_prefixes = ["primary", "secondary"];
			var slot_keys = ["id", "scope", "barrel", "grip", "suppressor", "ammo", "clip_ammo", "durability", "amount"];
			for (var slot_index = 0; slot_index < 2; slot_index++) {
				for (var key_index = 0; key_index < array_length(slot_keys); key_index++) ds_map_set(player_data, slot_prefixes[slot_index] + "_" + slot_keys[key_index], 0);
			}
			ds_map_set(player_data, "active_weapon_slot", OtherSlot.Primary);
		}
		ds_map_set(player_data, "weapon_reloading", false);
		ds_map_set(player_data, "weapon_reload_until", -1);
		ds_map_delete(player_data, "taken_bot");
		ds_map_set(player_data, "x", x);
		ds_map_set(player_data, "y", y);
		if (!is_local) ds_map_set(player_data, "pending_spawn", spawn_pos);
		player_respawn_broadcast(network_id, stats.Health_points, x, y);
	}
	if (instance_exists(global.local_player) && global.local_player.stats.Team != TEAM.NONE) {
		oDraw.RespawnMenu = false;
		oDraw.spectating = false;
		oDraw.spectate_target = noone;
		with (objUIBlack) zui_destroy();
		with (objUIWindow) zui_destroy();
	}
	if (instance_exists(oDraw)) oDraw.buy_time = BUY_TIME;
	if (instance_exists(global.local_player) && global.local_player.stats.Team == TEAM.NONE) {
		oDraw.RespawnMenu = false;
		oDraw.team_menu_return_respawn = false;
		with (oRoundEndMenu) zui_destroy();
		with (oDamageTable) zui_destroy();
		if (!instance_exists(objUIWindow)) with (objUIBlack) zui_destroy();
	}
	oNetworkManager.weapon_sync = true;
	if (instance_exists(oDraw)) {
		oDraw.bomb_detonation_pending = false;
		oDraw.round_end_timer = -1;
	}
	send_stats_broadcast();
}

function server_round_end_broadcast(winning_team) {
	with (oNetworkManager) {
		if (!is_server) return;

		buffer_seek(send_buffer, buffer_seek_start, 0);
		buffer_write(send_buffer, buffer_u8, PACKET.ROUND_END);
		buffer_write(send_buffer, buffer_u32, send_sequence++);
		buffer_write(send_buffer, buffer_u8, winning_team);
		buffer_write(send_buffer, buffer_u8, team_round_wins[TEAM.POLICE]);
		buffer_write(send_buffer, buffer_u8, team_round_wins[TEAM.TERRORIST]);
		buffer_write(send_buffer, buffer_u16, next_round_at < 0 ? 0 : clamp(ceil(next_round_at - current_time), 0, 10000));

		var socket_key = ds_map_find_first(clients);
		for (var client_index = 0; client_index < ds_map_size(clients); client_index++) {
			sent_server_udp(server_socket, socket_key, send_buffer);
			socket_key = ds_map_find_next(clients, socket_key);
		}
	}
}

#endregion

#region Tymy a spawn hracu

function server_choose_player_spawn(fallback_x, fallback_y, team = TEAM.NONE) {
	var room_margin = 64;
	if (room_width <= room_margin * 2 || room_height <= room_margin * 2) return [fallback_x, fallback_y];

	var spawn_areas = [];
	if (!global.random_spawn) {
		if (team != TEAM.POLICE && team != TEAM.TERRORIST) return [fallback_x, fallback_y];
		var spawn_stat = team == TEAM.POLICE ? MAP_STAT.police_spawn : MAP_STAT.terrorist_spawn;
		var area_map = global.MapProperties[# global.MapID, spawn_stat];
		var area_names = ds_map_keys_to_array(area_map);
		if (!is_array(area_names)) area_names = [];
		for (var i = 0; i < array_length(area_names); i++) array_push(spawn_areas, area_map[? area_names[i]]);
		if (array_length(spawn_areas) == 0) return [fallback_x, fallback_y];
	}

	// Kontrolujeme i prekazky mimo kameru hosta.
	instance_activate_object(oParentTile);
	var states = oNetworkManager.player_states;
	var player_ids = ds_map_keys_to_array(states);
	if (!is_array(player_ids)) player_ids = [];
	var free_position = undefined;
	repeat (64) {
		var spawn_x = irandom_range(room_margin, room_width - room_margin);
		var spawn_y = irandom_range(room_margin, room_height - room_margin);
		if (!global.random_spawn) {
			var area = spawn_areas[irandom(array_length(spawn_areas) - 1)];
			var area_left = max(room_margin, ceil(area[0]));
			var area_top = max(room_margin, ceil(area[1]));
			var area_right = min(room_width - room_margin, floor(area[2]));
			var area_bottom = min(room_height - room_margin, floor(area[3]));
			if (area_left > area_right || area_top > area_bottom) continue;
			spawn_x = irandom_range(area_left, area_right);
			spawn_y = irandom_range(area_top, area_bottom);
		}
		if (collision_circle(spawn_x, spawn_y, 48, oParentTile, false, false) != noone) continue;
		free_position = [spawn_x, spawn_y];
		if (collision_circle(spawn_x, spawn_y, 64, oParentLivingObject, false, false) != noone) continue;

		// Server může mít pozici přidělenou už před vytvořením vzdálené instance.
		var occupied = false;
		for (var player_index = 0; player_index < array_length(player_ids); player_index++) {
			var player_data = states[? player_ids[player_index]];
			var player_x = player_data[? "x"];
			var player_y = player_data[? "y"];
			if (!is_undefined(player_x) && !is_undefined(player_y)
			&& point_distance(spawn_x, spawn_y, player_x, player_y) < 64) {
				occupied = true;
				break;
			}
		}
		if (!occupied) return [spawn_x, spawn_y];
	}

	return is_undefined(free_position) ? [fallback_x, fallback_y] : free_position;
}

function server_set_player_team(pid, selected_team) {
	with (oNetworkManager) {
		if (!is_server || (selected_team != TEAM.POLICE && selected_team != TEAM.TERRORIST)) return false;
		var player = find_instance_by_network_id(oPlayer, pid);
		if (!instance_exists(player)) return false;
		var player_data = server_get_player_state(pid);
		var current_team = server_player_state_value(pid, "Team", TEAM.NONE);
		if (current_team == selected_team) return true;
		if (!multiplayer_team_has_room(selected_team, pid)) return false;
		server_record_rating_actor(pid, true);
		ds_map_set(player_data, "Team", selected_team);
		player.stats.Team = selected_team;
		server_record_rating_actor(pid);
		if (player.stats.Health_points > 0) {
			server_release_machine_gun(pid);
			var spawn_pos = server_choose_player_spawn(player.respawn_x, player.respawn_y, selected_team);
			player.x = spawn_pos[0];
			player.y = spawn_pos[1];
			player.target_x = player.x;
			player.target_y = player.y;
			ds_map_set(player_data, "x", player.x);
			ds_map_set(player_data, "y", player.y);
			if (pid != my_pid) ds_map_set(player_data, "pending_spawn", spawn_pos);
			player_respawn_broadcast(pid, player.stats.Health_points, player.x, player.y);
		}
		if (pid == my_pid) {
			global.player_stats.Player_team = selected_team;
			global.game_struct.Rounds_win = team_round_wins[selected_team];
			global.game_struct.Rounds_lost = team_round_wins[selected_team == TEAM.POLICE ? TEAM.TERRORIST : TEAM.POLICE];
		}
		server_fill_bot_teams();
		server_try_unlock_round();
		// Změna týmu může vytvořit tým složený jen z mrtvých hráčů.
		server_check_round_end();
		return true;
	}
}

function handle_team_select_server(socket_key) {
	with (oNetworkManager) {
		if (buffer_get_size(receive_buffer) - buffer_tell(receive_buffer) < 1) return;
		var selected_team = buffer_read(receive_buffer, buffer_u8);
		if (!ds_map_exists(clients, socket_key)) return;
		var approved = server_set_player_team(ds_map_find_value(clients, socket_key), selected_team);
		// Odpověď odblokuje menu, pokud poslední místo mezitím obsadil jiný hráč.
		buffer_seek(send_buffer, buffer_seek_start, 0);
		buffer_write(send_buffer, buffer_u8, PACKET.TEAM_SELECT);
		buffer_write(send_buffer, buffer_u32, send_sequence++);
		buffer_write(send_buffer, buffer_u8, selected_team);
		buffer_write(send_buffer, buffer_bool, approved);
		sent_server_udp(server_socket, socket_key, send_buffer);
	}
}

function player_respawn_broadcast(player_pid, hp, respawn_pos_x, respawn_pos_y) {
        with (oNetworkManager) {
                buffer_seek(send_buffer, buffer_seek_start, 0);
                buffer_write(send_buffer, buffer_u8, PACKET.PLAYER_RESPAWN);
                buffer_write(send_buffer, buffer_u32, send_sequence++);
                buffer_write(send_buffer, buffer_u8, player_pid);
				buffer_write(send_buffer, buffer_f16, hp);
				buffer_write(send_buffer, buffer_f16, respawn_pos_x);
				buffer_write(send_buffer, buffer_f16, respawn_pos_y);
				var respawning_player = find_network_actor(player_pid);
				buffer_write(send_buffer, buffer_f16, instance_exists(respawning_player) ? respawning_player.stats.Max_health_points : 100);

                var socket_key = ds_map_find_first(clients);
                for (var i = 0; i < ds_map_size(clients); i++) {
                        sent_server_udp(server_socket, socket_key, send_buffer);
                        socket_key = ds_map_find_next(clients, socket_key);
                }
        }
}

function process_server_respawn(){
	if (!instance_exists(global.local_player) || global.local_player.stats.Team == TEAM.NONE) return;
	server_try_unlock_round(true);
}

function handle_player_respawn_server(socket_key) {
	with (oNetworkManager) {
		if (!ds_map_exists(clients, socket_key)) return;
		// Po hlavičce musí zbývat PID a počet dokončených kol (2x u8).
		if (buffer_get_size(receive_buffer) - buffer_tell(receive_buffer) < 2) {
			show_debug_message("Ignored incomplete PLAYER_RESPAWN: expected PID and completed_rounds. Update both host and client builds.");
			return;
		}
		var pid_claim = buffer_read(receive_buffer, buffer_u8);
		var completed_rounds = buffer_read(receive_buffer, buffer_u8);
		var requesting_pid = clients[? socket_key];
		if (pid_claim != requesting_pid || server_player_state_value(requesting_pid, "Team", TEAM.NONE) == TEAM.NONE) return;
		// Opožděné potvrzení předchozího kola už nesmí spustit další kolo.
		if (completed_rounds != team_round_wins[TEAM.POLICE] + team_round_wins[TEAM.TERRORIST]) return;
		server_try_unlock_round(true);
	}
}

function server_team_player_count(team) {
	var player_count = 0;
	for (var player_index = 0; player_index < instance_number(oParentLivingObject); player_index++) {
		var player = instance_find(oParentLivingObject, player_index);
		if (instance_exists(player) && (player.object_index == oPlayer || player.object_index == oBot) && player.stats.Team == team) player_count++;
	}
	return player_count;
}

#endregion

#region Stav sveta, hracu a heartbeat

function server_player_display_name(pid) {
	var actor_stats = network_actor_stats(pid);
	if (!is_undefined(actor_stats)) {
		return actor_stats.Name;
	}

	return "Player " + string(pid);
}

function handle_ping_server(sender_ip, sender_port) {
    with (oNetworkManager) {
        var ping_type = buffer_read(receive_buffer, buffer_u8); // 0=request, 1=response
        var client_timestamp = buffer_read(receive_buffer, buffer_u32);

        if (ping_type == 0) {
            buffer_seek(send_buffer, buffer_seek_start, 0);
            buffer_write(send_buffer, buffer_u8, PACKET.PING);
            buffer_write(send_buffer, buffer_u32, send_sequence++);
            buffer_write(send_buffer, buffer_u8, 1); // response
            buffer_write(send_buffer, buffer_u32, client_timestamp);

            network_send_udp(server_socket, sender_ip, sender_port, send_buffer, buffer_tell(send_buffer));
        }
    }
}

function server_get_player_state(pid) {
    with (oNetworkManager) {
        var player_data = ds_map_find_value(player_states, pid);
        if (is_undefined(player_data)) {
            player_data = ds_map_create();
            ds_map_add(player_states, pid, player_data);
        }
        return player_data;
    }
}

function handle_tick_update_server(socket_id) {
    with (oNetworkManager) {
        if (!ds_map_exists(clients, socket_id)) return;
        
        var pid = ds_map_find_value(clients, socket_id);
        var x_pos = buffer_read(receive_buffer, buffer_f16);
        var y_pos = buffer_read(receive_buffer, buffer_f16);
        var direction_facing = buffer_read(receive_buffer, buffer_f16);
		var aim_dx = buffer_read(receive_buffer, buffer_f16);
		var aim_dy = buffer_read(receive_buffer, buffer_f16);
        var state = buffer_read(receive_buffer, buffer_u16);
		var moving_state_id = buffer_read(receive_buffer, buffer_u8);
		var team_id = buffer_read(receive_buffer, buffer_u8);
		var client_hp = buffer_read(receive_buffer, buffer_f16);
		var client_has_defuse_kit = buffer_read(receive_buffer, buffer_bool);
		var client_defusing_target = buffer_read(receive_buffer, buffer_u8);
		client_defusing_target = clamp(client_defusing_target, DEFUSE_TARGET.NONE, DEFUSE_TARGET.HOSTAGE);
		moving_state_id = clamp(moving_state_id, STATES_PLAYER.none_state, STATES_PLAYER.mortar_state);
		// Tým v klientském ticku je jen historické pole paketu. Rozhoduje server.
        
        
        // Store player position
        var player_data = ds_map_find_value(player_states, pid);
        if (is_undefined(player_data)) {
            player_data = ds_map_create();
            ds_map_add(player_states, pid, player_data);
        }
		team_id = ds_map_find_value(player_data, "Team");
		if (is_undefined(team_id)) team_id = TEAM.NONE;
		state &= ~PLAYER_FLAGS.GODMODE;
		if (ds_map_find_value(player_data, "godmode") == true) state |= PLAYER_FLAGS.GODMODE;
		var server_hp = ds_map_find_value(player_data, "hp");
		if (is_undefined(server_hp)) {
			server_hp = 100;
			ds_map_set(player_data, "hp", server_hp);
		}
        
		var previous_defusing_target = ds_map_find_value(player_data, "defusing_target");
		if (!is_undefined(previous_defusing_target) && previous_defusing_target != client_defusing_target) {
			ds_map_set(player_data, "defusing_time", 0);
		}

		var mounted_gun = find_machine_gun_by_pid(pid);
		if (instance_exists(mounted_gun)) {
			var mount_pos = local_to_world(0, 96, mounted_gun.image_angle, mounted_gun);
			x_pos = mount_pos[0];
			y_pos = mount_pos[1];
			moving_state_id = STATES_PLAYER.machine_gun_state;
		} else if (moving_state_id == STATES_PLAYER.machine_gun_state) {
			moving_state_id = STATES_PLAYER.none_state;
		}

		if (round_resolved) {
			x_pos = player_data[? "x"];
			y_pos = player_data[? "y"];
			state &= ~PLAYER_FLAGS.MOVING;
		}
		var pending_spawn = player_data[? "pending_spawn"];
		if (is_array(pending_spawn)) {
			if (point_distance(x_pos, y_pos, pending_spawn[0], pending_spawn[1]) <= 64) {
				ds_map_delete(player_data, "pending_spawn");
			} else {
				x_pos = pending_spawn[0];
				y_pos = pending_spawn[1];
				player_respawn_broadcast(pid, server_hp, x_pos, y_pos);
			}
		}
		ds_map_set(player_data, "x", x_pos);
        ds_map_set(player_data, "y", y_pos);
        ds_map_set(player_data, "dir", direction_facing);
		ds_map_set(player_data, "aim_dx", aim_dx);
		ds_map_set(player_data, "aim_dy", aim_dy);
        ds_map_set(player_data, "state", state);
		ds_map_set(player_data, "moving_state", moving_state_id);
		ds_map_set(player_data, "Team", team_id);
		ds_map_set(player_data, "defuse_has_kit", client_has_defuse_kit);
		ds_map_set(player_data, "defusing_target", client_defusing_target);
		ds_map_set(player_data, "timestamp", current_time);
        server_update_reload_state(pid, state);
		state = ds_map_find_value(player_data, "state");

        var p = find_instance_by_network_id(oPlayer, pid);
        if (p == noone) {
            p = create_remote_player(pid, x_pos, y_pos);
        }
        if (instance_exists(p)) {
            with (p) {
                target_x = x_pos;
                target_y = y_pos;
                target_direction = direction_facing;
				network_aim_dx = aim_dx;
				network_aim_dy = aim_dy;
                network_bit_state = state;
				network_moving_state = moving_state_id;
				network_throw_grenade = (state & PLAYER_FLAGS.THROWING_GRENADE) != 0;
				planting = (state & PLAYER_FLAGS.PLANTING) != 0;
				moving_state = moving_state_id;
				stats.Team = team_id;
				stats.Health_points = server_hp;
            }
        }
    }	
}

function send_object_pos_sync_broadcast() {
    with (oNetworkManager) {
        var count = ds_list_size(item_pos_buffer);        
        buffer_seek(send_buffer, buffer_seek_start, 0);
        buffer_write(send_buffer, buffer_u8, PACKET.OBJECT_POS_SYNC);
        buffer_write(send_buffer, buffer_u32, send_sequence++);
        buffer_write(send_buffer, buffer_u16, count);

        for (var i = 0; i < count; i++) {
            var inst = item_pos_buffer[| i];

			if (instance_exists(inst) && inst.network_id >= 0 && ds_map_exists(item_registry, inst.network_id)) {
				var data = ds_map_find_value(item_registry, inst.network_id);
				ds_map_set(data, "x", inst.x);
				ds_map_set(data, "y", inst.y);
				ds_map_set(data, "image_index", inst.image_index);
				ds_map_set(data, "scope", inst.scope_attachment);
				ds_map_set(data, "barrel", inst.barrel_attachment);
				ds_map_set(data, "grip", inst.grip_attachment);
				ds_map_set(data, "suppressor", inst.suppressor_attachment);
				ds_map_set(data, "clip_ammo", inst.ClipAmmo);
				ds_map_set(data, "ammo", inst.Ammo);
				ds_map_set(data, "durability", inst.Durability);
				ds_map_set(data, "amount", inst.Amount);
			}

            buffer_write(send_buffer, buffer_u16, inst.network_id);
            buffer_write(send_buffer, buffer_f16, inst.x);
            buffer_write(send_buffer, buffer_f16, inst.y);
        }

        var key = ds_map_find_first(clients);
        for (var i = 0; i < ds_map_size(clients); i++) {
            sent_server_udp(server_socket, key, send_buffer);
            key = ds_map_find_next(clients, key);
        }
    }
}

function send_weather_broadcast() {
    with (oNetworkManager) {
        buffer_seek(send_buffer, buffer_seek_start, 0);
        buffer_write(send_buffer, buffer_u8, PACKET.WEATHER_SYNC);
        buffer_write(send_buffer, buffer_u32, send_sequence++);
        buffer_write(send_buffer, buffer_u8, global.Weather);
        
        // Broadcast to all clients
        var socket_key = ds_map_find_first(clients);
        for (var i = 0; i < ds_map_size(clients); i++) {
            sent_server_udp(server_socket, socket_key, send_buffer);
            socket_key = ds_map_find_next(clients, socket_key);
        }
    }
}

function send_tick_broadcast() {
    with (oNetworkManager) {
        buffer_seek(send_buffer, buffer_seek_start, 0);
        buffer_write(send_buffer, buffer_u8, PACKET.TICK_UPDATE);
        buffer_write(send_buffer, buffer_u32, send_sequence++);
        
        // Write number of players
        var player_count = ds_map_size(player_states);
        buffer_write(send_buffer, buffer_u8, player_count);
        
        // Write each player's data
        var key = ds_map_find_first(player_states);
        for (var i = 0; i < player_count; i++) {
            var pid = key;
            var player_data = ds_map_find_value(player_states, pid);
            var x_pos = ds_map_find_value(player_data, "x");
            var y_pos = ds_map_find_value(player_data, "y");
            var dir = ds_map_find_value(player_data, "dir");
            var state = ds_map_find_value(player_data, "state");
			var moving_state_id = ds_map_find_value(player_data, "moving_state");
			var team_id = ds_map_find_value(player_data, "Team");
			var hp = ds_map_find_value(player_data, "hp");
			var defusing_time = ds_map_find_value(player_data, "defusing_time");
			var defusing_max = ds_map_find_value(player_data, "defusing_max");

            if (is_undefined(x_pos)) x_pos = 200;
            if (is_undefined(y_pos)) y_pos = 200;
            if (is_undefined(dir)) dir = 0;
            if (is_undefined(state)) state = 0;
            if (is_undefined(moving_state_id)) moving_state_id = STATES_PLAYER.none_state;
			if (is_undefined(team_id)) team_id = TEAM.NONE;
			if (is_undefined(hp)) hp = 100;
			if (is_undefined(defusing_time)) defusing_time = 0;
			if (is_undefined(defusing_max)) defusing_max = DEFUSE_TIME;
            
            buffer_write(send_buffer, buffer_u8, pid);
            buffer_write(send_buffer, buffer_f16, x_pos);
            buffer_write(send_buffer, buffer_f16, y_pos);
            buffer_write(send_buffer, buffer_f16, dir);
			buffer_write(send_buffer, buffer_f16, server_player_state_value(pid, "aim_dx", 0));
			buffer_write(send_buffer, buffer_f16, server_player_state_value(pid, "aim_dy", 0));
			buffer_write(send_buffer, buffer_u16, state);
            buffer_write(send_buffer, buffer_u8, moving_state_id);
			buffer_write(send_buffer, buffer_u8, team_id);
			buffer_write(send_buffer, buffer_f16, hp);
			buffer_write(send_buffer, buffer_f16, defusing_time);
			buffer_write(send_buffer, buffer_f16, defusing_max);
			key = ds_map_find_next(player_states, key);
        }
		
        buffer_write(send_buffer, buffer_u8, oLightRenderer.tickCounter);
        buffer_write(send_buffer, buffer_u8, oLightRenderer.CurrentHour);
        buffer_write(send_buffer, buffer_u8, oLightRenderer.CurrentMinute);
        buffer_write(send_buffer, buffer_bool, global.bomb_planted);
        buffer_write(send_buffer, buffer_u32, max(0, global.bomb_timer));
        buffer_write(send_buffer, buffer_s16, global.bomb_planter_pid);
        var planted_bomb = instance_find(oBomb, 0);
        buffer_write(send_buffer, buffer_f16, instance_exists(planted_bomb) ? planted_bomb.x : 0);
        buffer_write(send_buffer, buffer_f16, instance_exists(planted_bomb) ? planted_bomb.y : 0);
        
        // Broadcast to all clients
        var socket_key = ds_map_find_first(clients);
        for (var i = 0; i < ds_map_size(clients); i++) {
            sent_server_udp(server_socket, socket_key, send_buffer)
            socket_key = ds_map_find_next(clients, socket_key);
        }
    }
}

function server_player_state_value(pid, key_name, default_value) {
	with (oNetworkManager) {
		var player_data = ds_map_find_value(player_states, pid);
		if (is_undefined(player_data)) {
			return default_value;
		}

		var value = ds_map_find_value(player_data, key_name);
		return is_undefined(value) ? default_value : value;
	}
}

function server_living_player_count(team) {
	var living_count = 0;
	var player_count = instance_number(oParentLivingObject);
	for (var player_index = 0; player_index < player_count; player_index++) {
		var player = instance_find(oParentLivingObject, player_index);
		if (instance_exists(player)
		&& (player.object_index == oPlayer || player.object_index == oBot)
		&& player.stats.Team == team
		&& player.stats.Health_points > 0) {
			living_count++;
		}
	}
	return living_count;
}

// Jedina autorita pro sebrani oItems. Stejne ID pickupu muze mit jen jednoho viteze.
function server_process_item_pickup(player_pid, net_id, spawn_sequence, request_id, returning) {
	with (oNetworkManager) {
		if (!is_server) return false;
		var player_data = server_get_player_state(player_pid);
		var previous_result = ds_map_find_value(player_data, "pickup_result");
		if (is_struct(previous_result) && previous_result.request_id == request_id) {
			if (returning && previous_result.approved) {
				previous_result.approved = false;
				previous_result.removed = true;
				if (!previous_result.dropped) {
					var carried_items = ds_map_find_value(player_data, "inventory_items");
					if (is_array(carried_items)) for (var carried_index = array_length(carried_items) - 1; carried_index >= 0; carried_index--) {
						if (array_length(carried_items[carried_index]) > 10 && carried_items[carried_index][10] == request_id) array_delete(carried_items, carried_index, 1);
					}
					var returned_item = previous_result.item;
					ItemDrop(returned_item[0], previous_result.pos_x, previous_result.pos_y, returned_item[1], returned_item[2], returned_item[3], returned_item[4], returned_item[5], returned_item[6], returned_item[7], returned_item[8], previous_result.drop_owner_pid);
				}
			}
			server_send_item_pickup_result(player_pid, previous_result);
			return previous_result.approved;
		}
		if (returning || (is_struct(previous_result) && request_id < previous_result.request_id)) return false;
		var inst = find_instance_by_network_id(oItems, net_id);
		var same_item = instance_exists(inst) && ds_map_exists(item_registry, net_id)
			&& inst.network_spawn_sequence == spawn_sequence && spawn_sequence >= round_reset_sequence;
		var result = {request_id: request_id, net_id: net_id, spawn_sequence: spawn_sequence,
			approved: false, removed: !same_item, dropped: false, pos_x: 0, pos_y: 0,
			drop_owner_pid: same_item ? inst.drop_owner_pid : 65535,
			item: array_create(9, 0)};
		ds_map_set(player_data, "pickup_result", result);
		var requester = find_network_actor(player_pid);
		if (same_item && instance_exists(requester) && requester.stats.Health_points > 0
		&& requester.stats.Team != TEAM.NONE && !round_resolved
		&& point_distance(requester.x, requester.y, inst.x, inst.y) <= max(128, requester.PickUpDistance + 48)
		&& (inst.image_index != ITEM.Bomb || requester.stats.Team == TEAM.TERRORIST)
		&& !item_loadout_full(inst.image_index, 1, player_pid)) {
			var pickup_amount = item_loadout_amount(inst.image_index, inst.Amount, player_pid);
			result.item = [inst.image_index, inst.Ammo, inst.ClipAmmo, inst.Durability, pickup_amount,
				inst.scope_attachment, inst.barrel_attachment, inst.grip_attachment, inst.suppressor_attachment];
			result.pos_x = inst.x; result.pos_y = inst.y;
			var item = result.item;
			result.approved = player_pid != my_pid || gain_item(item[0], item[4], item[1], item[2], item[3], item[5], item[6], item[7], item[8], false);
			if (result.approved) {
				result.removed = true;
				// Zbytek stacku zustane na miste. Pouzijeme stavajici create/delete synchronizaci.
				// Nove ID zaroven odmitne soubezne pozadavky na puvodni stack.
				var remaining_amount = inst.Amount - item[4];
				if (remaining_amount > 0) {
					var remainder = ItemDrop(item[0], inst.x, inst.y, item[1], item[2], item[3], remaining_amount,
						item[5], item[6], item[7], item[8], inst.drop_owner_pid);
					if (instance_exists(remainder)) {
						remainder.Visible = inst.Visible;
						remainder.image_angle = inst.image_angle;
					}
				}
				sync_object_destroy(inst);
				if (player_pid != my_pid) {
					var item_type = global.ItemIndex[# item[0], ITEMSTATS.Type];
					if (item_type == "Weapon" || item_type == "Armour" || item_type == "Helmet" || item_type == "Shield"
					|| item_type == "Grenade" || item_type == "Landmine" || item[0] == ITEM.Bomb || item[0] == ITEM.defuse_kit || item[0] == ITEM.HealingKit) {
						var carried_items = ds_map_find_value(player_data, "inventory_items");
						if (!is_array(carried_items)) carried_items = [];
						array_push(carried_items, [OtherSlot.Total + 1, item[0], item[1], item[2], item[3], item[4], item[5], item[6], item[7], item[8], request_id]);
						ds_map_set(player_data, "inventory_items", carried_items);
					}
				}
			}
		}
		server_send_item_pickup_result(player_pid, result);
		return result.approved;
	}
}

function server_send_item_pickup_result(player_pid, result) {
	with (oNetworkManager) {
		if (!is_server || player_pid == my_pid) return;
		buffer_seek(send_buffer, buffer_seek_start, 0);
		buffer_write(send_buffer, buffer_u8, PACKET.OBJECT_SYNC);
		buffer_write(send_buffer, buffer_u32, send_sequence++);
		buffer_write(send_buffer, buffer_u8, 4); // Potvrzeni nebo zamitnuti pickupu.
		buffer_write(send_buffer, buffer_u32, round_reset_sequence);
		buffer_write(send_buffer, buffer_u32, result.request_id);
		buffer_write(send_buffer, buffer_u16, result.net_id);
		buffer_write(send_buffer, buffer_u32, result.spawn_sequence);
		buffer_write(send_buffer, buffer_bool, result.approved);
		buffer_write(send_buffer, buffer_bool, result.removed);
		buffer_write(send_buffer, buffer_u16, result.item[0]);
		buffer_write(send_buffer, buffer_s16, result.item[1]);
		buffer_write(send_buffer, buffer_s16, result.item[2]);
		buffer_write(send_buffer, buffer_f16, result.item[3]);
		buffer_write(send_buffer, buffer_u16, result.item[4]);
		for (var attachment_index = 5; attachment_index < 9; attachment_index++) buffer_write(send_buffer, buffer_u8, result.item[attachment_index]);
		var socket_keys = ds_map_keys_to_array(clients);
		if (!is_array(socket_keys)) socket_keys = [];
		for (var socket_index = 0; socket_index < array_length(socket_keys); socket_index++) {
			if (clients[? socket_keys[socket_index]] == player_pid) sent_server_udp(server_socket, socket_keys[socket_index], send_buffer);
		}
	}
}

function handle_object_sync_server(socket_id) {
    with (oNetworkManager) {
        if (!ds_map_exists(clients, socket_id)) return;

        var action = buffer_read(receive_buffer, buffer_u8);
        if (buffer_read(receive_buffer, buffer_u32) != round_reset_sequence) return;

        switch (action) {
            case 0:
                var item_id = buffer_read(receive_buffer, buffer_u8);
				var o_index = buffer_read(receive_buffer, buffer_u16);
                var x_pos   = buffer_read(receive_buffer, buffer_f16);
                var y_pos   = buffer_read(receive_buffer, buffer_f16);
                var scope   = buffer_read(receive_buffer, buffer_u8);
                var barrel  = buffer_read(receive_buffer, buffer_u8);
                var grip    = buffer_read(receive_buffer, buffer_u8);
                var suppressor = buffer_read(receive_buffer, buffer_u8);
                var clip_ammo  = buffer_read(receive_buffer, buffer_s16);
                var ammo    = buffer_read(receive_buffer, buffer_s16);
                var durability = buffer_read(receive_buffer, buffer_f16);
				var amount  = buffer_read(receive_buffer, buffer_u16);

				if (o_index != oItems) return;
				if (item_id <= ITEM.None || item_id >= ITEM.Total) return;
				if (amount <= 0) return;

				var requester_pid = ds_map_find_value(clients, socket_id);
				var requester = find_instance_by_network_id(oPlayer, requester_pid);
				if (!instance_exists(requester)) return;

				if (point_distance(requester.x, requester.y, x_pos, y_pos) > 128) {
					x_pos = requester.x;
					y_pos = requester.y;
				}

                var create_data = {
                    img_index: item_id,
                    amount: amount,
                    scope: scope,
                    barrel: barrel,
                    grip: grip,
                    suppressor: suppressor,
                    clip_ammo: clip_ammo,
                    ammo: ammo,
                    durability: durability,
					obj_index: o_index,
					drop_owner_pid: requester_pid
                };

                sync_object_create(x_pos, y_pos, create_data);
            break;
            case 1: { // pickup request
				var net_id = buffer_read(receive_buffer, buffer_u16);
				buffer_read(receive_buffer, buffer_u16); // object type (oItems)
				var spawn_sequence = buffer_read(receive_buffer, buffer_u32);
				var request_id = buffer_read(receive_buffer, buffer_u32);
				var returning = buffer_read(receive_buffer, buffer_bool);
				server_process_item_pickup(clients[? socket_id], net_id, spawn_sequence, request_id, returning);
				break;
			}
        }
    }
}

function handle_init_sync_server(socket_id, packet_sequence) {
    with (oNetworkManager) {
		if (clear_round_items) return; // Zadost se zopakuje az po uklidu stareho kola.
		if (buffer_read(receive_buffer, buffer_u32) != match_number) return;
		var client_data = server_get_player_state(clients[? socket_id]);
		if (!ds_map_exists(client_data, "match_init_sequence")) client_data[? "match_init_sequence"] = packet_sequence;

		///Broadcast v step eventu oNetworkManagera pro rozeslání všech equipmentů a zbraní
		equipment_sync = true;
		weapon_sync = true;
		
        buffer_seek(send_buffer, buffer_seek_start, 0);
        buffer_write(send_buffer, buffer_u8, PACKET.INIT);
        buffer_write(send_buffer, buffer_u32, send_sequence++);
        var count = ds_map_size(item_registry);
		
		// Itemy
        buffer_write(send_buffer, buffer_u16, count);

        var key = ds_map_find_first(item_registry);
        for (var i = 0; i < count; i++) {
            var data = ds_map_find_value(item_registry, key);
            buffer_write(send_buffer, buffer_u16, key); // net_id
			buffer_write(send_buffer, buffer_u32, ds_map_find_value(data, "spawn_sequence"));
			buffer_write(send_buffer, buffer_u16, ds_map_find_value(data, "drop_owner_pid"));
            buffer_write(send_buffer, buffer_u16, ds_map_find_value(data, "obj_index"));
            buffer_write(send_buffer, buffer_f16, ds_map_find_value(data, "x"));
            buffer_write(send_buffer, buffer_f16, ds_map_find_value(data, "y"));
            buffer_write(send_buffer, buffer_u8,  ds_map_find_value(data, "image_index"));			
            buffer_write(send_buffer, buffer_u8, ds_map_find_value(data, "scope"));
            buffer_write(send_buffer, buffer_u8, ds_map_find_value(data, "barrel"));
            buffer_write(send_buffer, buffer_u8, ds_map_find_value(data, "grip"));
            buffer_write(send_buffer, buffer_u8,  ds_map_find_value(data, "suppressor"));
            buffer_write(send_buffer, buffer_s16, ds_map_find_value(data, "clip_ammo"));
            buffer_write(send_buffer, buffer_s16, ds_map_find_value(data, "ammo"));
            buffer_write(send_buffer, buffer_f16, ds_map_find_value(data, "durability"));
			buffer_write(send_buffer, buffer_u16, ds_map_find_value(data, "amount"));
            key = ds_map_find_next(item_registry, key);
        }
		
		// Počasí
		buffer_write(send_buffer, buffer_u8, global.Weather);
		

        // Birds
        var bird_count = ds_map_size(bird_registry);
        buffer_write(send_buffer, buffer_u8, bird_count);

        var bird_key = ds_map_find_first(bird_registry);
        for (var b = 0; b < bird_count; b++) {
            var bird_data = ds_map_find_value(bird_registry, bird_key);
            buffer_write(send_buffer, buffer_u8, bird_key);
			buffer_write(send_buffer, buffer_u8, bird_data[0]);
            buffer_write(send_buffer, buffer_f16, bird_data[1]);
            buffer_write(send_buffer, buffer_f16, bird_data[2]);
			buffer_write(send_buffer, buffer_f16, bird_data[3]);
			buffer_write(send_buffer, buffer_f16, bird_data[4]);
			buffer_write(send_buffer, buffer_s16, bird_data[5]);
            buffer_write(send_buffer, buffer_s16, bird_data[6]);
            buffer_write(send_buffer, buffer_f16, bird_data[7]);
            buffer_write(send_buffer, buffer_f16, bird_data[8]);
            bird_key = ds_map_find_next(bird_registry, bird_key);
        }

        var airplane_count = ds_map_size(airplane_registry);
        buffer_write(send_buffer, buffer_u8, airplane_count);

        var airplane_key = ds_map_find_first(airplane_registry);
        for (var a = 0; a < airplane_count; a++) {
            var airplane_data = ds_map_find_value(airplane_registry, airplane_key);
            server_write_airplane_state(send_buffer, airplane_key, airplane_data);
            airplane_key = ds_map_find_next(airplane_registry, airplane_key);
        }
		
		// Hráči
        var player_count = ds_map_size(player_states);
        buffer_write(send_buffer, buffer_u8, player_count);
        
        var p_key = ds_map_find_first(player_states);
        for (var i = 0; i < player_count; i++) {
            var pid = p_key;
            var player_data = ds_map_find_value(player_states, pid);

            // Read values with safe defaults
            var helmet_id  = ds_map_find_value(player_data, "helmet_id");
            var helmet_dur = ds_map_find_value(player_data, "helmet_dur");
            var armour_id  = ds_map_find_value(player_data, "armour_id");
            var armour_dur = ds_map_find_value(player_data, "armour_dur");
            var shield_id  = ds_map_find_value(player_data, "shield_id");
            var shield_dur = ds_map_find_value(player_data, "shield_dur");
            var weapon_id = ds_map_find_value(player_data, "weapon_id");
            var weapon_scope = ds_map_find_value(player_data, "weapon_scope");
            var weapon_barrel = ds_map_find_value(player_data, "weapon_barrel");
            var weapon_grip = ds_map_find_value(player_data, "weapon_grip");
			var weapon_suppressor = ds_map_find_value(player_data, "weapon_suppressor");
			var weapon_ammo = ds_map_find_value(player_data, "weapon_ammo");
			var weapon_clip_ammo = ds_map_find_value(player_data, "weapon_clip_ammo");
			var item_use_id = ds_map_find_value(player_data, "item_use_id");

            if (is_undefined(helmet_id))  helmet_id  = 0;
            if (is_undefined(helmet_dur)) helmet_dur = 0;
            if (is_undefined(armour_id))  armour_id  = 0;
            if (is_undefined(armour_dur)) armour_dur = 0;
            if (is_undefined(shield_id))  shield_id  = 0;
            if (is_undefined(shield_dur)) shield_dur = 0;
            if (is_undefined(weapon_id)) weapon_id = ITEM.None;
            if (is_undefined(weapon_scope)) weapon_scope = ITEM.None;
            if (is_undefined(weapon_barrel)) weapon_barrel = ITEM.None;
            if (is_undefined(weapon_grip)) weapon_grip = ITEM.None;
			if (is_undefined(weapon_suppressor)) weapon_suppressor = ITEM.None;
			if (is_undefined(weapon_ammo)) weapon_ammo = 0;
			if (is_undefined(weapon_clip_ammo)) weapon_clip_ammo = 0;
			if (is_undefined(item_use_id)) item_use_id = ITEM.None;

            buffer_write(send_buffer, buffer_u8, pid);
            buffer_write(send_buffer, buffer_u8, helmet_id);
            buffer_write(send_buffer, buffer_f16, helmet_dur);
            buffer_write(send_buffer, buffer_u8, armour_id);
            buffer_write(send_buffer, buffer_f16, armour_dur);
            buffer_write(send_buffer, buffer_u8, shield_id);
            buffer_write(send_buffer, buffer_f16, shield_dur);
            buffer_write(send_buffer, buffer_u16, weapon_id);
            buffer_write(send_buffer, buffer_u8, weapon_scope);
            buffer_write(send_buffer, buffer_u8, weapon_barrel);
            buffer_write(send_buffer, buffer_u8, weapon_grip);
			buffer_write(send_buffer, buffer_u8, weapon_suppressor);
			buffer_write(send_buffer, buffer_u16, weapon_ammo);
			buffer_write(send_buffer, buffer_u16, weapon_clip_ammo);
			buffer_write(send_buffer, buffer_u16, item_use_id);
			var reload_count = ds_map_find_value(player_data, "reload_effect_count");
			buffer_write(send_buffer, buffer_u32, is_undefined(reload_count) ? 0 : reload_count);

			p_key = ds_map_find_next(player_states, p_key);
        }

        sent_server_udp(server_socket, socket_id, send_buffer);
		server_send_ratings(socket_id);
		server_send_match_state(socket_id);
		server_send_destructible_snapshots(socket_id);
		server_sync_tanks(socket_id);
		server_send_machine_gun_snapshots(socket_id);
		server_send_laser_snapshots(socket_id);
		server_send_bot_snapshots(socket_id);
		server_send_grenade_snapshots(socket_id);
		server_send_interest_hostages(socket_id);
    }
}

#endregion

#region Statistiky a penize

function send_stats_broadcast(){
	with(oNetworkManager){
		if(!is_server) return;
		apply_multiplayer_statistics(player_stats[? my_pid]);
		if(ds_map_size(clients) <= 0) return;

		buffer_seek(send_buffer, buffer_seek_start, 0);
		buffer_write(send_buffer, buffer_u8, PACKET.STATS_SYNC);
		buffer_write(send_buffer, buffer_u32, send_sequence++);
		var player_count = ds_map_size(player_states);
		buffer_write(send_buffer, buffer_u8, player_count);

		var pid = ds_map_find_first(player_states);
		for(var player_index = 0; player_index < player_count; player_index++){
			var stats = ds_map_find_value(player_stats, pid);
			buffer_write(send_buffer, buffer_u8, pid);
			buffer_write(send_buffer, buffer_u16, server_player_stat_value(stats, "Kills"));
			buffer_write(send_buffer, buffer_u16, server_player_stat_value(stats, "Assists"));
			buffer_write(send_buffer, buffer_u16, server_player_stat_value(stats, "Deaths"));
			buffer_write(send_buffer, buffer_s32, server_player_stat_value(stats, "Money"));
			buffer_write(send_buffer, buffer_f32, !is_undefined(stats) && ds_map_exists(stats, "InaccuracyModifier") ? ds_map_find_value(stats, "InaccuracyModifier") : 1);
			buffer_write(send_buffer, buffer_u32, server_player_stat_value(stats, "Headshots"));
			buffer_write(send_buffer, buffer_u32, server_player_stat_value(stats, "Headshot_hits"));
			buffer_write(send_buffer, buffer_u32, server_player_stat_value(stats, "Hit_shots"));
			buffer_write(send_buffer, buffer_u32, server_player_stat_value(stats, "Hostage_penalty"));
			buffer_write(send_buffer, buffer_u32, server_player_stat_value(stats, "Kill_reward"));
			buffer_write(send_buffer, buffer_u32, server_player_stat_value(stats, "Round_reward"));
			for (var career_index = 0; career_index < 15; career_index++) buffer_write(send_buffer, buffer_u32, server_player_stat_value(stats, career_stat_keys[career_index]));
			for (var limit_index = 0; limit_index < 7; limit_index++) buffer_write(send_buffer, buffer_u8, server_player_stat_value(stats, "round_buy_" + string(limit_index)));
			buffer_write(send_buffer, buffer_bool, team_bomb_bought);
			pid = ds_map_find_next(player_states, pid);
		}

		var socket_key = ds_map_find_first(clients);
		for(var client_index = 0; client_index < ds_map_size(clients); client_index++){
			sent_server_udp(server_socket, socket_key, send_buffer);
			socket_key = ds_map_find_next(clients, socket_key);
		}
	}
}

#endregion

#region Predmety, nakupy a vybaveni

function handle_item_use_update_server(socket_key) {
	with (oNetworkManager) {
		if (!ds_map_exists(clients, socket_key)) return;

		var pid = ds_map_find_value(clients, socket_key);
		var item_use_id = buffer_read(receive_buffer, buffer_u16);
		if (item_use_id < ITEM.None || item_use_id >= ITEM.Total) {
			item_use_id = ITEM.None;
		}

		var player_data = ds_map_find_value(player_states, pid);
		if (is_undefined(player_data)) {
			player_data = ds_map_create();
			ds_map_add(player_states, pid, player_data);
		}
		ds_map_set(player_data, "item_use_id", item_use_id);

		var player = find_instance_by_network_id(oPlayer, pid);
		if (instance_exists(player)) {
			if (player.network_item_action_timer > -1) {
				player.network_item_use_restore_id = item_use_id;
			} else {
				player.network_item_use_id = item_use_id;
			}
		}

		server_item_use_broadcast(pid, item_use_id);
	}
}

function server_item_use_broadcast(pid, item_use_id) {
	with (oNetworkManager) {
		if (!is_server) return;

		buffer_seek(send_buffer, buffer_seek_start, 0);
		buffer_write(send_buffer, buffer_u8, PACKET.ITEM_USE_SYNC);
		buffer_write(send_buffer, buffer_u32, send_sequence++);
		buffer_write(send_buffer, buffer_u8, pid);
		buffer_write(send_buffer, buffer_u16, item_use_id);

		var socket_key = ds_map_find_first(clients);
		for (var client_index = 0; client_index < ds_map_size(clients); client_index++) {
			sent_server_udp(server_socket, socket_key, send_buffer);
			socket_key = ds_map_find_next(clients, socket_key);
		}
	}
}

function handle_item_action_server(socket_key) {
	with (oNetworkManager) {
		if (!ds_map_exists(clients, socket_key)) return;

		var pid = ds_map_find_value(clients, socket_key);
		var item_id = buffer_read(receive_buffer, buffer_u16);
		var value = buffer_read(receive_buffer, buffer_f16);
		var target_slot = buffer_read(receive_buffer, buffer_u8);
		server_process_item_action(pid, item_id, value, target_slot);
	}
}

function server_process_item_action(pid, item_id, requested_value = 0, target_slot = 255) {
	with (oNetworkManager) {
		if (!is_server) return false;

		var player_data = ds_map_find_value(player_states, pid);
		var player = find_instance_by_network_id(oPlayer, pid);
		if (is_undefined(player_data) || !instance_exists(player)) return false;
		if (player.stats.Health_points <= 0) return false;

		if (is_caliber_box_item(item_id)) {
			if (target_slot != OtherSlot.Primary && target_slot != OtherSlot.Secondary) return false;
			var slot_prefix = (target_slot == OtherSlot.Primary) ? "primary" : "secondary";
			var active_slot = ds_map_find_value(player_data, "active_weapon_slot");
			var weapon_id = ds_map_find_value(player_data, slot_prefix + "_id");
			var current_clip = ds_map_find_value(player_data, slot_prefix + "_clip_ammo");
			if (player.is_local) {
				weapon_id = global.Inventory[# target_slot, INDEX.slot_id];
				current_clip = global.Inventory[# target_slot, INDEX.slot_clip_ammo] - global.ItemIndex[# item_id, ITEMSTATS.MaxAmmo];
				active_slot = player.WeaponID;
			} else if (active_slot == target_slot) {
				weapon_id = ds_map_find_value(player_data, "weapon_id");
				current_clip = ds_map_find_value(player_data, "weapon_clip_ammo");
			}
			if (is_undefined(weapon_id) || is_undefined(current_clip)) return false;
			if (weapon_id <= ITEM.None || weapon_id >= ITEM.Total) return false;
			if (global.ItemIndex[# weapon_id, ITEMSTATS.Type] != "Weapon") return false;
			if (global.ItemIndex[# weapon_id, ITEMSTATS.caliber_type] != global.ItemIndex[# item_id, ITEMSTATS.caliber_type]) return false;

			var amount = global.ItemIndex[# item_id, ITEMSTATS.MaxAmmo];
			var requested_clip = max(0, round(requested_value));
			if (requested_clip < current_clip || requested_clip > current_clip + amount) return false;

			ds_map_set(player_data, slot_prefix + "_clip_ammo", requested_clip);
			if (active_slot == target_slot) {
				ds_map_set(player_data, "weapon_clip_ammo", requested_clip);
				weapon_sync = true;
			}
			server_item_action_broadcast(pid, item_id, amount, requested_clip, target_slot);
			if (player.is_remote) {
				if (player.network_item_action_timer <= -1) player.network_item_use_restore_id = player.network_item_use_id;
				player.network_item_use_id = item_id;
				player.network_item_action_timer = 0.25 * game_get_speed(gamespeed_fps);
			}
			damage_indicator("+" + string(round(amount)), player.x, player.y - 30, c_white, spr_Icons, ICON.ammo);
			return true;
		}

		if (item_id == ITEM.dilatation_pill) {
			global.time_step = .5;
			if (instance_exists(global.local_player)) {
				global.local_player.dilatation_timer = DILATATION_TIME;
			}
			if (player.is_remote) {
				if (player.network_item_action_timer <= -1) player.network_item_use_restore_id = player.network_item_use_id;
				player.network_item_use_id = item_id;
				player.network_item_action_timer = 0.25 * game_get_speed(gamespeed_fps);
			}
			server_item_action_broadcast(pid, item_id, 0, DILATATION_TIME);
			return true;
		}

		if (item_id == ITEM.adrenaline || item_id == ITEM.steroids) {
			var effect_time;
			if (item_id == ITEM.adrenaline) {
				effect_time = ADRENALINE_TIME;
				player.adrenaline_timer = effect_time;
				ds_map_set(player_data, "adrenaline_until", current_time + effect_time * 1000 / game_get_speed(gamespeed_fps));
			} else {
				effect_time = STEROID_TIME;
				player.steroids_timer = effect_time;
				ds_map_set(player_data, "steroids_until", current_time + effect_time * 1000 / game_get_speed(gamespeed_fps));
			}
			if (player.is_remote) {
				if (player.network_item_action_timer <= -1) player.network_item_use_restore_id = player.network_item_use_id;
				player.network_item_use_id = item_id;
				player.network_item_action_timer = 0.25 * game_get_speed(gamespeed_fps);
			}
			server_item_action_broadcast(pid, item_id, 0, effect_time);
			return true;
		}

		if (item_id != ITEM.HealingKit) return false;

		var state = ds_map_find_value(player_data, "state");
		var hp = ds_map_find_value(player_data, "hp");
		if (is_undefined(hp) || hp <= 0) return false;
		if (is_undefined(state) || (state & PLAYER_FLAGS.HEALING) == 0) {
			server_item_action_broadcast(pid, item_id, 0, hp);
			return false;
		}

		var max_hp = player.stats.Max_health_points;
		var amount = max(0, min(global.ItemIndex[# ITEM.HealingKit, ITEMSTATS.Damage], max_hp - hp));
		hp += amount;
		ds_map_set(player_data, "hp", hp);
		ds_map_set(player_data, "hp_regen_at", current_time + 500);
		ds_map_set(player_data, "state", state - PLAYER_FLAGS.HEALING);

		with (player) {
			stats.Health_points = hp;
			stats.Damage_health_points = hp;
			Healing = false;
			HealingTime = -1;
			HealingItemId = ITEM.None;
			CanShoot = true;

			if (amount > 0) {
				body_blood_stains = [];
				if (Visible) damage_indicator("+" + string(round(amount)), x, y - 30, c_green, spr_Icons, ICON.health);
			}
		}

		server_item_action_broadcast(pid, item_id, amount, hp);

		return true;
	}
}

function server_item_action_broadcast(pid, item_id, amount, value, target_slot = 255) {
	with (oNetworkManager) {
		if (!is_server) return;

		buffer_seek(send_buffer, buffer_seek_start, 0);
		buffer_write(send_buffer, buffer_u8, PACKET.ITEM_ACTION_SYNC);
		buffer_write(send_buffer, buffer_u32, send_sequence++);
		buffer_write(send_buffer, buffer_u8, pid);
		buffer_write(send_buffer, buffer_u16, item_id);
		buffer_write(send_buffer, buffer_f16, amount);
		buffer_write(send_buffer, buffer_f16, value);
		buffer_write(send_buffer, buffer_u8, target_slot);

		var socket_key = ds_map_find_first(clients);
		for (var client_index = 0; client_index < ds_map_size(clients); client_index++) {
			sent_server_udp(server_socket, socket_key, send_buffer);
			socket_key = ds_map_find_next(clients, socket_key);
		}
	}
}

// Pocitadla patri hraci, nikoliv jeho zivotu nebo prevzatemu botovi.
function server_record_item_purchase(player_pid, item_id) {
	if (!IS_NET || !oNetworkManager.is_server) return;
	if (item_id == ITEM.Bomb) oNetworkManager.team_bomb_bought = true;
	var limit_index = item_buy_limit_index(item_id);
	if (limit_index < 0) return;
	var score_data = ds_map_find_value(oNetworkManager.player_stats, player_pid);
	var purchase_key = "round_buy_" + string(limit_index);
	ds_map_set(score_data, purchase_key, server_player_stat_value(score_data, purchase_key) + 1);
}

function handle_buy_request_server(socket_key){
	with(oNetworkManager){
		if (buffer_read(receive_buffer, buffer_u32) != round_reset_sequence) return;
		var request_id = buffer_read(receive_buffer, buffer_u16);
		var item_id = buffer_read(receive_buffer, buffer_u16);
		if(!ds_map_exists(clients, socket_key)) return;
		var pid = ds_map_find_value(clients, socket_key);
		var stats = ds_map_find_value(player_stats, pid);
		if(is_undefined(stats)) return;

		var last_request_id = ds_map_find_value(stats, "last_buy_id");
		var approved = false;
		var money = ds_map_find_value(stats, "Money");
		if(is_undefined(money)) money = 0;
		var request_distance = is_undefined(last_request_id) ? 1
			: (request_id - last_request_id + 65536) mod 65536;
		if(request_distance > 0 && request_distance < 32768){
			var buyer = find_instance_by_network_id(oPlayer, pid);
			if(item_id > ITEM.None && item_id < ITEM.Total
			&& instance_exists(buyer) && buyer.stats.Team != TEAM.NONE && buyer.stats.Health_points > 0
			&& !item_buy_locked(item_id, pid)
			&& !round_resolved && instance_exists(oDraw) && oDraw.buy_time > 0){
				var cost = global.ItemIndex[# item_id, ITEMSTATS.Cost];
				if(cost >= 0 && money >= cost){
					money -= cost;
					ds_map_set(stats, "Money", money);
					buyer.stats.Money = money;
					approved = true;
					server_record_item_purchase(pid, item_id);
					send_stats_broadcast();
				}
			}
			ds_map_set(stats, "last_buy_id", request_id);
			ds_map_set(stats, "last_buy_item", item_id);
			ds_map_set(stats, "last_buy_approved", approved);
			ds_map_set(stats, "last_buy_money", money);
		}else if(item_id == ds_map_find_value(stats, "last_buy_item")){
			approved = ds_map_find_value(stats, "last_buy_approved");
			money = ds_map_find_value(stats, "last_buy_money");
		}

		buffer_seek(send_buffer, buffer_seek_start, 0);
		buffer_write(send_buffer, buffer_u8, PACKET.BUY_ITEM);
		buffer_write(send_buffer, buffer_u32, send_sequence++);
		buffer_write(send_buffer, buffer_u16, request_id);
		buffer_write(send_buffer, buffer_u16, item_id);
		buffer_write(send_buffer, buffer_bool, approved);
		buffer_write(send_buffer, buffer_s32, money);
		sent_server_udp(server_socket, socket_key, send_buffer);
	}
}

function server_item_display_name(item_id) {
	if (!is_undefined(item_id) && item_id > ITEM.None && item_id < ITEM.Total) {
		return tr_name(item_id);
	}

	return "Unknown";
}

function server_read_weapon_slots_snapshot(player_data) {
	var active_slot = buffer_read(receive_buffer, buffer_u8);
	ds_map_set(player_data, "active_weapon_slot", active_slot);

	var slot_prefixes = ["primary", "secondary"];
	for (var slot_index = 0; slot_index < array_length(slot_prefixes); slot_index++) {
		var prefix = slot_prefixes[slot_index];
		ds_map_set(player_data, prefix + "_id", buffer_read(receive_buffer, buffer_u16));
		ds_map_set(player_data, prefix + "_scope", buffer_read(receive_buffer, buffer_u8));
		ds_map_set(player_data, prefix + "_barrel", buffer_read(receive_buffer, buffer_u8));
		ds_map_set(player_data, prefix + "_grip", buffer_read(receive_buffer, buffer_u8));
		ds_map_set(player_data, prefix + "_suppressor", buffer_read(receive_buffer, buffer_u8));
		ds_map_set(player_data, prefix + "_ammo", buffer_read(receive_buffer, buffer_s16));
		ds_map_set(player_data, prefix + "_clip_ammo", buffer_read(receive_buffer, buffer_s16));
		ds_map_set(player_data, prefix + "_durability", buffer_read(receive_buffer, buffer_f16));
		ds_map_set(player_data, prefix + "_amount", buffer_read(receive_buffer, buffer_u16));
	}
}

function server_read_weapon_inventory_snapshot(player_data) {
	server_read_weapon_slots_snapshot(player_data);

	var equipment_keys = ["helmet", "armour", "shield"];
	for (var equipment_index = 0; equipment_index < array_length(equipment_keys); equipment_index++) {
		var equipment_key = equipment_keys[equipment_index];
		ds_map_set(player_data, equipment_key + "_id", buffer_read(receive_buffer, buffer_u16));
		ds_map_set(player_data, equipment_key + "_dur", buffer_read(receive_buffer, buffer_f16));
		ds_map_set(player_data, equipment_key + "_amount", buffer_read(receive_buffer, buffer_u16));
	}
	var carried_items = [];
	var carried_count = buffer_read(receive_buffer, buffer_u8);
	for (var carried_index = 0; carried_index < carried_count; carried_index++) {
		var carried = array_create(10, 0);
		carried[0] = buffer_read(receive_buffer, buffer_u8);
		carried[1] = buffer_read(receive_buffer, buffer_u16);
		carried[2] = buffer_read(receive_buffer, buffer_s16);
		carried[3] = buffer_read(receive_buffer, buffer_s16);
		carried[4] = buffer_read(receive_buffer, buffer_f16);
		carried[5] = buffer_read(receive_buffer, buffer_u16);
		for (var attachment_index = 6; attachment_index < 10; attachment_index++) carried[attachment_index] = buffer_read(receive_buffer, buffer_u8);
		array_push(carried_items, carried);
	}
	var pickup_receipt = buffer_read(receive_buffer, buffer_u32) - 1;
	// Stary snapshot nesmi vymazat mezitim schvalene, jeste nepotvrzene pickupy.
	var previous_items = ds_map_find_value(player_data, "inventory_items");
	if (is_array(previous_items)) for (var carried_index = 0; carried_index < array_length(previous_items); carried_index++) {
		var previous_item = previous_items[carried_index];
		if (array_length(previous_item) > 10 && previous_item[10] > pickup_receipt) array_push(carried_items, previous_item);
	}
	ds_map_set(player_data, "inventory_items", carried_items);
}

function handle_equipment_update_server(socket_id) {
    with (oNetworkManager) {
        if (!ds_map_exists(clients, socket_id)) return;
        
        var pid = ds_map_find_value(clients, socket_id);
        
        // Read equipment data
        var helmet_id  = buffer_read(receive_buffer, buffer_u8);
        var helmet_dur = buffer_read(receive_buffer, buffer_f16);
        var armour_id  = buffer_read(receive_buffer, buffer_u8);
        var armour_dur = buffer_read(receive_buffer, buffer_f16);
        var shield_id  = buffer_read(receive_buffer, buffer_u8);
        var shield_dur = buffer_read(receive_buffer, buffer_f16);
        
        // Store in player_states
        var player_data = ds_map_find_value(player_states, pid);
        if (is_undefined(player_data)) {
            player_data = ds_map_create();
            ds_map_add(player_states, pid, player_data);
        }
		if (server_player_state_value(pid, "hp", 100) <= 0) return;
        
        ds_map_set(player_data, "helmet_id", helmet_id);
        ds_map_set(player_data, "helmet_dur", helmet_dur);
        ds_map_set(player_data, "armour_id", armour_id);
        ds_map_set(player_data, "armour_dur", armour_dur);
        ds_map_set(player_data, "shield_id", shield_id);
        ds_map_set(player_data, "shield_dur", shield_dur);
        
        // Update the player object
        var p = find_instance_by_network_id(oPlayer, pid);
        if (instance_exists(p)) {
            with (p) {
                network_helmet_id = helmet_id;
                network_helmet_dur = helmet_dur;
                network_armour_id = armour_id;
                network_armour_dur = armour_dur;
                network_shield_id = shield_id;
                network_shield_dur = shield_dur;
            }
        }
     
	 equipment_sync = true;
    }
}

function handle_weapon_update_server(socket_id, packet_sequence) {
    with (oNetworkManager) {
        if (!ds_map_exists(clients, socket_id)) return;
        
        var pid = ds_map_find_value(clients, socket_id);
        if (buffer_read(receive_buffer, buffer_u32) != round_reset_sequence) return;
        
        var weapon_id  = buffer_read(receive_buffer, buffer_u16);
        var weapon_scope = buffer_read(receive_buffer, buffer_u8);
        var weapon_barrel = buffer_read(receive_buffer, buffer_u8);
        var weapon_grip = buffer_read(receive_buffer, buffer_u8);
        var weapon_suppressor = buffer_read(receive_buffer, buffer_u8);
        var weapon_ammo = buffer_read(receive_buffer, buffer_u16);
        var weapon_clip_ammo = buffer_read(receive_buffer, buffer_u16);
        
        // Store in player_states
        var player_data = ds_map_find_value(player_states, pid);
        if (is_undefined(player_data)) {
            player_data = ds_map_create();
            ds_map_add(player_states, pid, player_data);
        }
		if (server_player_state_value(pid, "hp", 100) <= 0) return;
		var inventory_sequence = ds_map_find_value(player_data, "inventory_sequence");
		if (!is_undefined(inventory_sequence) && packet_sequence <= inventory_sequence) return;
		ds_map_set(player_data, "inventory_sequence", packet_sequence);
        
        ds_map_set(player_data, "weapon_id", weapon_id);
        ds_map_set(player_data, "weapon_scope", weapon_scope);
        ds_map_set(player_data, "weapon_barrel", weapon_barrel);
        ds_map_set(player_data, "weapon_grip", weapon_grip);
        ds_map_set(player_data, "weapon_suppressor", weapon_suppressor);
        ds_map_set(player_data, "weapon_ammo", weapon_ammo);
		ds_map_set(player_data, "weapon_clip_ammo", weapon_clip_ammo);
		ds_map_set(player_data, "weapon_reloading", false);
		ds_map_set(player_data, "weapon_reload_until", -1);
		server_read_weapon_inventory_snapshot(player_data);

		var mounted_gun = find_machine_gun_by_pid(pid);
		if (instance_exists(mounted_gun)) {
			weapon_id = ITEM.basic_machine_gun;
			weapon_scope = mounted_gun.stats.Slot_scope;
			weapon_barrel = mounted_gun.stats.Slot_barrel;
			weapon_grip = mounted_gun.stats.Slot_grip;
			weapon_suppressor = mounted_gun.stats.Slot_suppressor;
			weapon_ammo = mounted_gun.stats.Ammo;
			weapon_clip_ammo = mounted_gun.stats.Clip_ammo;

			ds_map_set(player_data, "weapon_id", weapon_id);
			ds_map_set(player_data, "weapon_scope", weapon_scope);
			ds_map_set(player_data, "weapon_barrel", weapon_barrel);
			ds_map_set(player_data, "weapon_grip", weapon_grip);
			ds_map_set(player_data, "weapon_suppressor", weapon_suppressor);
			ds_map_set(player_data, "weapon_ammo", weapon_ammo);
			ds_map_set(player_data, "weapon_clip_ammo", weapon_clip_ammo);
			ds_map_set(player_data, "primary_id", weapon_id);
			ds_map_set(player_data, "primary_ammo", weapon_ammo);
			ds_map_set(player_data, "primary_clip_ammo", weapon_clip_ammo);
		}
        
        // Update the player object
        var p = find_instance_by_network_id(oPlayer, pid);
        if (instance_exists(p)) {
            with (p) {
                network_weapon_id = weapon_id;
                network_scope = weapon_scope;
                network_barrel = weapon_barrel;
                network_grip = weapon_grip;
                network_suppressor = weapon_suppressor;
            }
        }
     
	 weapon_sync = true;
    }
}

function send_weapon_broadcast() {
    with (oNetworkManager) {
        if (!is_server) return;
        
        buffer_seek(send_buffer, buffer_seek_start, 0);
        buffer_write(send_buffer, buffer_u8, PACKET.WEAPON_SYNC);
        buffer_write(send_buffer, buffer_u32, send_sequence++);
        
        // Count players
        var player_count = ds_map_size(player_states);
        buffer_write(send_buffer, buffer_u8, player_count);
        
        var key = ds_map_find_first(player_states);
        for (var i = 0; i < player_count; i++) {
            var pid = key;
            var player_data = ds_map_find_value(player_states, pid);

            // Read values with safe defaults (fix undefined crash)
            var weapon_id = ds_map_find_value(player_data, "weapon_id");
            var weapon_scope = ds_map_find_value(player_data, "weapon_scope");
            var weapon_barrel = ds_map_find_value(player_data, "weapon_barrel");
            var weapon_grip = ds_map_find_value(player_data, "weapon_grip");
			var weapon_suppressor = ds_map_find_value(player_data, "weapon_suppressor");
			var weapon_ammo = ds_map_find_value(player_data, "weapon_ammo");
			var weapon_clip_ammo = ds_map_find_value(player_data, "weapon_clip_ammo");

            if (is_undefined(weapon_id)) weapon_id = ITEM.None;
            if (is_undefined(weapon_scope)) weapon_scope = ITEM.None;
            if (is_undefined(weapon_barrel)) weapon_barrel = ITEM.None;
            if (is_undefined(weapon_grip)) weapon_grip = ITEM.None;
			if (is_undefined(weapon_suppressor)) weapon_suppressor = ITEM.None;
			if (is_undefined(weapon_ammo)) weapon_ammo = 0;
			if (is_undefined(weapon_clip_ammo)) weapon_clip_ammo = 0;

            buffer_write(send_buffer, buffer_u8, pid);
            buffer_write(send_buffer, buffer_u16, weapon_id);
            buffer_write(send_buffer, buffer_u8, weapon_scope);
            buffer_write(send_buffer, buffer_u8, weapon_barrel);
            buffer_write(send_buffer, buffer_u8, weapon_grip);
			buffer_write(send_buffer, buffer_u8, weapon_suppressor);
			buffer_write(send_buffer, buffer_u16, weapon_ammo);
			buffer_write(send_buffer, buffer_u16, weapon_clip_ammo);
			var reload_count = ds_map_find_value(player_data, "reload_effect_count");
			var reload_item = ds_map_find_value(player_data, "reload_effect_item");
			buffer_write(send_buffer, buffer_u32, is_undefined(reload_count) ? 0 : reload_count);
			buffer_write(send_buffer, buffer_u16, is_undefined(reload_item) ? ITEM.None : reload_item);
			key = ds_map_find_next(player_states, key);
        }
        
        // Send to all clients
        var socket_key = ds_map_find_first(clients);
        for (var i = 0; i < ds_map_size(clients); i++) {
            sent_server_udp(server_socket, socket_key, send_buffer);
            socket_key = ds_map_find_next(clients, socket_key);
        }
    }
}

function send_equipment_broadcast() {
    with (oNetworkManager) {
        if (!is_server) return;
        
        buffer_seek(send_buffer, buffer_seek_start, 0);
        buffer_write(send_buffer, buffer_u8, PACKET.EQUIP_SYNC);
        buffer_write(send_buffer, buffer_u32, send_sequence++);
        
        // Count players
        var player_count = ds_map_size(player_states);
        buffer_write(send_buffer, buffer_u8, player_count);
        
        var key = ds_map_find_first(player_states);
        for (var i = 0; i < player_count; i++) {
            var pid = key;
            var player_data = ds_map_find_value(player_states, pid);

            // Read values with safe defaults (fix undefined crash)
            var helmet_id  = ds_map_find_value(player_data, "helmet_id");
            var helmet_dur = ds_map_find_value(player_data, "helmet_dur");
            var armour_id  = ds_map_find_value(player_data, "armour_id");
            var armour_dur = ds_map_find_value(player_data, "armour_dur");
            var shield_id  = ds_map_find_value(player_data, "shield_id");
            var shield_dur = ds_map_find_value(player_data, "shield_dur");

            if (is_undefined(helmet_id))  helmet_id  = 0;
            if (is_undefined(helmet_dur)) helmet_dur = 0;
            if (is_undefined(armour_id))  armour_id  = 0;
            if (is_undefined(armour_dur)) armour_dur = 0;
            if (is_undefined(shield_id))  shield_id  = 0;
            if (is_undefined(shield_dur)) shield_dur = 0;

            // Write safe values to buffer
            buffer_write(send_buffer, buffer_u8, pid);
            buffer_write(send_buffer, buffer_u8, helmet_id);
            buffer_write(send_buffer, buffer_f16, helmet_dur);
            buffer_write(send_buffer, buffer_u8, armour_id);
            buffer_write(send_buffer, buffer_f16, armour_dur);
            buffer_write(send_buffer, buffer_u8, shield_id);
            buffer_write(send_buffer, buffer_f16, shield_dur);

            key = ds_map_find_next(player_states, key);
        }
        
        // Send to all clients
        var socket_key = ds_map_find_first(clients);
        for (var i = 0; i < ds_map_size(clients); i++) {
            sent_server_udp(server_socket, socket_key, send_buffer);
            socket_key = ds_map_find_next(clients, socket_key);
        }
    }
}

function sync_object_create(x_pos, y_pos, create_data) {
    with (oNetworkManager) {
        if (!is_server) return noone;
        
        var inst = instance_create_layer(x_pos, y_pos, "ItemsO", create_data.obj_index);
		inst.creating_network_item = true;
        inst.network_id = compute_item_network_id();
        inst.image_index = create_data.img_index;
        inst.scope_attachment = create_data.scope;
        inst.barrel_attachment = create_data.barrel;
        inst.grip_attachment = create_data.grip;
        inst.suppressor_attachment = create_data.suppressor;
        inst.ClipAmmo = create_data.clip_ammo;
        inst.Ammo = create_data.ammo;
        inst.Durability = create_data.durability;
		inst.Amount = create_data.amount;
		inst.drop_owner_pid = create_data.drop_owner_pid;
		inst.Visible = inst.drop_owner_pid == my_pid;
		inst.network_spawn_sequence = send_sequence;
		with (inst) ItemDeclare();
        
        var data = ds_map_create();
        ds_map_set(data, "spawn_sequence", inst.network_spawn_sequence);
		ds_map_set(data, "drop_owner_pid", inst.drop_owner_pid);
        ds_map_set(data, "obj_index", inst.object_index);
        ds_map_set(data, "x", x_pos);
        ds_map_set(data, "y", y_pos);
        ds_map_set(data, "image_index", inst.image_index);
		ds_map_set(data, "scope", inst.scope_attachment);
		ds_map_set(data, "barrel", inst.barrel_attachment);
		ds_map_set(data, "grip", inst.grip_attachment);
		ds_map_set(data, "suppressor", inst.suppressor_attachment);
		ds_map_set(data, "clip_ammo", inst.ClipAmmo);
		ds_map_set(data, "ammo", inst.Ammo);
		ds_map_set(data, "durability", inst.Durability);
		ds_map_set(data, "amount", inst.Amount);
        ds_map_set(item_registry, inst.network_id, data);
				
        buffer_seek(send_buffer, buffer_seek_start, 0);
        buffer_write(send_buffer, buffer_u8, PACKET.OBJECT_SYNC);
        buffer_write(send_buffer, buffer_u32, send_sequence++);
        buffer_write(send_buffer, buffer_u8, 0);       // create
        buffer_write(send_buffer, buffer_u16, inst.network_id); // net_id
		buffer_write(send_buffer, buffer_u32, inst.network_spawn_sequence);
		buffer_write(send_buffer, buffer_u16, inst.drop_owner_pid);
        buffer_write(send_buffer, buffer_u16, inst.object_index); // object_index
        buffer_write(send_buffer, buffer_f16, x_pos);
        buffer_write(send_buffer, buffer_f16, y_pos);
        buffer_write(send_buffer, buffer_u8,  inst.image_index);
        buffer_write(send_buffer, buffer_u8,  inst.scope_attachment);
        buffer_write(send_buffer, buffer_u8,  inst.barrel_attachment);
        buffer_write(send_buffer, buffer_u8,  inst.grip_attachment);
        buffer_write(send_buffer, buffer_u8,  inst.suppressor_attachment);
        buffer_write(send_buffer, buffer_s16,  inst.ClipAmmo);
        buffer_write(send_buffer, buffer_s16,  inst.Ammo);
        buffer_write(send_buffer, buffer_f16,  inst.Durability);
		buffer_write(send_buffer, buffer_u16, inst.Amount);
        
        var socket_key = ds_map_find_first(clients);
        for (var i = 0; i < ds_map_size(clients); i++) {
            sent_server_udp(server_socket, socket_key, send_buffer);
            socket_key = ds_map_find_next(clients, socket_key);
        }
        
        return inst;
    }
}

/// @function sync_object_destroy(inst_id)
function sync_object_destroy(inst_id) {
    with (oNetworkManager) {
        if (!is_server) return;
        if (!instance_exists(inst_id)) return;
       // if (is_undefined(inst_id.network_id)) {
      //      instance_destroy(inst_id);
       //     return;
       // }
        
        var net_id = inst_id.network_id;
		var obj_ind = inst_id.object_index;
        
        if (ds_map_exists(item_registry, net_id)) {
            var data = ds_map_find_value(item_registry, net_id);
            ds_map_destroy(data);
            ds_map_delete(item_registry, net_id);
        }
		
        if (net_id >= 0) {
            ds_stack_push(free_item_ids, net_id);
        }
        
        buffer_seek(send_buffer, buffer_seek_start, 0);
        buffer_write(send_buffer, buffer_u8, PACKET.OBJECT_SYNC);
        buffer_write(send_buffer, buffer_u32, send_sequence++);
        buffer_write(send_buffer, buffer_u8, 1);       // destroy
        buffer_write(send_buffer, buffer_u16, net_id); // id itemu
		buffer_write(send_buffer, buffer_u16, obj_ind);
		buffer_write(send_buffer, buffer_u32, inst_id.network_spawn_sequence);
        
        var socket_key = ds_map_find_first(clients);
        for (var i = 0; i < ds_map_size(clients); i++) {
            sent_server_udp(server_socket, socket_key, send_buffer);
            socket_key = ds_map_find_next(clients, socket_key);
        }
        
        instance_destroy(inst_id);
    }
}

#endregion

#region Strely, overovani strelby a prebijeni

/// @function handle_projectile_spawn_server(socket_id)
function handle_projectile_spawn_server(key) {
    with (oNetworkManager) {
        if (!ds_map_exists(clients, key)) return; // neznámý klient

        var proj_id = buffer_read(receive_buffer, buffer_u16);
        var owner_pid_claim = buffer_read(receive_buffer, buffer_u16);
        var x_pos = buffer_read(receive_buffer, buffer_f16);
        var y_pos = buffer_read(receive_buffer, buffer_f16);
        var angle = buffer_read(receive_buffer, buffer_f16);
        var spd   = buffer_read(receive_buffer, buffer_f16);
        var index = buffer_read(receive_buffer, buffer_u8);
        var bx    = buffer_read(receive_buffer, buffer_f16);
        var by    = buffer_read(receive_buffer, buffer_f16);
		var dmg   = buffer_read(receive_buffer, buffer_f16);
		var item_id = buffer_read(receive_buffer, buffer_u16);
		var owner_visible = buffer_read(receive_buffer, buffer_u8);
		var owner_name    = buffer_read(receive_buffer, buffer_string);
		var max_dist = buffer_read(receive_buffer, buffer_f16);
		var homing_id = index == 1 ? buffer_read(receive_buffer, buffer_u16) : 65535;
		var owner_pid = ds_map_find_value(clients, key);

		if (!server_valid_weapon_id(item_id)) {
			return;
		}

		var server_x = server_player_state_value(owner_pid, "x", x_pos);
		var server_y = server_player_state_value(owner_pid, "y", y_pos);
		if (point_distance(server_x, server_y, x_pos, y_pos) > 192) {
			return;
		}

		max_dist = global.ItemIndex[# item_id, ITEMSTATS.Range];
		var suppressor_id = server_player_state_value(owner_pid, "weapon_suppressor", ITEM.None);
		var damage_multiplier = 1;
		if (suppressor_id != ITEM.None) {
			damage_multiplier = global.ItemIndex[# suppressor_id, ITEMSTATS.Defense];
		}
		dmg = global.ItemIndex[# item_id, ITEMSTATS.Damage] * damage_multiplier;

		if (!server_validate_projectile_spawn(owner_pid, proj_id, item_id)) {
			return;
		}
		var projectile_data = ds_map_find_value(projectiles_seen, projectile_network_key(owner_pid, proj_id));
		dmg *= projectile_data.steroids_multiplier;

		var p = find_network_actor(owner_pid);
		
        // tracer pro hosta
        if (owner_pid != my_pid) {
			create_bullet_tracer(
				[x_pos, y_pos],
				[bx, by],
				index,
				[
					item_id,
					angle,
					spd,
					global.ItemIndex[# item_id, ITEMSTATS.Range]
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
        }
		
		if(instance_exists(p)){
			if(p.object_index == oBot) bot_network_shoot_effects(p, item_id);
			else p.network_shoot_timer = 2;
		}
		

        // rebroadcast
        buffer_seek(send_buffer, buffer_seek_start, 0);
        buffer_write(send_buffer, buffer_u8,  PACKET.PROJECTILE_SPAWN);
        buffer_write(send_buffer, buffer_u32, send_sequence++);
        buffer_write(send_buffer, buffer_u16, proj_id);
        buffer_write(send_buffer, buffer_u16, owner_pid);
        buffer_write(send_buffer, buffer_f16, x_pos);
        buffer_write(send_buffer, buffer_f16, y_pos);
        buffer_write(send_buffer, buffer_f16, angle);
        buffer_write(send_buffer, buffer_f16, spd);
        buffer_write(send_buffer, buffer_u8,  index);
        buffer_write(send_buffer, buffer_f16, bx);
        buffer_write(send_buffer, buffer_f16, by);
		buffer_write(send_buffer, buffer_f16, dmg);
		buffer_write(send_buffer, buffer_u16, item_id);
		buffer_write(send_buffer, buffer_u8,  owner_visible);
		buffer_write(send_buffer, buffer_string, owner_name);
		buffer_write(send_buffer, buffer_f16, max_dist);
		if (index == 1) buffer_write(send_buffer, buffer_u16, homing_id);

        var k = ds_map_find_first(clients);
        var n = ds_map_size(clients);
        for (var i = 0; i < n; i++) {
            if (k != key) sent_server_udp(server_socket, k, send_buffer);
            k = ds_map_find_next(clients, k);
        }
    }
}

function server_valid_weapon_id(item_id) {
    if (is_undefined(item_id)) return false;
    return (item_id > ITEM.None && item_id < ITEM.Total && global.ItemIndex[# item_id, ITEMSTATS.Type] == "Weapon");
}

function server_valid_server_damage_item(item_id) {
    if (is_undefined(item_id) || item_id <= ITEM.None || item_id >= ITEM.Total) return false;

    var item_type = global.ItemIndex[# item_id, ITEMSTATS.Type];
	return (item_type == "Weapon" || item_type == "Grenade" || item_type == "Landmine" || item_id == ITEM.Bomb
		|| item_id == ITEM.base_explosion || item_id == ITEM.nuclear_explosion);
}

function server_reload_duration_ms(item_id) {
    return max(1, global.ItemIndex[# item_id, ITEMSTATS.ReloadSpeed]) * (1000 / game_get_speed(gamespeed_fps));
}

function server_shoot_interval_ms(pid, item_id) {
    var adaptive = 1;
    var barrel = server_player_state_value(pid, "weapon_barrel", ITEM.None);
    if (barrel != ITEM.None) {
        adaptive = global.ItemIndex[# barrel, ITEMSTATS.ShootTimer];
    }

    var interval_frames = max(1, global.ItemIndex[# item_id, ITEMSTATS.ShootTimer] * adaptive);
    var shooting_modes = global.ItemIndex[# item_id, ITEMSTATS.ShootingMode];
    if (!is_undefined(shooting_modes) && ds_exists(shooting_modes, ds_type_list) && ds_list_find_index(shooting_modes, "Burst") != -1) {
        interval_frames = min(interval_frames, max(interval_frames / 2, 5));
    }

    return interval_frames * (1000 / game_get_speed(gamespeed_fps));
}

function server_complete_reload(player_data, item_id, pid = -1) {
    if (!server_valid_weapon_id(item_id)) return;

    var max_ammo = global.ItemIndex[# item_id, ITEMSTATS.MaxAmmo];
    if (max_ammo <= 0) return;

    var ammo = ds_map_find_value(player_data, "weapon_ammo");
    var clip_ammo = ds_map_find_value(player_data, "weapon_clip_ammo");
    if (is_undefined(ammo)) ammo = max_ammo;
    if (is_undefined(clip_ammo)) clip_ammo = 0;

    ammo = clamp(ammo, 0, max_ammo);
    clip_ammo = max(clip_ammo, 0);

    if (ammo < max_ammo && clip_ammo > 0) {
        if (global.ItemIndex[# item_id, ITEMSTATS.BaseDurability] != 1) {
            var ammo_needed = max_ammo - ammo;
            var ammo_loaded = min(ammo_needed, clip_ammo);
            ammo += ammo_loaded;
            clip_ammo -= ammo_loaded;
        } else {
            ammo += 1;
            clip_ammo -= 1;
        }
    }

    ds_map_set(player_data, "weapon_ammo", ammo);
    ds_map_set(player_data, "weapon_clip_ammo", clip_ammo);
    ds_map_set(player_data, "weapon_reloading", false);
    ds_map_set(player_data, "weapon_reload_until", -1);
	if (pid >= 0 && item_id != ITEM.Javelin && global.ItemIndex[# item_id, ITEMSTATS.BaseDurability] != 1) {
		var reload_count = ds_map_find_value(player_data, "reload_effect_count");
		if (is_undefined(reload_count)) reload_count = 0;
		ds_map_set(player_data, "reload_effect_count", reload_count + 1);
		ds_map_set(player_data, "reload_effect_item", item_id);
		oNetworkManager.weapon_sync = true;
		create_remote_reload_particle(find_instance_by_network_id(oPlayer, pid), item_id);
	}
	if (item_id == ITEM.basic_machine_gun && pid >= 0) {
		server_machine_gun_ammo_changed(pid, ammo, clip_ammo);
	}
}

function server_update_reload_state(pid, state_flags) {
    with (oNetworkManager) {
        var player_data = server_get_player_state(pid);
        var item_id = ds_map_find_value(player_data, "weapon_id");
        if (is_undefined(item_id) || !server_valid_weapon_id(item_id)) return;

        var is_reloading_client = (state_flags & PLAYER_FLAGS.RELOADING) != 0;
        var is_reloading_server = ds_map_find_value(player_data, "weapon_reloading");
        var reload_until = ds_map_find_value(player_data, "weapon_reload_until");
        if (is_undefined(is_reloading_server)) is_reloading_server = false;
        if (is_undefined(reload_until)) reload_until = -1;

        if (is_reloading_server && reload_until >= 0 && current_time + 100 >= reload_until) {
            server_complete_reload(player_data, item_id, pid);
            is_reloading_server = false;
            reload_until = -1;
        }

        if (is_reloading_client) {
            var max_ammo = global.ItemIndex[# item_id, ITEMSTATS.MaxAmmo];
            var ammo = ds_map_find_value(player_data, "weapon_ammo");
            var clip_ammo = ds_map_find_value(player_data, "weapon_clip_ammo");
            if (is_undefined(ammo)) ammo = max_ammo;
            if (is_undefined(clip_ammo)) clip_ammo = 0;

            if (!is_reloading_server && ammo < max_ammo && clip_ammo > 0) {
                ds_map_set(player_data, "weapon_reloading", true);
                ds_map_set(player_data, "weapon_reload_until", current_time + server_reload_duration_ms(item_id));
            }
        } else if (is_reloading_server && item_id != ITEM.basic_machine_gun) {
            ds_map_set(player_data, "weapon_reloading", false);
            ds_map_set(player_data, "weapon_reload_until", -1);
        }

		is_reloading_server = ds_map_find_value(player_data, "weapon_reloading");
		if (is_undefined(is_reloading_server)) is_reloading_server = false;
		if (is_reloading_server) {
			state_flags |= PLAYER_FLAGS.RELOADING;
		} else if ((state_flags & PLAYER_FLAGS.RELOADING) != 0) {
			state_flags -= PLAYER_FLAGS.RELOADING;
		}
		ds_map_set(player_data, "state", state_flags);
    }
}

function server_register_projectile(pid, projectile_id, item_id) {
    with (oNetworkManager) {
        if (projectile_id < 0) return false;
        if (ds_map_exists(projectiles_seen, projectile_network_key(pid, projectile_id))) return false;

        ds_map_set(projectiles_seen, projectile_network_key(pid, projectile_id), {
            owner_pid: pid,
            item_id: item_id,
            created_at: current_time,
            hits: 0,
            victims: [],
            steroids_multiplier: server_player_state_value(pid, "steroids_until", 0) > current_time ? STEROIDS_MOD : 1
        });

        return true;
    }
}

function server_validate_projectile_spawn(pid, projectile_id, item_id) {
    with (oNetworkManager) {
        if (!server_valid_weapon_id(item_id)) return false;
        if (global.ItemIndex[# item_id, ITEMSTATS.MaxAmmo] == -1) return false;
        if (ds_map_exists(projectiles_seen, projectile_network_key(pid, projectile_id))) return false;

		var mounted_gun = find_machine_gun_by_pid(pid);
		if (item_id == ITEM.basic_machine_gun && !instance_exists(mounted_gun)) return false;
		if (instance_exists(mounted_gun) && item_id != ITEM.basic_machine_gun) return false;

        var player_data = server_get_player_state(pid);
        var hp = ds_map_find_value(player_data, "hp");
        if (!is_undefined(hp) && hp <= 0) return false;

        var state_weapon = ds_map_find_value(player_data, "weapon_id");
        if (is_undefined(state_weapon) || state_weapon == ITEM.None) {
            ds_map_set(player_data, "weapon_id", item_id);
        } else if (state_weapon != item_id) {
            return false;
        }

        var stored_state = ds_map_find_value(player_data, "state");
        if (is_undefined(stored_state)) stored_state = 0;
        server_update_reload_state(pid, stored_state);

        var is_reloading = ds_map_find_value(player_data, "weapon_reloading");
        if (is_undefined(is_reloading)) is_reloading = false;

		if (is_reloading) {
			if (global.ItemIndex[# item_id, ITEMSTATS.BaseDurability] == 1) {
                ds_map_set(player_data, "weapon_reloading", false);
                ds_map_set(player_data, "weapon_reload_until", -1);
            } else {
                return false;
            }
        }

        var bullet_count = global.ItemIndex[# item_id, ITEMSTATS.Bullets];
        var pellet_until = ds_map_find_value(player_data, "shot_pellet_window_until");
        var pellet_item = ds_map_find_value(player_data, "shot_pellet_item");
        if (bullet_count > 1 && !is_undefined(pellet_until) && !is_undefined(pellet_item) && current_time <= pellet_until && pellet_item == item_id) {
            return server_register_projectile(pid, projectile_id, item_id);
        }

        var next_shot_at = ds_map_find_value(player_data, "next_shot_at");
        if (!is_undefined(next_shot_at) && current_time + 35 < next_shot_at) {
            return false;
        }

        var max_ammo = global.ItemIndex[# item_id, ITEMSTATS.MaxAmmo];
        var ammo = ds_map_find_value(player_data, "weapon_ammo");
        var clip_ammo = ds_map_find_value(player_data, "weapon_clip_ammo");
        if (is_undefined(ammo)) ammo = max_ammo;
        if (is_undefined(clip_ammo)) clip_ammo = 0;
        ammo = clamp(ammo, 0, max_ammo);

        if (ammo <= 0) {
            ds_map_set(player_data, "weapon_ammo", 0);
            return false;
        }

        ammo -= 1;
        ds_map_set(player_data, "weapon_ammo", ammo);
        ds_map_set(player_data, "weapon_clip_ammo", max(clip_ammo, 0));
        ds_map_set(player_data, "next_shot_at", current_time + server_shoot_interval_ms(pid, item_id));
        ds_map_set(player_data, "shot_pellet_window_until", bullet_count > 1 ? current_time + 80 : current_time);
        ds_map_set(player_data, "shot_pellet_item", item_id);
		if (item_id == ITEM.basic_machine_gun) {
			server_machine_gun_ammo_changed(pid, ammo, max(clip_ammo, 0));
		}

        return server_register_projectile(pid, projectile_id, item_id);
    }
}

function server_validate_hit_projectile(attacker_pid, projectile_id, weapon_id, victim_pid = -1) {
    with (oNetworkManager) {
        if (server_valid_weapon_id(weapon_id) && global.ItemIndex[# weapon_id, ITEMSTATS.WeaponTypeClass] == WEAPON_CLASS.KNIFE) {
            return true;
        }

        if (projectile_id < 0 || !ds_map_exists(projectiles_seen, projectile_network_key(attacker_pid, projectile_id))) {
            return false;
        }

        var projectile_data = ds_map_find_value(projectiles_seen, projectile_network_key(attacker_pid, projectile_id));
        if (!is_struct(projectile_data)) {
            return true;
        }

        if (projectile_data.owner_pid != attacker_pid) return false;
        if (server_valid_weapon_id(weapon_id) && projectile_data.item_id != weapon_id) return false;
        if (current_time - projectile_data.created_at > 5000) return false;

        if (victim_pid >= 0) {
            if (array_contains(projectile_data.victims, victim_pid)) return false;
            array_push(projectile_data.victims, victim_pid);
        }
        projectile_data.hits += 1;
        return true;
    }
}

function cleanup_network_projectiles() {
    with (oNetworkManager) {
        var remove_list = ds_list_create();
        var projectile_count = ds_map_size(projectiles_seen);
        if (projectile_count <= 0) {
            ds_list_destroy(remove_list);
            return;
        }

        var key = ds_map_find_first(projectiles_seen);

        for (var i = 0; i < projectile_count; i++) {
            var projectile_data = ds_map_find_value(projectiles_seen, key);
            var created_at = is_struct(projectile_data) ? projectile_data.created_at : projectile_data;
            if (current_time - created_at > 5000) {
                ds_list_add(remove_list, key);
            }
            key = ds_map_find_next(projectiles_seen, key);
        }

        for (var j = 0; j < ds_list_size(remove_list); j++) {
            ds_map_delete(projectiles_seen, remove_list[| j]);
        }

        ds_list_destroy(remove_list);
    }
}

#endregion

#region Zasahy, zabiti, odmeny a leceni

// Přesnost a headshoty počítáme ze skutečně uznaného zásahu, pro boty i hráče.
function server_record_actor_hit(attacker_id, victim, item_id, body_part, hit_damage) {
	if (attacker_id < 0 || attacker_id >= 256 || !server_valid_weapon_id(item_id)) return;
	var weapon_class = global.ItemIndex[# item_id, ITEMSTATS.WeaponTypeClass];
	if (weapon_class == WEAPON_CLASS.KNIFE || weapon_class == WEAPON_CLASS.MISSILE) return;
	var attacker_stats = network_actor_stats(attacker_id);
	if (is_undefined(attacker_stats) || attacker_stats.Team == victim.stats.Team) return;
	var score_data = oNetworkManager.player_stats[? attacker_id];
	if (is_undefined(score_data)) return;
	var stat_prefix = victim.object_index == oBot ? "Bot_" : "Player_";
	score_data[? stat_prefix + "Hit_shots"] = server_player_stat_value(score_data, stat_prefix + "Hit_shots") + 1;
	score_data[? "Hit_shots"] = server_player_stat_value(score_data, "Hit_shots") + 1;
	if (body_part <= HITBOX.HeadProne) {
		score_data[? stat_prefix + "Headshot_hits"] = server_player_stat_value(score_data, stat_prefix + "Headshot_hits") + 1;
		if (hit_damage >= victim.stats.Health_points) score_data[? stat_prefix + "Headshots"] = server_player_stat_value(score_data, stat_prefix + "Headshots") + 1;
		score_data[? "Headshot_hits"] = server_player_stat_value(score_data, "Headshot_hits") + 1;
		if (hit_damage >= victim.stats.Health_points) score_data[? "Headshots"] = server_player_stat_value(score_data, "Headshots") + 1;
	}
}

function server_reward_actor_kill(attacker_id, victim, item_id, body_part) {
	var attacker_stats = network_actor_stats(attacker_id);
	var team_kill = !is_undefined(attacker_stats) && attacker_stats.Team == victim.stats.Team;
	if (!team_kill) award_damage_assists(victim, attacker_id);
	with (oNetworkManager) {
		if (victim.object_index == oBot) victim.stats.Deaths++;
		else {
			var victim_stats = ds_map_find_value(player_stats, victim.network_id);
			if (!is_undefined(victim_stats)) ds_map_set(victim_stats, "Deaths", server_player_stat_value(victim_stats, "Deaths") + 1);
			if (!is_undefined(victim_stats)) {
				var death_key = "Other_Deaths";
				if (attacker_id >= 0 && attacker_id != 65535 && attacker_id != victim.network_id) {
					death_key = attacker_id >= 256 ? "Bot_Deaths" : "Player_Deaths";
				}
				ds_map_set(victim_stats, death_key, server_player_stat_value(victim_stats, death_key) + 1);
			}
			if (victim.network_id == my_pid) global.game_struct.Match_deaths++;
		}
		if (attacker_id < 0 || attacker_id == victim.network_id || is_undefined(attacker_stats)) return team_kill;
		var reward = global.ItemIndex[# item_id, ITEMSTATS.reward] * MP_REWARD;
		if (attacker_id >= 256) {
			attacker_stats.Money = team_kill ? max(0, attacker_stats.Money - TEAM_KILL_PENALTY) : attacker_stats.Money + reward;
			if (!team_kill) {
				attacker_stats.Kills++;
				var round_index = team_round_wins[TEAM.POLICE] + team_round_wins[TEAM.TERRORIST];
				var bot_kills = variable_struct_exists(attacker_stats, "rating_kills") ? attacker_stats.rating_kills : array_create(MAX_ROUNDS + 1, 0);
				var bot_headshots = variable_struct_exists(attacker_stats, "rating_headshots") ? attacker_stats.rating_headshots : array_create(MAX_ROUNDS + 1, 0);
				bot_kills[round_index]++;
				if (body_part <= HITBOX.HeadProne && server_valid_weapon_id(item_id)) bot_headshots[round_index]++;
				attacker_stats.rating_kills = bot_kills;
				attacker_stats.rating_headshots = bot_headshots;
			}
		} else {
			var actor_score = ds_map_find_value(player_stats, attacker_id);
			if (!is_undefined(actor_score)) {
				var money = server_player_stat_value(actor_score, "Money");
				var previous_money = money;
				money = team_kill ? max(0, money - TEAM_KILL_PENALTY) : money + reward;
				var kill_reward = team_kill ? 0 : max(0, money - previous_money);
				ds_map_set(actor_score, "Money", money);
				attacker_stats.Money = money;
				ds_map_set(actor_score, "Kill_reward", server_player_stat_value(actor_score, "Kill_reward") + kill_reward);
				if (!team_kill) {
					var kill_key = victim.object_index == oBot ? "Bot_Kills" : "Player_Kills";
					ds_map_set(actor_score, kill_key, server_player_stat_value(actor_score, kill_key) + 1);
					ds_map_set(actor_score, "Kills", server_player_stat_value(actor_score, "Kills") + 1);
					attacker_stats.Kills++;
					var round_index = team_round_wins[TEAM.POLICE] + team_round_wins[TEAM.TERRORIST];
					var kills_by_round = actor_score[? "rating_kills"] ?? array_create(MAX_ROUNDS + 1, 0);
					var headshots_by_round = actor_score[? "rating_headshots"] ?? array_create(MAX_ROUNDS + 1, 0);
					kills_by_round[round_index]++;
					if (body_part <= HITBOX.HeadProne && server_valid_weapon_id(item_id)) headshots_by_round[round_index]++;
					actor_score[? "rating_kills"] = kills_by_round;
					actor_score[? "rating_headshots"] = headshots_by_round;
				}
				if (attacker_id == my_pid) {
					global.player_stats.Money = money;
					if (!team_kill) global.game_struct.Match_kills++;
					if (kill_reward > 0 && instance_exists(oDraw) && is_struct(oDraw.money_pos)) {
						damage_indicator("+ " + string(kill_reward), oDraw.money_pos.xx, oDraw.money_pos.yy, MAIN_COLOR, spr_Coin, 0);
					}
				}
			}
		}
		send_stats_broadcast();
	}
	return team_kill;
}

// Původní HIT paket je společný pro hráče a boty; rozšířená jsou pouze ID aktérů a výsledné HP.
function server_broadcast_hit(attacker_id, victim_id, damage, item_id, body_part, impact_pos, hit_spd_mod, aimpunch_modifier, equip_dur, hp_after) {
	with (oNetworkManager) {
		buffer_seek(send_buffer, buffer_seek_start, 0);
		buffer_write(send_buffer, buffer_u8, PACKET.HIT);
		buffer_write(send_buffer, buffer_u32, send_sequence++);
		buffer_write(send_buffer, buffer_u16, attacker_id < 0 ? 65535 : attacker_id);
		buffer_write(send_buffer, buffer_u16, victim_id);
		buffer_write(send_buffer, buffer_f16, damage);
		buffer_write(send_buffer, buffer_u16, item_id);
		buffer_write(send_buffer, buffer_u8, body_part);
		buffer_write(send_buffer, buffer_f16, impact_pos[0]);
		buffer_write(send_buffer, buffer_f16, impact_pos[1]);
		buffer_write(send_buffer, buffer_f16, hit_spd_mod);
		buffer_write(send_buffer, buffer_f16, aimpunch_modifier);
		for (var durability_index = 0; durability_index < 3; durability_index++) buffer_write(send_buffer, buffer_f16, equip_dur[durability_index]);
		buffer_write(send_buffer, buffer_f32, hp_after);
		var client_keys = ds_map_keys_to_array(clients);
		if (!is_array(client_keys)) client_keys = [];
		for (var client_index = 0; client_index < array_length(client_keys); client_index++) sent_server_udp(server_socket, client_keys[client_index], send_buffer);
	}
}

function server_update_health_regeneration() {
	with (oNetworkManager) {
		if (!is_server || round_resolved || !global.healing) return;

		var max_hp = 100;
		var healing_power = max(1, round(max_hp / 50));
		var regen_interval_ms = 1000;
		var regen_delay_ms = 500;
		var player_count = ds_map_size(player_states);
		var pid = ds_map_find_first(player_states);

		for (var player_index = 0; player_index < player_count; player_index++) {
			var player_data = ds_map_find_value(player_states, pid);
			var regen_player = find_network_actor(pid);
			max_hp = instance_exists(regen_player) ? regen_player.stats.Max_health_points : 100;
			healing_power = max(1, round(max_hp / 50));
			var hp = ds_map_find_value(player_data, "hp");

			if (is_undefined(hp)) {
				hp = max_hp;
				ds_map_set(player_data, "hp", hp);
			}

			if (hp > 0 && hp < max_hp) {
				var regen_at = ds_map_find_value(player_data, "hp_regen_at");
				if (is_undefined(regen_at)) {
					regen_at = current_time + regen_delay_ms;
					ds_map_set(player_data, "hp_regen_at", regen_at);
				}

				if (current_time >= regen_at) {
					hp = min(max_hp, hp + healing_power);
					ds_map_set(player_data, "hp", hp);
					ds_map_set(player_data, "hp_regen_at", current_time + regen_interval_ms);

					var player = find_instance_by_network_id(oPlayer, pid);
					if (instance_exists(player)) {
						with (player) {
							stats.Health_points = hp;
							stats.Damage_health_points = hp;
							HPTimer = -1;
						}
					}
				}
			} else if (ds_map_exists(player_data, "hp_regen_at")) {
				ds_map_delete(player_data, "hp_regen_at");
			}

			pid = ds_map_find_next(player_states, pid);
		}
	}
}

function player_death_broadcast(attacker_pid, victim_pid, weapon_id, attacker_name, weapon_name) {
    with (oNetworkManager) {
        buffer_seek(send_buffer, buffer_seek_start, 0);
        buffer_write(send_buffer, buffer_u8, PACKET.PLAYER_DEATH);
        buffer_write(send_buffer, buffer_u32, send_sequence++);
		buffer_write(send_buffer, buffer_u16, attacker_pid < 0 ? 65535 : attacker_pid);
        buffer_write(send_buffer, buffer_u8, victim_pid);
        buffer_write(send_buffer, buffer_u16, weapon_id);
        buffer_write(send_buffer, buffer_string, attacker_name);
        buffer_write(send_buffer, buffer_string, weapon_name);

        var socket_key = ds_map_find_first(clients);
        for (var i = 0; i < ds_map_size(clients); i++) {
            sent_server_udp(server_socket, socket_key, send_buffer);
            socket_key = ds_map_find_next(clients, socket_key);
        }
    }
}

function server_calculate_authoritative_hit(attacker_pid, victim_obj, hitbox_type, impact_pos, weapon_id, penetration_damage, shot_start, allow_server_damage_item = false, projectile_id = -1, damage_source = noone) {
	var result = {
		damage: 0,
		hit_spd_mod: 1,
		aimpunch_modifier: 1,
		equip_dur: [0, 0, 0]
	};

	if (weapon_id < 0 || weapon_id >= ITEM.Total) {
		return result;
	}

	weapon_id = floor(weapon_id);
	penetration_damage = clamp(penetration_damage, 0, 100);

	var item_type = global.ItemIndex[# weapon_id, ITEMSTATS.Type];
	var is_tank_hit = allow_server_damage_item && attacker_pid == -1 && instance_exists(damage_source) && damage_source.object_index == oTank;
	var is_server_laser = allow_server_damage_item && attacker_pid == -1 && (weapon_id == ITEM.red_laser || weapon_id == ITEM.yellow_laser || weapon_id == ITEM.blue_laser);
	if (!is_tank_hit && (weapon_id == ITEM.None || (item_type != "Weapon" && !(allow_server_damage_item && server_valid_server_damage_item(weapon_id)) && !is_server_laser))) {
		return result;
	}

	var victim_pid = victim_obj.network_id;
	var victim_bot = victim_obj.object_index == oBot;
	var armour_id = victim_bot ? victim_obj.ArmourID : server_player_state_value(victim_pid, "armour_id", victim_obj.network_armour_id);
	var helmet_id = victim_bot ? victim_obj.HelmetID : server_player_state_value(victim_pid, "helmet_id", victim_obj.network_helmet_id);
	var shield_id = victim_bot ? victim_obj.ShieldID : server_player_state_value(victim_pid, "shield_id", victim_obj.network_shield_id);
	var armour_dur = victim_bot ? victim_obj.ArmourDurability[0] : server_player_state_value(victim_pid, "armour_dur", victim_obj.network_armour_dur);
	var helmet_dur = victim_bot ? victim_obj.ArmourDurability[1] : server_player_state_value(victim_pid, "helmet_dur", victim_obj.network_helmet_dur);
	var shield_dur = victim_bot ? victim_obj.ArmourDurability[2] : server_player_state_value(victim_pid, "shield_dur", victim_obj.network_shield_dur);

	if (is_tank_hit) {
		result.damage = damage_source.stats.Damage;
		result.hit_spd_mod = 0;
		result.aimpunch_modifier = 1;
		result.equip_dur = [armour_dur, helmet_dur, shield_dur];
		return result;
	}
	var attacker = find_network_actor(attacker_pid);
	var suppressor_id = instance_exists(attacker) && attacker.object_index == oBot
		? attacker.attachments[attacker.WeaponPositionID][ATTACHMENTS.suppressor]
		: server_player_state_value(attacker_pid, "weapon_suppressor", ITEM.None);
	var suppressor_multiplier = 1;
	if (item_type == "Weapon" && suppressor_id != ITEM.None) {
		suppressor_multiplier = global.ItemIndex[# suppressor_id, ITEMSTATS.Defense];
	}

	var attacker_x = server_player_state_value(attacker_pid, "x", shot_start[0]);
	var attacker_y = server_player_state_value(attacker_pid, "y", shot_start[1]);
	if (weapon_id == ITEM.Bomb || weapon_id == ITEM.base_explosion || weapon_id == ITEM.nuclear_explosion
	|| item_type == "Grenade" || item_type == "Landmine" || is_server_laser) {
		attacker_x = shot_start[0];
		attacker_y = shot_start[1];
	}
	var shot_distance = point_distance(attacker_x, attacker_y, impact_pos[0], impact_pos[1]);
	var penetration_power = global.ItemIndex[# weapon_id, ITEMSTATS.PenetrationPower];
	var damage = global.ItemIndex[# weapon_id, ITEMSTATS.Damage] * suppressor_multiplier;
	if (victim_bot && global.ItemIndex[# weapon_id, ITEMSTATS.WeaponTypeClass] == WEAPON_CLASS.KNIFE
	&& apply_stealth_damage(victim_obj)) damage *= STEALTH_DMG_MOD;
	if (item_type == "Weapon" && projectile_id >= 0 && ds_map_exists(oNetworkManager.projectiles_seen, projectile_network_key(attacker_pid, projectile_id))) {
		var projectile_data = ds_map_find_value(oNetworkManager.projectiles_seen, projectile_network_key(attacker_pid, projectile_id));
		damage *= projectile_data.steroids_multiplier;
	}
	damage = damage * (is_server_laser ? 1 : global.ItemIndex[# weapon_id, ITEMSTATS.damage_drop](shot_distance)) / (penetration_damage + 1);

	var aim_punch_modifier = clamp(penetration_power / (penetration_damage + 1), 0, 1);

	var damage_multiplier = 1;
	if (hitbox_type >= HITBOX.LegProne) {
		damage_multiplier = LEG_MULTIPLIER;
	} else if (hitbox_type >= HITBOX.ArmNoWeapon) {
		damage_multiplier = ARM_MULTIPLIER;
	} else if (hitbox_type >= HITBOX.BodyNoWeapon) {
		damage_multiplier = BODY_MULTIPLIER;
		if (armour_dur > 0 && global.ItemIndex[# armour_id, ITEMSTATS.Defense] == 1) {
			damage = damage * penetration_power;
			aim_punch_modifier *= .05;
		}
	} else if (hitbox_type >= HITBOX.Head) {
		damage_multiplier = HEADSHOT_MULTIPLIER;
		if (helmet_dur > 0 && global.ItemIndex[# helmet_id, ITEMSTATS.Defense] == 1) {
			damage = damage* penetration_power;
			aim_punch_modifier *= .05;
		}
	}

	result.aimpunch_modifier = aim_punch_modifier;
	result.hit_spd_mod = 1 - aim_punch_modifier;

	var shield_modifier = 1;
	var victim_weapon_id = victim_bot ? victim_obj.WeaponID[victim_obj.WeaponPositionID] : server_player_state_value(victim_pid, "weapon_id", victim_obj.network_weapon_id);
	var shield_equipped = victim_obj.shield_equip;
	if (victim_weapon_id != ITEM.None && global.ItemIndex[# victim_weapon_id, ITEMSTATS.Type] == "Shield") {
		shield_equipped = true;
	}
	var shield_source_x = shot_start[0];
	var shield_source_y = shot_start[1];
	if (!is_server_laser && instance_exists(attacker) && (item_type == "Weapon"
	|| global.ItemIndex[# weapon_id, ITEMSTATS.WeaponTypeClass] == WEAPON_CLASS.KNIFE)) {
		shield_source_x = attacker.x;
		shield_source_y = attacker.y;
	}
	var shield_blocks = shield_equipped && shield_dur > 0
		&& shield_blocks_hit(victim_obj, shield_source_x, shield_source_y);
	if (shield_blocks) {
		shield_modifier = global.ItemIndex[# shield_id, ITEMSTATS.Defense];
	}

	var final_damage = ceil(damage * damage_multiplier * (global.hard_mode == true ? 2 : 1) * shield_modifier);
	final_damage = clamp(final_damage, 0, server_max_damage_per_hit);
	if (final_damage < 5) {
		result.aimpunch_modifier = 0;
		result.hit_spd_mod = 1;
	}

	if (shield_blocks) {
		shield_dur = max(shield_dur - (final_damage / 50 / global.ItemIndex[# shield_id, ITEMSTATS.Defense]), 0);
	}

	if (hitbox_type > HITBOX.HeadProne) {
		if (armour_dur > 0 && global.ItemIndex[# armour_id, ITEMSTATS.Defense] == 1 && hitbox_type < HITBOX.ArmNoWeapon) {
			armour_dur = max(armour_dur - (final_damage / 50), 0);
		}
	} else if (helmet_dur > 0 && global.ItemIndex[# helmet_id, ITEMSTATS.Defense] == 1) {
		helmet_dur = max(helmet_dur - (final_damage / 50), 0);
	}

	result.damage = final_damage;
	result.equip_dur = [armour_dur, helmet_dur, shield_dur];
	return result;
}

function server_process_hit(attacker_pid, victim_pid, client_damage, hitbox_type, impact_pos, client_hit_spd_mod, client_aimpunch_modifier, client_equip_dur, weapon_id, penetration_damage, shot_start, projectile_id = -1, server_local_authority = false, damage_source = noone) {
    with (oNetworkManager) {
		if (!is_server || round_resolved) return;
		var is_tank_hit = server_local_authority && attacker_pid == -1 && instance_exists(damage_source) && damage_source.object_index == oTank;

        var victim_obj = find_network_actor(victim_pid);
        if (!instance_exists(victim_obj)) return;
		if (victim_obj.stats.Team == TEAM.NONE) return;
		if (victim_obj.object_index == oPlayer) {
			var victim_godmode = victim_pid == my_pid ? global.GodMode
				: server_player_state_value(victim_pid, "godmode", false);
			if (victim_godmode) return;
		}
		if (attacker_pid >= 0) {
			var living_attacker = find_network_actor(attacker_pid);
			if (instance_exists(living_attacker)) {
				if (living_attacker.stats.Team == TEAM.NONE) return;
			} else if (!(server_local_authority && attacker_pid >= 256)) return;
		}

		if (weapon_id != ITEM.Bomb && weapon_id != ITEM.molotov) {
			var attacker_data = ds_map_find_value(player_states, attacker_pid);
			if (!is_undefined(attacker_data)) {
				var attacker_hp = ds_map_find_value(attacker_data, "hp");
				if (!is_undefined(attacker_hp) && attacker_hp <= 0 && projectile_id < 0 && !server_local_authority) return;
			}
		}

        if (!server_validate_hit_projectile(attacker_pid, projectile_id, weapon_id, victim_pid)) {
			var server_laser_hit = server_local_authority && attacker_pid == -1 && (weapon_id == ITEM.red_laser || weapon_id == ITEM.yellow_laser || weapon_id == ITEM.blue_laser);
            if (!(server_local_authority && projectile_id < 0 && server_valid_server_damage_item(weapon_id)) && !server_laser_hit && !is_tank_hit) return;
        }
		
		if (victim_obj.object_index == oBot) {
			server_process_bot_hit(attacker_pid, victim_obj, hitbox_type, impact_pos, weapon_id, penetration_damage, shot_start, projectile_id, server_local_authority, damage_source);
			return;
		}

		var player_data = ds_map_find_value(player_states, victim_pid);
        if (is_undefined(player_data)) {
            player_data = ds_map_create();
            ds_map_add(player_states, victim_pid, player_data);
        }

        var current_hp = ds_map_find_value(player_data, "hp");
        if (is_undefined(current_hp)) {
            current_hp = 100;
        }
        if (current_hp <= 0) return;

		var server_hit = server_calculate_authoritative_hit(attacker_pid, victim_obj, hitbox_type, impact_pos, weapon_id, penetration_damage, shot_start, server_local_authority, projectile_id, damage_source);
		var damage = server_hit.damage;
		var hit_spd_mod = server_hit.hit_spd_mod;
		var aimpunch_modifier = server_hit.aimpunch_modifier;
		var equip_dur = server_hit.equip_dur;
		if (damage <= 0) return;
		server_record_actor_hit(attacker_pid, victim_obj, weapon_id, hitbox_type, damage);
		if (attacker_pid == my_pid && attacker_pid != victim_pid && victim_obj.Visible && !position_under_visible_roof(victim_obj.x, victim_obj.y) && instance_exists(oCrosshair)) {
			oCrosshair.HitMarker = hitbox_type <= HITBOX.HeadProne ? 4 : 0;
		}

		hit_remote_object(damage, victim_obj, hitbox_type, [impact_pos[0], impact_pos[1]], hit_spd_mod, aimpunch_modifier, equip_dur, attacker_pid, weapon_id);

        var new_hp = max(0, current_hp - damage);
        ds_map_set(player_data, "hp", new_hp);
		ds_map_set(player_data, "hp_regen_at", current_time + 500);
        ds_map_set(player_data, "armour_dur", equip_dur[0]);
        ds_map_set(player_data, "helmet_dur", equip_dur[1]);
        ds_map_set(player_data, "shield_dur", equip_dur[2]);
        equipment_sync = true;

        if (instance_exists(victim_obj)) {
            with (victim_obj) {
                stats.Health_points = new_hp;
            }
        }

		server_broadcast_hit(attacker_pid, victim_pid, damage, weapon_id, hitbox_type, impact_pos, hit_spd_mod, aimpunch_modifier, equip_dur, new_hp);

		if (current_hp > 0 && new_hp <= 0) {
			server_release_machine_gun(victim_pid);
			server_drop_disconnected_inventory(player_data, victim_obj.x, victim_obj.y, victim_pid);
			server_reward_actor_kill(attacker_pid, victim_obj, weapon_id, hitbox_type);
			ds_map_set(player_data, "weapon_id", ITEM.None);
			ds_map_set(player_data, "item_use_id", ITEM.None);
			var clear_equipment = ["helmet", "armour", "shield"];
			for (var equipment_index = 0; equipment_index < array_length(clear_equipment); equipment_index++) {
				ds_map_set(player_data, clear_equipment[equipment_index] + "_id", ITEM.None);
				ds_map_set(player_data, clear_equipment[equipment_index] + "_dur", 0);
			}
			ds_map_set(player_data, "primary_id", ITEM.None);
			ds_map_set(player_data, "secondary_id", ITEM.None);
			equipment_sync = true;
			weapon_sync = true;
			server_item_use_broadcast(victim_pid, ITEM.None);

			var attacker_name = ((attacker_pid == -1 || attacker_pid == 65535) && (weapon_id == ITEM.red_laser || weapon_id == ITEM.yellow_laser || weapon_id == ITEM.blue_laser))
				? server_item_display_name(weapon_id) : (is_tank_hit ? "Tank" : server_player_display_name(attacker_pid));
			var weapon_name = is_tank_hit ? "Tank" : server_item_display_name(weapon_id);
			
			// Označ remote obět za mrtvou
		    with (victim_obj) {
		        stats.Health_points = 0;
				if (is_remote) stats.Deaths++;
				network_weapon_id = ITEM.None;
				network_item_use_id = ITEM.None;
				network_helmet_id = ITEM.None;
				network_armour_id = ITEM.None;
				network_shield_id = ITEM.None;
		        death_from_server = true;
                death_attacker_pid = attacker_pid;
                KilledByName = attacker_name;
                KilledByWeapon = weapon_name;
		    }
	
			// Broadcastni všem klientům, že nějaký hráč s victim_pid zemřel
            player_death_broadcast(attacker_pid, victim_pid, weapon_id, attacker_name, weapon_name);
			
			// Umřel host hráč?
		    if (victim_pid == my_pid && instance_exists(victim_obj)) {
		        with (victim_obj) {
		            stats.Health_points = 0;
		            death_from_server = true;
		            death_attacker_pid = attacker_pid;
                    KilledByName = attacker_name;
                    KilledByWeapon = weapon_name;
		        }
		    }

			server_check_round_end();
        }
    }
}

function handle_hit_server(socket_key) {
    with (oNetworkManager) {
        if (!ds_map_exists(clients, socket_key)) return;

        var attacker_pid_claim = buffer_read(receive_buffer, buffer_u16);
        var victim_pid   = buffer_read(receive_buffer, buffer_u16);
        var client_damage = buffer_read(receive_buffer, buffer_f16);
        var projectile_id = buffer_read(receive_buffer, buffer_s32);
        var weapon_id = buffer_read(receive_buffer, buffer_u16);
        var penetration_damage = buffer_read(receive_buffer, buffer_f16);
        var shot_start_x = buffer_read(receive_buffer, buffer_f16);
        var shot_start_y = buffer_read(receive_buffer, buffer_f16);
        var hitbox_type    = buffer_read(receive_buffer, buffer_u8);
        var impact_x     = buffer_read(receive_buffer, buffer_f16);
        var impact_y     = buffer_read(receive_buffer, buffer_f16);
		var client_hit_spd_mod = buffer_read(receive_buffer, buffer_f16);
		var client_aimpunch_modifier = buffer_read(receive_buffer, buffer_f16);
		var client_armour_dur = buffer_read(receive_buffer, buffer_f16);
		var client_helmet_dur = buffer_read(receive_buffer, buffer_f16);
		var client_shield_dur = buffer_read(receive_buffer, buffer_f16);

        var attacker_pid = ds_map_find_value(clients, socket_key);
        if (attacker_pid < 0) {
            attacker_pid = attacker_pid_claim;
        }

        server_process_hit(attacker_pid, victim_pid, client_damage, hitbox_type, [impact_x, impact_y], client_hit_spd_mod, client_aimpunch_modifier, [client_armour_dur, client_helmet_dur, client_shield_dur], weapon_id, penetration_damage, [shot_start_x, shot_start_y], projectile_id);
    }
}

#endregion

#region Granaty, miny a exploze

function handle_grenade_sync_server(socket_key) {
    with (oNetworkManager) {
        if (!ds_map_exists(clients, socket_key)) return;

        var action = buffer_read(receive_buffer, buffer_u8);
		var item_id = ITEM.None

        switch (action) {
            case GRENADE_SYNC_ACTION.REQUEST_MINE:
				item_id = buffer_read(receive_buffer, buffer_u16);
				if (item_id <= ITEM.None || item_id >= ITEM.Total || global.ItemIndex[# item_id, ITEMSTATS.Type] != "Landmine") return;
				var owner_pid = ds_map_find_value(clients, socket_key);
				var owner = find_network_actor(owner_pid);
				if (!instance_exists(owner) || owner.stats.Health_points <= 0) return;
				with (owner) landmine_create(x, y, item_id, id);
			return;
            case GRENADE_SYNC_ACTION.REQUEST_SPAWN:
                var image_id = buffer_read(receive_buffer, buffer_u8);
                var grenade_speed = buffer_read(receive_buffer, buffer_f16);
                var target_x = buffer_read(receive_buffer, buffer_f16);
                var target_y = buffer_read(receive_buffer, buffer_f16);
                item_id = buffer_read(receive_buffer, buffer_u16);
                var throw_move_x = buffer_read(receive_buffer, buffer_f16);
                var throw_move_y = buffer_read(receive_buffer, buffer_f16);

                if (item_id <= ITEM.None || item_id >= ITEM.Total) return;
                if (global.ItemIndex[# item_id, ITEMSTATS.Type] != "Grenade") return;
                var max_throw_move = MOVE_SPD * 2 / game_get_speed(gamespeed_fps);
                throw_move_x = clamp(throw_move_x, -max_throw_move, max_throw_move);
                throw_move_y = clamp(throw_move_y, -max_throw_move, max_throw_move);

                var owner_pid = ds_map_find_value(clients, socket_key);
                var owner = find_network_actor(owner_pid);
                if (!instance_exists(owner)) return;

                with (owner) {
                    var spawn_x = x;
                    var spawn_y = y;
                    if (instance_exists(Weapon)) {
                        spawn_x = Weapon.x + lengthdir_x(WeaponDistance / 2, RotationAngle);
                        spawn_y = Weapon.y + lengthdir_y(WeaponDistance / 2, RotationAngle);
                    }
                    create_grenade(spawn_x, spawn_y, image_id, grenade_speed, target_x, target_y, item_id, id, throw_move_x, throw_move_y);
                }
            break;
        }
    }
}

function server_grenade_spawn_broadcast(grenade_inst, target_socket = "") {
    with (oNetworkManager) {
        if (!is_server || !instance_exists(grenade_inst)) return;

        buffer_seek(send_buffer, buffer_seek_start, 0);
        buffer_write(send_buffer, buffer_u8, PACKET.GRENADE_SYNC);
        buffer_write(send_buffer, buffer_u32, send_sequence++);
        buffer_write(send_buffer, buffer_u8, GRENADE_SYNC_ACTION.SPAWN);
        buffer_write(send_buffer, buffer_u16, grenade_inst.network_id);
        buffer_write(send_buffer, buffer_u16, grenade_inst.network_owner_pid);
        buffer_write(send_buffer, buffer_f16, grenade_inst.x);
        buffer_write(send_buffer, buffer_f16, grenade_inst.y);
        buffer_write(send_buffer, buffer_f16, grenade_inst.stats.Direction);
        buffer_write(send_buffer, buffer_f16, grenade_inst.stats.Speed);
        buffer_write(send_buffer, buffer_u8, grenade_inst.image_index);
        buffer_write(send_buffer, buffer_u16, grenade_inst.stats.Item_id);
        buffer_write(send_buffer, buffer_string, grenade_inst.stats.Owner_name);
		buffer_write(send_buffer, buffer_f16, grenade_inst.z);
		buffer_write(send_buffer, buffer_f16, grenade_inst.zspeed);
		buffer_write(send_buffer, buffer_f16, grenade_inst.ExplodeTimer);
		buffer_write(send_buffer, buffer_f16, grenade_inst.ExplosionTimer);
		buffer_write(send_buffer, buffer_bool, grenade_inst.stuck);
		var stuck_actor = grenade_inst.stuck_to;
		buffer_write(send_buffer, buffer_u16, instance_exists(stuck_actor) && (stuck_actor.object_index == oPlayer || stuck_actor.object_index == oBot) ? stuck_actor.network_id : 65535);
		buffer_write(send_buffer, buffer_f16, grenade_inst.stuck_offset_x);
		buffer_write(send_buffer, buffer_f16, grenade_inst.stuck_offset_y);

        var socket_key = ds_map_find_first(clients);
        for (var i = 0; i < ds_map_size(clients); i++) {
            if (target_socket == "" || target_socket == socket_key) sent_server_udp(server_socket, socket_key, send_buffer);
            socket_key = ds_map_find_next(clients, socket_key);
        }
    }
}

function server_grenade_explosion_broadcast(grenade_inst) {
    with (oNetworkManager) {
        if (!is_server || !instance_exists(grenade_inst)) return;
        if (grenade_inst.grenade_explosion_broadcasted) return;

        grenade_inst.grenade_explosion_broadcasted = true;

        buffer_seek(send_buffer, buffer_seek_start, 0);
        buffer_write(send_buffer, buffer_u8, PACKET.GRENADE_SYNC);
        buffer_write(send_buffer, buffer_u32, send_sequence++);
        buffer_write(send_buffer, buffer_u8, GRENADE_SYNC_ACTION.EXPLODE);
        buffer_write(send_buffer, buffer_u16, grenade_inst.network_id);
        buffer_write(send_buffer, buffer_f16, grenade_inst.x);
        buffer_write(send_buffer, buffer_f16, grenade_inst.y);
        buffer_write(send_buffer, buffer_u16, grenade_inst.stats.Item_id);
        buffer_write(send_buffer, buffer_f16, global.ItemIndex[# grenade_inst.stats.Item_id, ITEMSTATS.Damage]);

        var socket_key = ds_map_find_first(clients);
        for (var i = 0; i < ds_map_size(clients); i++) {
            sent_server_udp(server_socket, socket_key, send_buffer);
            socket_key = ds_map_find_next(clients, socket_key);
        }
    }
}

function server_molotov_state_broadcast() {
	with(oNetworkManager){
		if(!is_server || ds_map_size(clients) <= 0) return;

		var active_impacts = [];
		var impact_total = instance_number(oMolotovImpact);
		for(var impact_i = 0; impact_i < impact_total; impact_i++){
			var impact = instance_find(oMolotovImpact, impact_i);
			if(instance_exists(impact) && impact.can_damage && impact.network_id >= 0){
				array_push(active_impacts, impact);
				if(array_length(active_impacts) >= 255) break;
			}
		}

		var active_count = array_length(active_impacts);
		if(active_count <= 0) return;

		buffer_seek(send_buffer, buffer_seek_start, 0);
		buffer_write(send_buffer, buffer_u8, PACKET.GRENADE_SYNC);
		buffer_write(send_buffer, buffer_u32, send_sequence++);
		buffer_write(send_buffer, buffer_u8, GRENADE_SYNC_ACTION.MOLOTOV_STATE);
		buffer_write(send_buffer, buffer_u8, active_count);

		for(var state_i = 0; state_i < active_count; state_i++){
			var state_impact = active_impacts[state_i];
			buffer_write(send_buffer, buffer_u16, state_impact.network_id);
			buffer_write(send_buffer, buffer_f16, state_impact.x);
			buffer_write(send_buffer, buffer_f16, state_impact.y);
			buffer_write(send_buffer, buffer_f16, state_impact.age);
		}

		var socket_key = ds_map_find_first(clients);
		for(var client_i = 0; client_i < ds_map_size(clients); client_i++){
			sent_server_udp(server_socket, socket_key, send_buffer);
			socket_key = ds_map_find_next(clients, socket_key);
		}
	}
}

function server_send_mine_state(mine, target_socket = "") {
	with (oNetworkManager) {
		buffer_seek(send_buffer, buffer_seek_start, 0);
		buffer_write(send_buffer, buffer_u8, PACKET.GRENADE_SYNC);
		buffer_write(send_buffer, buffer_u32, send_sequence++);
		buffer_write(send_buffer, buffer_u8, GRENADE_SYNC_ACTION.MINE_STATE);
		buffer_write(send_buffer, buffer_u16, mine.network_id);
		buffer_write(send_buffer, buffer_u16, mine.network_owner_pid);
		buffer_write(send_buffer, buffer_f32, mine.x);
		buffer_write(send_buffer, buffer_f32, mine.y);
		buffer_write(send_buffer, buffer_u16, mine.stats.Item_id);
		buffer_write(send_buffer, buffer_f16, mine.image_angle);
		buffer_write(send_buffer, buffer_bool, mine.explode);
		buffer_write(send_buffer, buffer_f16, mine.image_timer);
		buffer_write(send_buffer, buffer_f16, mine.alpha_timer);
		var client_keys = ds_map_keys_to_array(clients);
		if (!is_array(client_keys)) client_keys = [];
		for (var client_index = 0; client_index < array_length(client_keys); client_index++) {
			if (target_socket == "" || target_socket == client_keys[client_index]) sent_server_udp(server_socket, client_keys[client_index], send_buffer);
		}
	}
}

function server_remove_grenade(grenade_inst) {
	with (oNetworkManager) {
		buffer_seek(send_buffer, buffer_seek_start, 0);
		buffer_write(send_buffer, buffer_u8, PACKET.GRENADE_SYNC);
		buffer_write(send_buffer, buffer_u32, send_sequence++);
		buffer_write(send_buffer, buffer_u8, GRENADE_SYNC_ACTION.REMOVE);
		buffer_write(send_buffer, buffer_u16, grenade_inst.network_id);
		var client_keys = ds_map_keys_to_array(clients);
		if (!is_array(client_keys)) client_keys = [];
		for (var client_index = 0; client_index < array_length(client_keys); client_index++) sent_server_udp(server_socket, client_keys[client_index], send_buffer);
	}
}

function server_send_grenade_snapshots(target_socket = "") {
	var grenade_keys = ds_map_keys_to_array(oNetworkManager.grenade_registry);
	if (!is_array(grenade_keys)) grenade_keys = [];
	var active_ids = [];
	for (var grenade_index = 0; grenade_index < array_length(grenade_keys); grenade_index++) {
		var grenade_inst = ds_map_find_value(oNetworkManager.grenade_registry, grenade_keys[grenade_index]);
		if (!instance_exists(grenade_inst)) continue;
		array_push(active_ids, grenade_inst.network_id);
		if (grenade_inst.object_index == oLandMine) server_send_mine_state(grenade_inst, target_socket);
		else server_grenade_spawn_broadcast(grenade_inst, target_socket);
	}
	for (var impact_index = 0; impact_index < instance_number(oMolotovImpact); impact_index++) {
		var impact = instance_find(oMolotovImpact, impact_index);
		if (impact.can_damage && impact.network_id >= 0) array_push(active_ids, impact.network_id);
	}
	with (oNetworkManager) {
		buffer_seek(send_buffer, buffer_seek_start, 0);
		buffer_write(send_buffer, buffer_u8, PACKET.GRENADE_SYNC);
		buffer_write(send_buffer, buffer_u32, send_sequence++);
		buffer_write(send_buffer, buffer_u8, GRENADE_SYNC_ACTION.ROSTER);
		buffer_write(send_buffer, buffer_u16, array_length(active_ids));
		for (var active_index = 0; active_index < array_length(active_ids); active_index++) buffer_write(send_buffer, buffer_u16, active_ids[active_index]);
		var client_keys = ds_map_keys_to_array(clients);
		if (!is_array(client_keys)) client_keys = [];
		for (var client_index = 0; client_index < array_length(client_keys); client_index++) {
			if (target_socket == "" || target_socket == client_keys[client_index]) sent_server_udp(server_socket, client_keys[client_index], send_buffer);
		}
	}
}

function server_explosion_visual_broadcast(projectile_id, pos_x, pos_y, item_id, explosion_damage, owner_id = -1) {
	with (oNetworkManager) {
		buffer_seek(send_buffer, buffer_seek_start, 0);
		buffer_write(send_buffer, buffer_u8, PACKET.GRENADE_SYNC);
		buffer_write(send_buffer, buffer_u32, send_sequence++);
		buffer_write(send_buffer, buffer_u8, GRENADE_SYNC_ACTION.PROJECTILE_EXPLODE);
		buffer_write(send_buffer, buffer_s32, projectile_id);
		buffer_write(send_buffer, buffer_u16, owner_id < 0 ? 65535 : owner_id);
		buffer_write(send_buffer, buffer_f32, pos_x);
		buffer_write(send_buffer, buffer_f32, pos_y);
		buffer_write(send_buffer, buffer_u16, item_id);
		buffer_write(send_buffer, buffer_f32, explosion_damage);
		var client_keys = ds_map_keys_to_array(clients);
		if (!is_array(client_keys)) client_keys = [];
		for (var client_index = 0; client_index < array_length(client_keys); client_index++) sent_server_udp(server_socket, client_keys[client_index], send_buffer);
	}
}

#endregion

#region Bomba a rukojmi

function handle_bomb_sync_server(socket_key) {
	with (oNetworkManager) {
		var action = buffer_read(receive_buffer, buffer_u8);
		if (action != BOMB_SYNC_ACTION.REQUEST_PLANT || !ds_map_exists(clients, socket_key)) return;

		var planter_pid = ds_map_find_value(clients, socket_key);
		var plant_x = buffer_read(receive_buffer, buffer_f16);
		var plant_y = buffer_read(receive_buffer, buffer_f16);
		server_process_bomb_plant(planter_pid, plant_x, plant_y);
	}
}

function server_process_bomb_plant(planter_pid, plant_x, plant_y) {
	if (!IS_NET || !oNetworkManager.is_server || global.bomb_planted || oNetworkManager.round_resolved) return false;
	if (!layer_exists("ItemsO")) return false;

	var planter = find_instance_by_network_id(oPlayer, planter_pid);
	if (!instance_exists(planter) || planter.stats.Team != TEAM.TERRORIST || planter.stats.Health_points <= 0) return false;
	if (point_distance(planter.x, planter.y, plant_x, plant_y) > 64) return false;
	if (!position_in_bomb_area(planter.x, planter.y) || !position_in_bomb_area(plant_x, plant_y)) return false;

	var equipped_item = ITEM.None;
	if (planter.is_local) {
		equipped_item = global.Inventory[# planter.item_use_position, INDEX.slot_id];
	} else {
		equipped_item = server_player_state_value(planter_pid, "item_use_id", ITEM.None);
	}
	if (equipped_item != ITEM.Bomb) return false;

	global.bomb_planter_pid = planter_pid;
	var bomb = instance_create_layer(plant_x, plant_y, "ItemsO", oBomb);
	bomb.image_angle = irandom(359);
	planter.planting = false;
	planter.planting_value = 0;
	server_bomb_plant_broadcast(planter_pid, bomb);
	spawn_bomb_police(plant_x, plant_y);
	return true;
}

function server_bomb_plant_broadcast(planter_pid, bomb) {
	with (oNetworkManager) {
		if (!is_server || !instance_exists(bomb)) return;

		buffer_seek(send_buffer, buffer_seek_start, 0);
		buffer_write(send_buffer, buffer_u8, PACKET.BOMB_SYNC);
		buffer_write(send_buffer, buffer_u32, send_sequence++);
		buffer_write(send_buffer, buffer_u8, BOMB_SYNC_ACTION.PLANTED);
		buffer_write(send_buffer, buffer_u8, planter_pid);
		buffer_write(send_buffer, buffer_f16, bomb.x);
		buffer_write(send_buffer, buffer_f16, bomb.y);
		buffer_write(send_buffer, buffer_u32, global.bomb_timer);
		buffer_write(send_buffer, buffer_u16, round(bomb.image_angle));

		var socket_key = ds_map_find_first(clients);
		for (var client_index = 0; client_index < ds_map_size(clients); client_index++) {
			sent_server_udp(server_socket, socket_key, send_buffer);
			socket_key = ds_map_find_next(clients, socket_key);
		}
	}
}

function server_process_airplane_bomb_spawn(missile_inst, airplane_inst) {
    with (oNetworkManager) {
        if (!is_server || !instance_exists(missile_inst)) return;

        if (missile_inst.network_id < 0) {
            missile_inst.network_id = compute_airplane_network_id();
        }

        missile_inst.network_authority = true;
        missile_inst.network_visual_only = false;

        buffer_seek(send_buffer, buffer_seek_start, 0);
        buffer_write(send_buffer, buffer_u8, PACKET.AIRPLANE_SYNC);
        buffer_write(send_buffer, buffer_u32, send_sequence++);
        buffer_write(send_buffer, buffer_u8, AIRPLANE_SYNC_ACTION.BOMB_SPAWN);
        buffer_write(send_buffer, buffer_u16, missile_inst.network_id);
        buffer_write(send_buffer, buffer_u16, instance_exists(airplane_inst) ? airplane_inst.network_id : 65535);
        buffer_write(send_buffer, buffer_f16, missile_inst.x);
        buffer_write(send_buffer, buffer_f16, missile_inst.y);
        buffer_write(send_buffer, buffer_u16, missile_inst.stats.Item_id);
        buffer_write(send_buffer, buffer_f16, missile_inst.stats.Damage);

        var socket_key = ds_map_find_first(clients);
        for (var i = 0; i < ds_map_size(clients); i++) {
            sent_server_udp(server_socket, socket_key, send_buffer);
            socket_key = ds_map_find_next(clients, socket_key);
        }
    }
}

function server_process_airplane_bomb_explode(missile_inst) {
    with (oNetworkManager) {
        if (!is_server || !instance_exists(missile_inst) || missile_inst.bomb_explosion_broadcasted) return;

        missile_inst.bomb_explosion_broadcasted = true;
        var exp_pos = [missile_inst.x, missile_inst.y];

        buffer_seek(send_buffer, buffer_seek_start, 0);
        buffer_write(send_buffer, buffer_u8, PACKET.AIRPLANE_SYNC);
        buffer_write(send_buffer, buffer_u32, send_sequence++);
        buffer_write(send_buffer, buffer_u8, AIRPLANE_SYNC_ACTION.BOMB_EXPLODE);
        buffer_write(send_buffer, buffer_u16, missile_inst.network_id);
        buffer_write(send_buffer, buffer_f16, exp_pos[0]);
        buffer_write(send_buffer, buffer_f16, exp_pos[1]);
        buffer_write(send_buffer, buffer_u16, missile_inst.stats.Item_id);
        buffer_write(send_buffer, buffer_f16, missile_inst.stats.Damage);

        var socket_key = ds_map_find_first(clients);
        for (var i = 0; i < ds_map_size(clients); i++) {
            sent_server_udp(server_socket, socket_key, send_buffer);
            socket_key = ds_map_find_next(clients, socket_key);
        }
    }
}

// Point coordinates identify the room marker, without a separate network registry.
function server_send_interest_hostages(socket_key = "", following_only = false) {
	if (!IS_NET || !oNetworkManager.is_server) return;
	with (oInterestPoint) {
		update_interest();
		if (interest_hostage != noone) instance_activate_object(interest_hostage);
		var hostage = interest_hostage;
		if (following_only && (!instance_exists(hostage) || !hostage.rescuing)) continue;
		var hostage_alive = instance_exists(hostage);
		var point_x = x;
		var point_y = y;
		with (oNetworkManager) {
			buffer_seek(send_buffer, buffer_seek_start, 0);
			buffer_write(send_buffer, buffer_u8, PACKET.HOSTAGE_SYNC);
			buffer_write(send_buffer, buffer_u32, send_sequence++);
			buffer_write(send_buffer, buffer_u8, HOSTAGE_SYNC_ACTION.STATE);
			buffer_write(send_buffer, buffer_f32, point_x);
			buffer_write(send_buffer, buffer_f32, point_y);
			buffer_write(send_buffer, buffer_bool, hostage_alive);
			if (hostage_alive) {
				buffer_write(send_buffer, buffer_f32, hostage.x);
				buffer_write(send_buffer, buffer_f32, hostage.y);
				buffer_write(send_buffer, buffer_f16, hostage.image_angle);
				buffer_write(send_buffer, buffer_bool, hostage.rescue_completed);
				var rescuer_pid = hostage.rescuing && instance_exists(hostage.rescuing_player)
					? hostage.rescuing_player.network_id : 255;
				buffer_write(send_buffer, buffer_u8, rescuer_pid);
			}
			if (socket_key != "") sent_server_udp(server_socket, socket_key, send_buffer);
			else {
				var client_key = ds_map_find_first(clients);
				for (var client_index = 0; client_index < ds_map_size(clients); client_index++) {
					sent_server_udp(server_socket, client_key, send_buffer);
					client_key = ds_map_find_next(clients, client_key);
				}
			}
		}
	}
}

function server_hostage_taken_broadcast(hostage, rescuer_pid) {
	with (oNetworkManager) {
		if (!is_server || !instance_exists(hostage)) return;

		buffer_seek(send_buffer, buffer_seek_start, 0);
		buffer_write(send_buffer, buffer_u8, PACKET.HOSTAGE_SYNC);
		buffer_write(send_buffer, buffer_u32, send_sequence++);
		buffer_write(send_buffer, buffer_u8, HOSTAGE_SYNC_ACTION.TAKEN);
		buffer_write(send_buffer, buffer_f32, hostage.interest_point.x);
		buffer_write(send_buffer, buffer_f32, hostage.interest_point.y);
		buffer_write(send_buffer, buffer_u8, rescuer_pid);

		var socket_key = ds_map_find_first(clients);
		for (var i = 0; i < ds_map_size(clients); i++) {
			sent_server_udp(server_socket, socket_key, send_buffer);
			socket_key = ds_map_find_next(clients, socket_key);
		}
	}
}

function server_hostage_damage_broadcast(hostage, particle_count, body_part, impact_x, impact_y, spray_dir) {
	with (oNetworkManager) {
		if (!is_server || !instance_exists(hostage)) return;

		buffer_seek(send_buffer, buffer_seek_start, 0);
		buffer_write(send_buffer, buffer_u8, PACKET.HOSTAGE_SYNC);
		buffer_write(send_buffer, buffer_u32, send_sequence++);
		buffer_write(send_buffer, buffer_u8, HOSTAGE_SYNC_ACTION.DAMAGE);
		buffer_write(send_buffer, buffer_f32, hostage.interest_point.x);
		buffer_write(send_buffer, buffer_f32, hostage.interest_point.y);
		buffer_write(send_buffer, buffer_u8, particle_count);
		buffer_write(send_buffer, buffer_u8, body_part);
		buffer_write(send_buffer, buffer_f16, impact_x);
		buffer_write(send_buffer, buffer_f16, impact_y);
		buffer_write(send_buffer, buffer_f16, spray_dir);

		var socket_key = ds_map_find_first(clients);
		for (var i = 0; i < ds_map_size(clients); i++) {
			sent_server_udp(server_socket, socket_key, send_buffer);
			socket_key = ds_map_find_next(clients, socket_key);
		}
	}
}

function server_update_defusing() {
	with (oNetworkManager) {
		if (!is_server || round_resolved || oDraw.bomb_detonation_pending) return;

		var bomb = instance_find(oBomb, 0);
		var player_count = ds_map_size(player_states);
		var pid = ds_map_find_first(player_states);
		var defuse_step = (delta_time / 1000000) * game_get_speed(gamespeed_fps);

		for (var i = 0; i < player_count; i++) {
			var player_data = ds_map_find_value(player_states, pid);
			var player = find_instance_by_network_id(oPlayer, pid);
			var state = ds_map_find_value(player_data, "state");
			var target = ds_map_find_value(player_data, "defusing_target");
			if (is_undefined(state)) state = 0;
			if (is_undefined(target)) target = DEFUSE_TARGET.NONE;

			var hostage = noone;
			if (instance_exists(player)) {
				hostage = find_nearest_available_hostage(player.x, player.y);
			}

			var wants_to_defuse = (state & PLAYER_FLAGS.DEFUSING) != 0;
			var valid_player = wants_to_defuse
				&& instance_exists(player)
				&& player.stats.Team == TEAM.POLICE
				&& player.stats.Health_points > 0;
			var valid_bomb = valid_player
				&& target == DEFUSE_TARGET.BOMB
				&& global.bomb_planted
				&& instance_exists(bomb)
				&& point_distance(player.x, player.y, bomb.x, bomb.y) <= HOSTAGE_RANGE / 2;
			var valid_hostage = valid_player
				&& target == DEFUSE_TARGET.HOSTAGE
				&& instance_exists(hostage)
				&& !hostage.rescuing && !hostage.rescue_completed
				&& point_distance(player.x, player.y, hostage.x, hostage.y) <= HOSTAGE_RANGE;

			if (valid_bomb || valid_hostage) {
				var has_defuse_kit = ds_map_find_value(player_data, "defuse_has_kit");
				if (is_undefined(has_defuse_kit)) has_defuse_kit = false;
				var defuse_max = valid_bomb ? DEFUSE_TIME * (has_defuse_kit ? 1 : 2) : DEFUSE_TIME;
				var defuse_time = ds_map_find_value(player_data, "defusing_time");
				if (is_undefined(defuse_time)) defuse_time = 0;
				defuse_time = min(defuse_max, defuse_time + defuse_step);

				if ((state & PLAYER_FLAGS.RELOADING) != 0) state -= PLAYER_FLAGS.RELOADING;
				ds_map_set(player_data, "weapon_reloading", false);
				ds_map_set(player_data, "weapon_reload_until", -1);
				ds_map_set(player_data, "defusing_time", defuse_time);
				ds_map_set(player_data, "defusing_max", defuse_max);
				ds_map_set(player_data, "state", state);
				
				if(valid_hostage == false && valid_bomb == true){
					if(player.defusing_time <= 1){
						play_sound(player.x, player.y, snd_Defusing);	
					}
				}

				player.network_bit_state = state;
				player.defusing = true;
				player.defusing_target = target;
				player.defusing_time = defuse_time;
				player.defusing_max = defuse_max;
				player.Reloading = false;
				player.ReloadTime = 0;
				

				if (defuse_time >= defuse_max) {
					if ((state & PLAYER_FLAGS.DEFUSING) != 0) state -= PLAYER_FLAGS.DEFUSING;
					ds_map_set(player_data, "state", state);
					ds_map_set(player_data, "defusing_time", 0);
					ds_map_set(player_data, "defusing_target", DEFUSE_TARGET.NONE);
					player.network_bit_state = state;
					player.defusing = false;
					player.defusing_time = 0;
					player.defusing_target = DEFUSE_TARGET.NONE;

					if (valid_hostage) {
						hostage.rescuing = true;
						hostage.rescuing_player = player;
						server_hostage_taken_broadcast(hostage, pid);
					} else {
						if (instance_exists(oGameController)) oGameController.bomb_defused = true;
						global.bomb_planted = false;
						global.bomb_timer = 0;
						global.bomb_planter_pid = -1;
						with (oBomb) instance_destroy();
						round_end("Win", TEAM.POLICE);
						return;
					}
				}
			} else {
				if ((state & PLAYER_FLAGS.DEFUSING) != 0) state -= PLAYER_FLAGS.DEFUSING;
				ds_map_set(player_data, "state", state);
				ds_map_set(player_data, "defusing_time", 0);
				ds_map_set(player_data, "defusing_max", DEFUSE_TIME);
				ds_map_set(player_data, "defusing_target", DEFUSE_TARGET.NONE);

				if (instance_exists(player)) {
					player.network_bit_state = state;
					player.defusing = false;
					player.defusing_time = 0;
					player.defusing_max = DEFUSE_TIME;
					player.defusing_target = DEFUSE_TARGET.NONE;
				}
			}

			pid = ds_map_find_next(player_states, pid);
		}
	}
}

#endregion

#region Kulomety

function handle_machine_gun_sync_server(socket_key) {
	with (oNetworkManager) {
		if (!ds_map_exists(clients, socket_key)) return;

		var action = buffer_read(receive_buffer, buffer_u8);
		var gun_x = buffer_read(receive_buffer, buffer_f16);
		var gun_y = buffer_read(receive_buffer, buffer_f16);
		var pid = ds_map_find_value(clients, socket_key);

		if (action == MACHINE_GUN_SYNC_ACTION.REQUEST_MOUNT) {
			server_mount_machine_gun(pid, gun_x, gun_y);
		} else if (action == MACHINE_GUN_SYNC_ACTION.REQUEST_DISMOUNT) {
			var gun = find_machine_gun_at(gun_x, gun_y);
			if (instance_exists(gun) && gun.operator_pid == pid) server_release_machine_gun(pid);
		}
	}
}

function server_mount_machine_gun(pid, gun_x, gun_y) {
	with (oNetworkManager) {
		if (!is_server) return false;

		var gun = find_machine_gun_at(gun_x, gun_y);
		var player = find_instance_by_network_id(oPlayer, pid);
		if (!instance_exists(gun) || !instance_exists(player)) return false;
		if (instance_exists(gun.stats.Object) || gun.operator_pid >= 0) return false;
		if (instance_exists(find_machine_gun_by_pid(pid))) return false;
		if (player.stats.Health_points <= 0 || player.moving_state != STATES_PLAYER.none_state) return false;
		if (point_distance(player.x, player.y, gun.x, gun.y) > 160) return false;

		var player_data = server_get_player_state(pid);
		var primary_id = ds_map_find_value(player_data, "primary_id");
		if (pid == my_pid) primary_id = global.Inventory[# OtherSlot.Primary, INDEX.slot_id];
		if (is_undefined(primary_id)) primary_id = ds_map_find_value(player_data, "weapon_id");
		if (!is_undefined(primary_id) && primary_id != ITEM.None) return false;

		gun.operator_pid = pid;
		gun.stats.Object = player;
		var mount_pos = local_to_world(0, 96, gun.image_angle, gun);

		if (pid == my_pid) {
			mount_local_player_to_machine_gun(player, gun);
		} else {
			player.x = mount_pos[0];
			player.y = mount_pos[1];
			player.target_x = player.x;
			player.target_y = player.y;
			player.moving_state = STATES_PLAYER.machine_gun_state;
			player.network_moving_state = STATES_PLAYER.machine_gun_state;
			player.network_weapon_id = ITEM.basic_machine_gun;
			player.network_scope = gun.stats.Slot_scope;
			player.network_barrel = gun.stats.Slot_barrel;
			player.network_grip = gun.stats.Slot_grip;
			player.network_suppressor = gun.stats.Slot_suppressor;
		}

		ds_map_set(player_data, "x", mount_pos[0]);
		ds_map_set(player_data, "y", mount_pos[1]);
		ds_map_set(player_data, "moving_state", STATES_PLAYER.machine_gun_state);
		ds_map_set(player_data, "active_weapon_slot", OtherSlot.Primary);
		ds_map_set(player_data, "weapon_id", ITEM.basic_machine_gun);
		ds_map_set(player_data, "weapon_scope", gun.stats.Slot_scope);
		ds_map_set(player_data, "weapon_barrel", gun.stats.Slot_barrel);
		ds_map_set(player_data, "weapon_grip", gun.stats.Slot_grip);
		ds_map_set(player_data, "weapon_suppressor", gun.stats.Slot_suppressor);
		ds_map_set(player_data, "weapon_ammo", gun.stats.Ammo);
		ds_map_set(player_data, "weapon_clip_ammo", gun.stats.Clip_ammo);
		ds_map_set(player_data, "primary_id", ITEM.basic_machine_gun);
		ds_map_set(player_data, "primary_ammo", gun.stats.Ammo);
		ds_map_set(player_data, "primary_clip_ammo", gun.stats.Clip_ammo);

		server_machine_gun_state_broadcast(gun);
		return true;
	}
	return false;
}

function server_release_machine_gun(pid) {
	with (oNetworkManager) {
		if (!is_server) return false;
		var gun = find_machine_gun_by_pid(pid);
		if (!instance_exists(gun)) return false;

		var player = find_instance_by_network_id(oPlayer, pid);
		var player_data = server_get_player_state(pid);
		var ammo = ds_map_find_value(player_data, "weapon_ammo");
		var clip_ammo = ds_map_find_value(player_data, "weapon_clip_ammo");
		if (!is_undefined(ammo)) gun.stats.Ammo = max(0, ammo);
		if (!is_undefined(clip_ammo)) gun.stats.Clip_ammo = max(0, clip_ammo);

		if (pid == my_pid && instance_exists(player)) {
			dismount_local_player_from_machine_gun(player, gun);
		} else if (instance_exists(player)) {
			player.moving_state = STATES_PLAYER.none_state;
			player.network_moving_state = STATES_PLAYER.none_state;
			player.network_weapon_id = ITEM.None;
		}

		gun.stats.Object = noone;
		gun.operator_pid = -1;
		ds_map_set(player_data, "moving_state", STATES_PLAYER.none_state);
		ds_map_set(player_data, "weapon_id", ITEM.None);
		ds_map_set(player_data, "weapon_ammo", 0);
		ds_map_set(player_data, "weapon_clip_ammo", 0);
		ds_map_set(player_data, "primary_id", ITEM.None);
		ds_map_set(player_data, "primary_ammo", 0);
		ds_map_set(player_data, "primary_clip_ammo", 0);

		server_machine_gun_state_broadcast(gun);
		return true;
	}
	return false;
}

function server_machine_gun_state_broadcast(gun, socket_key = "") {
	with (oNetworkManager) {
		if (!is_server || !instance_exists(gun)) return;

		buffer_seek(send_buffer, buffer_seek_start, 0);
		buffer_write(send_buffer, buffer_u8, PACKET.MACHINE_GUN_SYNC);
		buffer_write(send_buffer, buffer_u32, send_sequence++);
		buffer_write(send_buffer, buffer_u8, MACHINE_GUN_SYNC_ACTION.STATE);
		buffer_write(send_buffer, buffer_f16, gun.x);
		buffer_write(send_buffer, buffer_f16, gun.y);
		buffer_write(send_buffer, buffer_f16, gun.image_angle);
		buffer_write(send_buffer, buffer_s32, gun.operator_pid);
		buffer_write(send_buffer, buffer_u16, max(0, gun.stats.Ammo));
		buffer_write(send_buffer, buffer_u16, max(0, gun.stats.Clip_ammo));
		buffer_write(send_buffer, buffer_u8, gun.stats.Slot_scope);
		buffer_write(send_buffer, buffer_u8, gun.stats.Slot_barrel);
		buffer_write(send_buffer, buffer_u8, gun.stats.Slot_grip);
		buffer_write(send_buffer, buffer_u8, gun.stats.Slot_suppressor);

		if (socket_key != "") {
			sent_server_udp(server_socket, socket_key, send_buffer);
			return;
		}

		var key = ds_map_find_first(clients);
		for (var i = 0; i < ds_map_size(clients); i++) {
			sent_server_udp(server_socket, key, send_buffer);
			key = ds_map_find_next(clients, key);
		}
	}
}

function server_machine_gun_ammo_changed(pid, ammo, clip_ammo) {
	with (oNetworkManager) {
		var gun = find_machine_gun_by_pid(pid);
		if (!instance_exists(gun)) return;
		gun.stats.Ammo = max(0, ammo);
		gun.stats.Clip_ammo = max(0, clip_ammo);
		var player_data = server_get_player_state(pid);
		ds_map_set(player_data, "weapon_ammo", gun.stats.Ammo);
		ds_map_set(player_data, "weapon_clip_ammo", gun.stats.Clip_ammo);
		ds_map_set(player_data, "primary_ammo", gun.stats.Ammo);
		ds_map_set(player_data, "primary_clip_ammo", gun.stats.Clip_ammo);

		buffer_seek(send_buffer, buffer_seek_start, 0);
		buffer_write(send_buffer, buffer_u8, PACKET.MACHINE_GUN_SYNC);
		buffer_write(send_buffer, buffer_u32, send_sequence++);
		buffer_write(send_buffer, buffer_u8, MACHINE_GUN_SYNC_ACTION.AMMO);
		buffer_write(send_buffer, buffer_f16, gun.x);
		buffer_write(send_buffer, buffer_f16, gun.y);
		buffer_write(send_buffer, buffer_u16, gun.stats.Ammo);
		buffer_write(send_buffer, buffer_u16, gun.stats.Clip_ammo);

		var key = ds_map_find_first(clients);
		for (var i = 0; i < ds_map_size(clients); i++) {
			sent_server_udp(server_socket, key, send_buffer);
			key = ds_map_find_next(clients, key);
		}
	}
}

function server_send_machine_gun_snapshots(socket_key) {
	var gun_count = instance_number(oMachineGun);
	for (var i = 0; i < gun_count; i++) {
		server_machine_gun_state_broadcast(instance_find(oMachineGun, i), socket_key);
	}
}

#endregion

#region Laser emitters

function server_write_laser_state(target_buffer, laser_inst) {
	buffer_write(target_buffer, buffer_f32, laser_inst.x);
	buffer_write(target_buffer, buffer_f32, laser_inst.y);
	buffer_write(target_buffer, buffer_bool, laser_inst.active);
	buffer_write(target_buffer, buffer_u16, laser_inst.laser_time);
	buffer_write(target_buffer, buffer_f32, laser_inst.laser_timer);
	buffer_write(target_buffer, buffer_f16, laser_inst.l_spd);
	buffer_write(target_buffer, buffer_u16, laser_inst.emitting_time);
	buffer_write(target_buffer, buffer_f32, laser_inst.emitting_timer);
	buffer_write(target_buffer, buffer_f16, laser_inst.l_dist);
	buffer_write(target_buffer, buffer_u8, laser_inst.l_n);
	for (var ray_index = 0; ray_index < laser_inst.l_n; ray_index++) {
		buffer_write(target_buffer, buffer_f16, laser_inst.l_points[ray_index]);
		buffer_write(target_buffer, buffer_f16, laser_inst.l_stops[ray_index]);
	}
}

function server_send_laser_state(laser_inst, socket_key = "") {
	with (oNetworkManager) {
		if (!is_server || !instance_exists(laser_inst)) return;
		buffer_seek(send_buffer, buffer_seek_start, 0);
		buffer_write(send_buffer, buffer_u8, PACKET.LASER_SYNC);
		buffer_write(send_buffer, buffer_u32, send_sequence++);
		buffer_write(send_buffer, buffer_u8, 0); // State snapshot
		server_write_laser_state(send_buffer, laser_inst);
		if (socket_key != "") {
			sent_server_udp(server_socket, socket_key, send_buffer);
		} else {
			var client_key = ds_map_find_first(clients);
			for (var client_index = 0; client_index < ds_map_size(clients); client_index++) {
				sent_server_udp(server_socket, client_key, send_buffer);
				client_key = ds_map_find_next(clients, client_key);
			}
		}
	}
}

function server_send_laser_snapshots(socket_key) {
	for (var laser_index = 0; laser_index < instance_number(oLaserEmitter); laser_index++) {
		server_send_laser_state(instance_find(oLaserEmitter, laser_index), socket_key);
	}
}

function handle_laser_sync_server(socket_key) {
	with (oNetworkManager) {
		if (!ds_map_exists(clients, socket_key)) return;
		var action = buffer_read(receive_buffer, buffer_u8);
		if (action != 1) return; // Clients may request a switch, never provide state.
		var emitter_x = buffer_read(receive_buffer, buffer_f32);
		var emitter_y = buffer_read(receive_buffer, buffer_f32);
		var requested_active = buffer_read(receive_buffer, buffer_bool);
		var laser_inst = find_laser_emitter_at(emitter_x, emitter_y);
		if (!instance_exists(laser_inst)) return;
		laser_inst.active = requested_active;
	}
}

#endregion

#region Tanky a znicitelne prekazky

// Stav okna nebo barelu zustane v mape i po zniceni kvuli pozde pripojenym klientum.
// Puvodni pozice identifikuje tank z mistnosti, neni potreba dalsi registr ani paket.
function server_sync_tanks(socket_key = "") {
	with (oNetworkManager) {
		if (!is_server) return;
		instance_activate_object(oTank);
		with (oTank) if (top_part != noone && top_part != -1) instance_activate_object(top_part);
		with (oTank) {
			var turret_angle = instance_exists(top_part) ? top_part.RotationAngle : RotationAngle;
			var tank_hp = instance_exists(top_part) ? top_part.stats.Health_points : -1;
			var tank_state = [x, y, image_angle, turret_angle, tank_hp];
			var changed = is_undefined(network_sent_state);
			if (!changed) {
				changed = point_distance(x, y, network_sent_state[0], network_sent_state[1]) > .05
					|| abs(angle_difference(image_angle, network_sent_state[2])) > .1
					|| abs(angle_difference(turret_angle, network_sent_state[3])) > .1
                    || tank_hp != network_sent_state[4];
			}
			if (socket_key == "" && !changed && current_time < network_sync_at) continue;
			var spawn_x = start_pos[0];
			var spawn_y = start_pos[1];
			with (oNetworkManager) {
				buffer_seek(send_buffer, buffer_seek_start, 0);
				buffer_write(send_buffer, buffer_u8, PACKET.OBJECT_SYNC);
				buffer_write(send_buffer, buffer_u32, send_sequence++);
				buffer_write(send_buffer, buffer_u8, 3); // Pohyb tanku a otoceni veze.
				buffer_write(send_buffer, buffer_f32, spawn_x);
				buffer_write(send_buffer, buffer_f32, spawn_y);
				buffer_write(send_buffer, buffer_f32, tank_state[0]);
				buffer_write(send_buffer, buffer_f32, tank_state[1]);
				buffer_write(send_buffer, buffer_f32, tank_state[2]);
				buffer_write(send_buffer, buffer_f32, tank_state[3]);
				buffer_write(send_buffer, buffer_f32, tank_state[4]);
				if (socket_key != "") sent_server_udp(server_socket, socket_key, send_buffer);
				else {
					var keys = ds_map_keys_to_array(clients);
					if (!is_array(keys)) keys = [];
					for (var i = 0; i < array_length(keys); i++) sent_server_udp(server_socket, keys[i], send_buffer);
				}
			}
			if (socket_key == "") {
				network_sent_state = tank_state;
				network_sync_at = current_time + 1000;
			}
		}
	}
}

// Tanky zustavaji stejna instance, zachovame tedy jejich nastaveni z roomky.
function server_reset_tanks() {
    if (!IS_NET || !oNetworkManager.is_server) return;
    instance_activate_object(oTank);
    with (oTank) {
        if (tile_only) continue;
        x = start_pos[0]; y = start_pos[1];
        dir = main_dir;
        RotationAngle = (main_dir + 90) mod 360;
        image_angle = RotationAngle;
        velocity = 0;
        dust_distance = 0;
        ChasingObject = noone;
        canshoot = true;
        shoot_timer = -1;
        next_shot_intel_time = 0;
        if (top_part != noone && top_part != -1) instance_activate_object(top_part);
        if (instance_exists(top_part)) {
            top_part.x = x; top_part.y = y;
            top_part.RotationAngle = 0;
            top_part.image_angle = 0;
            reset_hit_map(top_part);
            top_part.stats.Health_points = top_part.stats.Max_health_points;
            top_part.stats.Damage_health_points = top_part.stats.Health_points;
            top_part.HPTimer = -1;
            ds_list_clear(top_part.impact_lines);
            top_part.impact_marks = [];
            top_part.impact_dirty = true;
            if (!is_undefined(top_part.occluder)) {
                top_part.occluder.x = x; top_part.occluder.y = y;
                top_part.occluder.angle = 0;
            }
        }
        ds_list_clear(impact_lines);
        impact_marks = [];
        impact_dirty = true;
        network_sent_state = undefined;
    }
    oLightRenderer.lighting.RefreshStaticOccluders();
    server_sync_tanks();
}

function server_update_destructible(destructible) {
	var record = [destructible.x, destructible.y, destructible.image_index, destructible.image_angle, max(0, destructible.stats.Health_points), destructible.image_xscale, destructible.image_yscale, destructible.depth, destructible.object_index, destructible.sprite_index];
	oNetworkManager.destructible_states[? string(destructible.object_index) + ":" + string(destructible.x) + ":" + string(destructible.y)] = record;
	server_send_destructible_record(record);
}

function server_send_destructible_record(record, socket_key = "") {
	with (oNetworkManager) {
		buffer_seek(send_buffer, buffer_seek_start, 0);
		buffer_write(send_buffer, buffer_u8, PACKET.OBJECT_SYNC);
		buffer_write(send_buffer, buffer_u32, send_sequence++);
		buffer_write(send_buffer, buffer_u8, 2); // Stav barelu nebo okna.
		buffer_write(send_buffer, buffer_u16, record[8]);
		buffer_write(send_buffer, buffer_u16, record[9]);
		buffer_write(send_buffer, buffer_f32, record[0]);
		buffer_write(send_buffer, buffer_f32, record[1]);
		buffer_write(send_buffer, buffer_u8, record[2]);
		buffer_write(send_buffer, buffer_f16, record[3]);
		buffer_write(send_buffer, buffer_f32, record[4]);
		buffer_write(send_buffer, buffer_f32, record[5]);
		buffer_write(send_buffer, buffer_f32, record[6]);
		buffer_write(send_buffer, buffer_f32, record[7]);
		if (socket_key != "") sent_server_udp(server_socket, socket_key, send_buffer);
		else {
			var keys = ds_map_keys_to_array(clients);
			if (!is_array(keys)) keys = [];
			for (var i = 0; i < array_length(keys); i++) sent_server_udp(server_socket, keys[i], send_buffer);
		}
	}
}

function server_reset_destructibles() {
	instance_activate_object(oBarrel);
	instance_activate_object(oGlass);
	var records = oNetworkManager.destructible_states;
	var keys = ds_map_keys_to_array(records);
	if (!is_array(keys)) keys = [];
	for (var record_index = 0; record_index < array_length(keys); record_index++) {
		var record = records[? keys[record_index]];
		var destructible = noone;
		with (record[8]) {
			if (abs(x - record[0]) < .01 && abs(y - record[1]) < .01) { destructible = id; break; }
		}
		if (!instance_exists(destructible)) destructible = instance_create_depth(record[0], record[1], record[7], record[8], {image_xscale: record[5], image_yscale: record[6], image_angle: record[3], sprite_index: record[9]});
		destructible.image_index = record[2];
		destructible.image_angle = record[3];
		destructible.occluder.angle = record[3];
		if (record[8] == oBarrel) {
			destructible.stats.Item_id = record[2] == 1 ? ITEM.nuclear_explosion : ITEM.base_explosion;
			destructible.stats.Damage = global.ItemIndex[# destructible.stats.Item_id, ITEMSTATS.Damage];
			destructible.stats.Object = noone;
			destructible.stats.Owner_id = -1;
			destructible.stats.Owner_name = "";
			destructible.stats.Object_index = -1;
		}
		destructible.stats.Health_points = record[8] == oGlass ? 100 : 15 * (record[2] + 1);
		destructible.network_last_hp = destructible.stats.Health_points;
		server_update_destructible(destructible);
	}
	oLightRenderer.lighting.RefreshStaticOccluders();
}

function server_send_destructible_snapshots(socket_key = "") {
	with (oNetworkManager) {
		var keys = ds_map_keys_to_array(destructible_states);
		if (!is_array(keys)) keys = [];
		for (var i = 0; i < array_length(keys); i++) server_send_destructible_record(destructible_states[? keys[i]], socket_key);
	}
}

#endregion

#region Ptaci

function handle_bird_sync_server(socket_key) {
	/* Funkce pokud client zabije ptáka u sebe */
    with (oNetworkManager) {
        if (!ds_map_exists(clients, socket_key)) return;

        var action = buffer_read(receive_buffer, buffer_u8);

        switch (action) {
            case 1:
                var bird_id = buffer_read(receive_buffer, buffer_u8);
				var damage = buffer_read(receive_buffer, buffer_f16);
                var inst = find_instance_by_network_id(oBird, bird_id);

                if (instance_exists(inst)) {
                    server_process_bird_death(inst, damage);
                }/* else {
                    ds_map_delete(bird_registry, bird_id);
					
					/// broadcast
					if(is_server){
		
					    buffer_seek(send_buffer, buffer_seek_start, 0);
					    buffer_write(send_buffer, buffer_u8, PACKET.BIRD_SYNC);
					    buffer_write(send_buffer, buffer_u32, send_sequence++);
					    buffer_write(send_buffer, buffer_u8, 1); // destroy
					    buffer_write(send_buffer, buffer_u8, bird_id);	
						buffer_write(send_buffer, buffer_f16, damage);
					
				        var first_socket_key = ds_map_find_first(clients);
				        for (var i = 0; i < ds_map_size(clients); i++) {
				            sent_server_udp(server_socket, first_socket_key, send_buffer);
				            first_socket_key = ds_map_find_next(clients, first_socket_key);
				        }
					}
                }*/
            break;
        }
    }
}

function server_process_bird_death(bird_inst, damage, make_snd = true){
    with (oNetworkManager) {
        if (!is_server) return;
		
		net_id = bird_inst.network_id;

        if (!is_undefined(net_id)) {
            ds_map_delete(bird_registry, net_id);
		    if (net_id >= 0) {
		        ds_stack_push(free_bird_ids, net_id);
		    }
			
			/// broadcast
	        buffer_seek(send_buffer, buffer_seek_start, 0);
	        buffer_write(send_buffer, buffer_u8, PACKET.BIRD_SYNC);
	        buffer_write(send_buffer, buffer_u32, send_sequence++);
	        buffer_write(send_buffer, buffer_u8, 1); // destroy
	        buffer_write(send_buffer, buffer_u8, net_id);	
			buffer_write(send_buffer, buffer_f16, damage);
			buffer_write(send_buffer, buffer_u8, make_snd);
	        var socket_key = ds_map_find_first(clients);
	        for (var i = 0; i < ds_map_size(clients); i++) {
	            sent_server_udp(server_socket, socket_key, send_buffer);
	            socket_key = ds_map_find_next(clients, socket_key);
	        }
        }
    }
	
	if(make_snd == true){
		var BloodSplashNumber = round(damage / 5);
		var BloodParticleNumber = round(damage / 2);
		create_blood(BloodSplashNumber, bird_inst.x, bird_inst.y, c_red, BloodParticleNumber);
	
		play_sound(bird_inst.x, bird_inst.y, snd_BirdDeath, find_instance_by_network_id(oPlayer, oNetworkManager.my_pid));
	}
    instance_destroy(bird_inst);
}

function server_process_bird_change(bird_inst, action) {
	// Alarm změnil stav před Stepem; paket musí nést už novou rychlost letu.
	if (action == 2) bird_inst.speed = bird_inst.state == 1 ? bird_inst.base_spd_fly * global.time_step : 0;
    with (oNetworkManager) {
        if (!is_server) return;

        if (bird_inst.network_id < 0) {
            bird_inst.network_id = compute_bird_network_id();
        }

        ds_map_set(bird_registry, bird_inst.network_id, [bird_inst.state, bird_inst.x, bird_inst.y, bird_inst.direction, bird_inst.speed, bird_inst.alarm[0],
		bird_inst.move_timer, bird_inst.move_pos[0], bird_inst.move_pos[1]]);

		switch(action){
			case 0:
		        buffer_seek(send_buffer, buffer_seek_start, 0);
		        buffer_write(send_buffer, buffer_u8, PACKET.BIRD_SYNC);
		        buffer_write(send_buffer, buffer_u32, send_sequence++);
		        buffer_write(send_buffer, buffer_u8, 0); // spawn
		        buffer_write(send_buffer, buffer_u8, bird_inst.network_id);
				buffer_write(send_buffer, buffer_u8, bird_inst.state);
		        buffer_write(send_buffer, buffer_f16, bird_inst.x);
		        buffer_write(send_buffer, buffer_f16, bird_inst.y);
				buffer_write(send_buffer, buffer_f16, bird_inst.direction);
				buffer_write(send_buffer, buffer_f16, bird_inst.speed);
				buffer_write(send_buffer, buffer_s16, bird_inst.alarm[0]);
			break;
		
			case 2:
		        buffer_seek(send_buffer, buffer_seek_start, 0);
		        buffer_write(send_buffer, buffer_u8, PACKET.BIRD_SYNC);
		        buffer_write(send_buffer, buffer_u32, send_sequence++);
		        buffer_write(send_buffer, buffer_u8, 2); // change state
		        buffer_write(send_buffer, buffer_u8, bird_inst.network_id);
				buffer_write(send_buffer, buffer_u8, bird_inst.state);
				buffer_write(send_buffer, buffer_f16, bird_inst.direction);
				buffer_write(send_buffer, buffer_f16, bird_inst.speed);
				buffer_write(send_buffer, buffer_s16, bird_inst.alarm[0]);
			break;
			
			case 3:
		        buffer_seek(send_buffer, buffer_seek_start, 0);
		        buffer_write(send_buffer, buffer_u8, PACKET.BIRD_SYNC);
		        buffer_write(send_buffer, buffer_u32, send_sequence++);
		        buffer_write(send_buffer, buffer_u8, 3); // movement update
		        buffer_write(send_buffer, buffer_u8, bird_inst.network_id);
		        buffer_write(send_buffer, buffer_s16, bird_inst.move_timer);
		        buffer_write(send_buffer, buffer_f16, bird_inst.move_pos[0]);
		        buffer_write(send_buffer, buffer_f16, bird_inst.move_pos[1]);
			break;

			case 4:
		        buffer_seek(send_buffer, buffer_seek_start, 0);
		        buffer_write(send_buffer, buffer_u8, PACKET.BIRD_SYNC);
		        buffer_write(send_buffer, buffer_u32, send_sequence++);
		        buffer_write(send_buffer, buffer_u8, 4); // full update
		        buffer_write(send_buffer, buffer_u8, bird_inst.network_id);
				buffer_write(send_buffer, buffer_u8, bird_inst.state);
		        buffer_write(send_buffer, buffer_f16, bird_inst.x);
		        buffer_write(send_buffer, buffer_f16, bird_inst.y);
				buffer_write(send_buffer, buffer_f16, bird_inst.direction);
				buffer_write(send_buffer, buffer_f16, bird_inst.speed);
				buffer_write(send_buffer, buffer_s16, bird_inst.alarm[0]);
		        buffer_write(send_buffer, buffer_s16, bird_inst.move_timer);
		        buffer_write(send_buffer, buffer_f16, bird_inst.move_pos[0]);
		        buffer_write(send_buffer, buffer_f16, bird_inst.move_pos[1]);
			break;
		
		}

		// broadcast
        var socket_key = ds_map_find_first(clients);
        for (var i = 0; i < ds_map_size(clients); i++) {
            sent_server_udp(server_socket, socket_key, send_buffer);
            socket_key = ds_map_find_next(clients, socket_key);
        }
    }
}

#endregion

#region Letadla

function handle_airplane_sync_server(socket_key) {
    with (oNetworkManager) {
        if (!ds_map_exists(clients, socket_key)) return;

        var action = buffer_read(receive_buffer, buffer_u8);

        switch (action) {
            case AIRPLANE_SYNC_ACTION.REQUEST_DAMAGE:
                var net_id = buffer_read(receive_buffer, buffer_u16);
                var damage = buffer_read(receive_buffer, buffer_f16);
                var hit_x = buffer_read(receive_buffer, buffer_f16);
                var hit_y = buffer_read(receive_buffer, buffer_f16);
                var plane = find_instance_by_network_id(oAirPlane, net_id);
                if (instance_exists(plane)) {
                    server_process_airplane_damage(plane, damage, hit_x, hit_y, clients[? socket_key]);
                }
            break;
        }
    }
}

function server_process_airplane_spawn(airplane_inst) {
    with (oNetworkManager) {
        if (!is_server || !instance_exists(airplane_inst)) return;

        if (airplane_inst.network_id < 0) {
            airplane_inst.network_id = compute_airplane_network_id();
        }

        airplane_inst.network_authority = true;
        server_process_airplane_update(airplane_inst, AIRPLANE_SYNC_ACTION.SPAWN);
    }
}

function server_write_airplane_state(packet_buffer, net_id, airplane_data) {
	buffer_write(packet_buffer, buffer_u16, net_id);
	buffer_write(packet_buffer, buffer_f32, airplane_data[0]);
	buffer_write(packet_buffer, buffer_f32, airplane_data[1]);
	buffer_write(packet_buffer, buffer_f16, airplane_data[2]);
	buffer_write(packet_buffer, buffer_f16, airplane_data[3]);
	buffer_write(packet_buffer, buffer_s16, airplane_data[4]);
	buffer_write(packet_buffer, buffer_f16, airplane_data[5]);
}

function server_process_airplane_update(airplane_inst, action = AIRPLANE_SYNC_ACTION.UPDATE) {
    with (oNetworkManager) {
        if (!is_server || !instance_exists(airplane_inst) || airplane_inst.network_id < 0) return;

        var airplane_data = [
            airplane_inst.x,
            airplane_inst.y,
            airplane_inst.direction,
            airplane_inst.stats.Health_points,
            airplane_inst.alarm[0],
            airplane_inst.base_spd * global.time_step
        ];
        ds_map_set(airplane_registry, airplane_inst.network_id, airplane_data);

        buffer_seek(send_buffer, buffer_seek_start, 0);
        buffer_write(send_buffer, buffer_u8, PACKET.AIRPLANE_SYNC);
        buffer_write(send_buffer, buffer_u32, send_sequence++);
        buffer_write(send_buffer, buffer_u8, action);
        server_write_airplane_state(send_buffer, airplane_inst.network_id, airplane_data);

        var socket_key = ds_map_find_first(clients);
        for (var i = 0; i < ds_map_size(clients); i++) {
            sent_server_udp(server_socket, socket_key, send_buffer);
            socket_key = ds_map_find_next(clients, socket_key);
        }
    }
}

function server_process_airplane_destroy(airplane_inst, explode_visual) {
    with (oNetworkManager) {
        if (!is_server || !instance_exists(airplane_inst)) return;

        var net_id = airplane_inst.network_id;
        var plane_x = airplane_inst.x;
        var plane_y = airplane_inst.y;
        var damage = airplane_inst.stats.Damage;
        var item_id = airplane_inst.stats.Item_id;

        if (net_id >= 0) {
            ds_map_delete(airplane_registry, net_id);
            if (free_airplane_ids != -1 && ds_exists(free_airplane_ids, ds_type_stack)) {
                ds_stack_push(free_airplane_ids, net_id);
            }
        }

        buffer_seek(send_buffer, buffer_seek_start, 0);
        buffer_write(send_buffer, buffer_u8, PACKET.AIRPLANE_SYNC);
        buffer_write(send_buffer, buffer_u32, send_sequence++);
        buffer_write(send_buffer, buffer_u8, AIRPLANE_SYNC_ACTION.DESTROY);
        buffer_write(send_buffer, buffer_u16, net_id);
        buffer_write(send_buffer, buffer_u8, explode_visual);
        buffer_write(send_buffer, buffer_f16, plane_x);
        buffer_write(send_buffer, buffer_f16, plane_y);
        buffer_write(send_buffer, buffer_u16, item_id);
        buffer_write(send_buffer, buffer_f16, damage);

        var socket_key = ds_map_find_first(clients);
        for (var i = 0; i < ds_map_size(clients); i++) {
            sent_server_udp(server_socket, socket_key, send_buffer);
            socket_key = ds_map_find_next(clients, socket_key);
        }
    }
}

function server_process_airplane_damage(airplane_inst, damage, hit_x, hit_y, attacker_pid = -1) {
    if (!instance_exists(airplane_inst) || airplane_inst.stats.Health_points <= 0) return;

    damage = clamp(damage, 0, 250);
    if (damage <= 0) return;

    record_other_damage(airplane_inst, damage, attacker_pid);
    with (airplane_inst) {
        var p_number = round(damage / 10);
        play_sound(hit_x, hit_y, snd_BulletMetal);
        if (global.DrawParticles && instance_exists(oParticleSystem)) {
            part_particles_create(global.ParticleSystem, hit_x, hit_y, oParticleSystem.Spark, p_number);
            part_particles_create(global.ParticleSystem, hit_x, hit_y, oParticleSystem.headshot_particle, p_number);
        }
        damage_indicator("-" + string(damage), hit_x, hit_y, c_white, spr_Icons, ICON.health);
        stats.Health_points = max(stats.Health_points - damage, 0);
    }

    if (airplane_inst.stats.Health_points <= 0) record_other_kill(airplane_inst, attacker_pid);
    server_process_airplane_update(airplane_inst);
}

#endregion
