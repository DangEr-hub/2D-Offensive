/* Client-side networking functions */
function connect_to_server(ip, port) {
    with (oNetworkManager) {
		global.sudo = false;
		pending_buy_item = ITEM.None;
        server_ip = ip;
        server_port = port;
        client_socket = network_create_socket(network_type);
		is_server = false;
        
        if (client_socket < 0) {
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

        switch (packet_type) {
            case PACKET.CONNECT_ACCEPT: handle_connect_accept(); break;
                
			case PACKET.TICK_UPDATE: handle_tick_update_client(sequence); break;
                
            case PACKET.PROJECTILE_SPAWN: handle_projectile_spawn_client(); break;
                
            case PACKET.DISCONNECT: handle_player_disconnect_client(); break;
			
            case PACKET.EQUIP_SYNC: handle_equipment_update_client(); break;
			
			case PACKET.OBJECT_SYNC: handle_object_sync_client(sequence); break;
			
			case PACKET.HIT: handle_hit_client(sequence); break;
			
            case PACKET.WEAPON_SYNC: handle_weapon_update_client(sequence); break;
			
			case PACKET.INIT:
				if (match_number == 0 || match_init_pending) handle_init_sync_client(sequence);
				if (match_init_pending) {
					match_init_pending = false;
					equipment_sync = true;
					weapon_sync = true;
				}
				break;
			
			case PACKET.WEATHER_SYNC: handle_weather_update_client(); break;
			
			case PACKET.OBJECT_POS_SYNC: handle_object_pos_sync_client(); break;
			
			case PACKET.PLAYER_DEATH: handle_player_death_client(sequence); break;
			
			case PACKET.PLAYER_RESPAWN: handle_player_respawn_client(sequence); break;
			
			case PACKET.PING: handle_ping_response_client(); break;
			
			case PACKET.BIRD_SYNC: handle_bird_sync_client(); break;

			case PACKET.GRENADE_SYNC: handle_grenade_sync_client(sequence); break;

			case PACKET.AIRPLANE_SYNC: handle_airplane_sync_client(sequence); break;

			case PACKET.STATS_SYNC: handle_stats_sync_client(); break;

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
			
        }
    }
}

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
			hostage.stats.Health_points = buffer_read(receive_buffer, buffer_f32);
			hostage.stats.Damage_health_points = hostage.stats.Health_points;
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
				var hostage_hp = buffer_read(receive_buffer, buffer_u8);
				var damage = buffer_read(receive_buffer, buffer_u8);
				var body_part = buffer_read(receive_buffer, buffer_u8);
				var impact_x = buffer_read(receive_buffer, buffer_f16);
				var impact_y = buffer_read(receive_buffer, buffer_f16);
				var bullet_hit = buffer_read(receive_buffer, buffer_bool);
				if (instance_exists(hostage)) {
					hostage.stats.Health_points = hostage_hp;
					if (bullet_hit) add_body_blood(hostage, damage, body_part, impact_x, impact_y);
					hostage.HPTimer = .5 * game_get_speed(gamespeed_fps);
					var blood_color = body_part <= HITBOX.HeadProne ? c_maroon : c_red;
					create_blood(max(1, round(damage / 5)), impact_x, impact_y, blood_color, max(1, round(damage / 2)));
					damage_indicator("-" + string(damage), impact_x, impact_y, c_white, spr_Icons, ICON.health);
					play_sound(impact_x, impact_y, body_part <= HITBOX.HeadProne ? choose(snd_HeadShot1, snd_HeadShot2) : snd_BulletHit);
				}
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
					damage_indicator("+" + string(round(amount)), x, y - 30, c_green, spr_Icons, ICON.health);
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

function handle_stats_sync_client(){
	with(oNetworkManager){
		var old_keys = ds_map_keys_to_array(player_stats);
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
			ds_map_add(player_stats, pid, stats);
			var player_obj = find_instance_by_network_id(oPlayer, pid);
			if (instance_exists(player_obj)) {
				player_obj.stats.Kills = ds_map_find_value(stats, "Kills");
				player_obj.stats.Assists = ds_map_find_value(stats, "Assists");
				player_obj.stats.Deaths = ds_map_find_value(stats, "Deaths");
				player_obj.inaccuracy_modifier = ds_map_find_value(stats, "InaccuracyModifier");
			}
			if (pid == my_pid) {
				global.player_stats.Money = ds_map_find_value(stats, "Money");
				global.PlayerInaccuracy = ds_map_find_value(stats, "InaccuracyModifier");
				global.game_struct.Match_kills = ds_map_find_value(stats, "Kills");
				global.game_struct.Match_assists = ds_map_find_value(stats, "Assists");
				global.game_struct.Match_deaths = ds_map_find_value(stats, "Deaths");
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
		if(approved) grant_bought_item(item_id);
	}
}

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

function handle_round_end_client(packet_sequence) {
	with (oNetworkManager) {
		var winning_team = buffer_read(receive_buffer, buffer_u8);
		var police_score = buffer_read(receive_buffer, buffer_u8);
		var terrorist_score = buffer_read(receive_buffer, buffer_u8);
		if (packet_sequence <= last_match_state_sequence) return;
		last_match_state_sequence = packet_sequence;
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

function handle_player_respawn_client(packet_sequence) {
    with (oNetworkManager) {
        var player_pid = buffer_read(receive_buffer, buffer_u8);
        var new_hp = buffer_read(receive_buffer, buffer_f16);
        var respawn_pos_x = buffer_read(receive_buffer, buffer_f16);
        var respawn_pos_y = buffer_read(receive_buffer, buffer_f16);
		if (packet_sequence <= player_life_sequence[player_pid]) return;
		player_life_sequence[player_pid] = packet_sequence;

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
			oDraw.RespawnMenu = false;
			oDraw.spectating = false;
			oDraw.spectate_target = noone;
			if (!instance_exists(oChooseTeam)) {
				with(objUIBlack){zui_destroy();}
				with(objUIWindow){ zui_destroy();}
			}
        }
        if (instance_exists(player)) {
			reset_hit_map(player);
            with (player) {
                stats.Health_points = new_hp;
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

function handle_object_pos_sync_client() {
    with (oNetworkManager) {
        var count = buffer_read(receive_buffer, buffer_u16);

        for (var i = 0; i < count; i++) {
            var net_id = buffer_read(receive_buffer, buffer_u16);
            var x_pos  = buffer_read(receive_buffer, buffer_f16);
            var y_pos  = buffer_read(receive_buffer, buffer_f16);

            var inst = find_instance_by_network_id(oItems, net_id);

            if (instance_exists(inst)) {
                with (inst) {
                    target_x = x_pos;
                    target_y = y_pos;
                }
            }
        }
    }
}

function handle_object_sync_client(packet_sequence) {
    with (oNetworkManager) {
        var action = buffer_read(receive_buffer, buffer_u8);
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
				var obj_ind_destroy = buffer_read(receive_buffer, buffer_u16);
                var inst_destroy = find_instance_by_network_id(oItems, net_id_destroy);

                if (instance_exists(inst_destroy)) {
                    instance_destroy(inst_destroy);
                }
                break;
            }
        }
    }
}

function handle_init_sync_client(packet_sequence) {
    with (oNetworkManager) {	
		/// Itemy
        var count = buffer_read(receive_buffer, buffer_u16);
        for (var i = 0; i < count; i++) {
            var net_id  = buffer_read(receive_buffer, buffer_u16);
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

            var inst = find_instance_by_network_id(oItems, net_id);
			if (!instance_exists(inst)) {
				inst = instance_create_layer(x_pos, y_pos, "ItemsO", o_index);
			}
            inst.network_id = net_id;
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

        network_send_udp(client_socket, server_ip, server_port, send_buffer, buffer_tell(send_buffer));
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
		if (attacker_pid == my_pid && victim_pid != my_pid && damage > 0 && instance_exists(oCrosshair)) oCrosshair.HitMarker = hitbox_type <= HITBOX.HeadProne ? 4 : 0;
		var victim = find_network_actor(victim_pid);
		if (!instance_exists(victim)) return;
		var victim_bot = victim.object_index == oBot;
		if (!victim_bot && packet_sequence <= player_life_sequence[victim_pid]) return;
		var sequence_key = "hit:" + string(victim_pid);
		var previous_sequence = ds_map_find_value(receive_sequences, sequence_key);
		if (!is_undefined(previous_sequence) && packet_sequence <= previous_sequence) return;
		ds_map_set(receive_sequences, sequence_key, packet_sequence);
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

function handle_connect_accept() {
    with (oNetworkManager) {
		if (is_connected) return;
        my_pid = buffer_read(receive_buffer, buffer_u8);
		join_spawn = [buffer_read(receive_buffer, buffer_f16), buffer_read(receive_buffer, buffer_f16)];
		match_number = buffer_read(receive_buffer, buffer_u32);
		match_start_sequence = buffer_read(receive_buffer, buffer_u32);
		match_init_pending = match_number > 0;
        is_connected = true;
		global.MapID = MAP.DesertMP;
		global.player_stats.Player_team = TEAM.NONE;
		global.player_stats.Money = ROUND_STARTING_MONEY;
		global.game_struct.Rounds_win = 0;
		global.game_struct.Rounds_lost = 0;
		global.game_struct.Match_kills = 0;
		global.game_struct.Match_assists = 0;
		global.game_struct.Match_deaths = 0;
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
		global.healing = buffer_read(receive_buffer, buffer_bool);
		global.random_spawn = buffer_read(receive_buffer, buffer_bool);
		var police_score = buffer_read(receive_buffer, buffer_u8);
		var terrorist_score = buffer_read(receive_buffer, buffer_u8);
		var server_round_resolved = buffer_read(receive_buffer, buffer_bool);
		var winning_team = buffer_read(receive_buffer, buffer_u8);
		var roster = [];
		if (server_round_resolved && max(police_score, terrorist_score) >= (MAX_ROUNDS / 2 + 1)) {
			var player_count = buffer_read(receive_buffer, buffer_u8);
			var played_rounds = police_score + terrorist_score;
			for (var i = 0; i < player_count; i++) {
				var record = {
					pid: buffer_read(receive_buffer, buffer_u8),
					team: buffer_read(receive_buffer, buffer_u8),
					ep: buffer_read(receive_buffer, buffer_f32),
					rd: buffer_read(receive_buffer, buffer_f32),
					kills: array_create(played_rounds, 0),
					headshots: array_create(played_rounds, 0)
				};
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

function handle_tick_update_client(packet_sequence) {
    with (oNetworkManager) {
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
					global.GodMode = bit_state_has(bit_states, PLAYER_FLAGS.GODMODE);
					var local_team_changed = local_player.stats.Team != team_id;
					local_player.stats.Team = team_id;
					global.player_stats.Player_team = team_id;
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
            
            // Update or create remote player
            var player = find_instance_by_network_id(oPlayer, pid);   
            if (player == noone) {
                player = create_remote_player(pid, x_pos, y_pos);
            }
            
            if (instance_exists(player)) {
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
        
        with (player) {
            buffer_write(other.send_buffer, buffer_u16, global.Inventory[# WeaponID, INDEX.slot_id]);
            buffer_write(other.send_buffer, buffer_u8, global.Inventory[# WeaponID, INDEX.slot_scope]);
            buffer_write(other.send_buffer, buffer_u8, global.Inventory[# WeaponID, INDEX.slot_barrel]);
            buffer_write(other.send_buffer, buffer_u8, global.Inventory[# WeaponID, INDEX.slot_grip]);
			buffer_write(other.send_buffer, buffer_u8, global.Inventory[# WeaponID, INDEX.slot_suppressor]);
			buffer_write(other.send_buffer, buffer_u16, global.Inventory[# WeaponID, INDEX.slot_ammo]);
			buffer_write(other.send_buffer, buffer_u16, global.Inventory[# WeaponID, INDEX.slot_clip_ammo]);
			write_weapon_slots_snapshot(other.send_buffer, WeaponID);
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
        show_debug_message("Disconnected from server");
		with (oBot) { if (network_visual_only) instance_destroy(); }
		ds_map_clear(bot_registry);

		client_drop_cached_remote_weapon(0);
		client_remove_remote_player(0);
		global.sudo = false;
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
        
		global.sudo = false;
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
			global.sudo = false;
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
			global.sudo = false;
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
