// ID střely je jedinečné pro svého střelce; různí hráči/boti mohou mít stejné číselné ID.
function projectile_network_key(actor_id, projectile_id) {
	return string(actor_id) + ":" + string(projectile_id);
}

/* Tracer networking functions */
function handle_projectile_spawn_client() {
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
			if(p.object_index == oBot) bot_network_shoot_effects(p, item_id);
			else p.network_shoot_timer = 2;
		}
    }
}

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

function send_projectile_spawn(start_pos, angle_spd_id_dist, shot_pos, damage, item_id, owner_visible, owner_name, owner_actor = noone, homing_actor = noone) {
    with (oNetworkManager) {
        if ((!is_server && !is_connected) || (is_server && server_socket < 0)) return;
        
        // Tank nema hracske ID; 65535 je na siti jiz vyhrazene prostredi.
        var tank_shot = instance_exists(owner_actor) && owner_actor.object_index == oTank;
        var owner_pid = tank_shot ? -1 : (instance_exists(owner_actor) ? owner_actor.network_id : my_pid);
        var bot_shot = instance_exists(owner_actor) && owner_actor.object_index == oBot;
        if ((bot_shot || tank_shot) && !is_server) return -1;
        var proj_id = irandom(65535);
        while (ds_map_exists(projectiles_seen, projectile_network_key(owner_pid, proj_id))) proj_id = (proj_id + 1) mod 65536;
        
        buffer_seek(send_buffer, buffer_seek_start, 0);
		buffer_write(send_buffer, buffer_u8,  PACKET.PROJECTILE_SPAWN);
		buffer_write(send_buffer, buffer_u32, send_sequence++);
		buffer_write(send_buffer, buffer_u16, proj_id);
		buffer_write(send_buffer, buffer_u16, owner_pid < 0 ? 65535 : owner_pid);
		buffer_write(send_buffer, buffer_f16, start_pos[0]);
		buffer_write(send_buffer, buffer_f16, start_pos[1]);
		buffer_write(send_buffer, buffer_f16, angle_spd_id_dist[0]);
		buffer_write(send_buffer, buffer_f16, angle_spd_id_dist[1]);
		buffer_write(send_buffer, buffer_u8,  angle_spd_id_dist[2]);
		buffer_write(send_buffer, buffer_f16, shot_pos[0]);
		buffer_write(send_buffer, buffer_f16, shot_pos[1]);
		buffer_write(send_buffer, buffer_f16, damage);
		buffer_write(send_buffer, buffer_u16, item_id);
        buffer_write(send_buffer, buffer_u8,  owner_visible);
        buffer_write(send_buffer, buffer_string, owner_name);
		buffer_write(send_buffer, buffer_f16,  angle_spd_id_dist[3]);
		if (angle_spd_id_dist[2] == 1) buffer_write(send_buffer, buffer_u16, instance_exists(homing_actor) ? homing_actor.network_id : 65535);
		

		
        
        if (is_server) {
			var accepted = (bot_shot || tank_shot) ? server_register_projectile(owner_pid, proj_id, item_id) : server_validate_projectile_spawn(owner_pid, proj_id, item_id);
			if (!accepted) {
				return -1;
			}

            // Broadcast to all clients
            var socket_key = ds_map_find_first(clients);
            for (var i = 0; i < ds_map_size(clients); i++) {
                sent_server_udp(server_socket, socket_key, send_buffer);
                socket_key = ds_map_find_next(clients, socket_key);
            }
        } else {
            // Send to server
            network_send_udp(client_socket, server_ip, server_port, send_buffer, buffer_tell(send_buffer));
        }
        
		if (!is_server) {
			ds_map_set(projectiles_seen, projectile_network_key(owner_pid, proj_id), current_time);
		}
        return proj_id;
    }
}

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

function create_grenade_explosion_visual(x_pos, y_pos, item_id, explosion_damage, network_id = -1, initial_age = 0) {
    if (item_id == ITEM.smoke) {
        create_fog(x_pos, y_pos, random_range(100, 150), random(360), 0.1, random_range(.1, .5), 11, .9, .75, SMOKE_TIME);
        return;
    }

	if (item_id == ITEM.molotov) {
		var impact = noone;
		if(network_id >= 0){
			impact = find_instance_by_network_id(oMolotovImpact, network_id);
		}

		if(!instance_exists(impact)){
			impact = create_molotov_impact(x_pos, y_pos, explosion_damage, noone, item_id, "Noone", -1, false, network_id, initial_age);
		}else{
			impact.x = x_pos;
			impact.y = y_pos;
			impact.age = max(impact.age, initial_age);
		}
		return impact;
	}

    var explosion = instance_create_depth(x_pos, y_pos, -99, oExplosion);
    explosion.ExplosionPower = min(explosion_damage / 10, 2);
    explosion.Angle = random(360);
    explosion.ExplosionWidth = sprite_get_width(spr_Explosion);
    explosion.ExplosionHeight = sprite_get_height(spr_Explosion);
    explosion.LightObject = new BulbLight(oLightRenderer.lighting, sLight128, 0, x_pos, y_pos);
    explosion.LightObject.blend = c_orange;
    explosion.LightObject.xscale = explosion_damage / 10;
    explosion.LightObject.yscale = explosion_damage / 10;

	play_sound(x_pos, y_pos, snd_Explosion, explosion, 100, 2500, .75);

    create_fog(
        x_pos,
        y_pos,
        clamp(random_range(explosion_damage, 1.5 * explosion_damage), 50, 75),
        random(360),
        0.1,
        random_range(.1, .5),
        clamp(round(explosion_damage / 10), 5, 7.5),
        clamp(explosion_damage / 250, .5, .9),
        clamp(explosion_damage / 250, .1, .75),
        2 * game_get_speed(gamespeed_fps)
    );

    if (item_id == ITEM.flashbang && instance_exists(global.local_player)) {
        if (!collision_line(x_pos, y_pos, global.local_player.x, global.local_player.y, oParentTile, true, false)) {
            if (point_distance(x_pos, y_pos, global.local_player.x, global.local_player.y) < global.FlashBangMaxDistance) {
                if (global.GodMode == false) {
                    var angular_diff = abs(point_direction(global.local_player.x, global.local_player.y, x_pos, y_pos) - global.local_player.RotationAngle);
                    if (angular_diff > 180) {
                        angular_diff = 360 - angular_diff;
                    }
                    global.local_player.FlashedBackGround = sprite_create_from_surface(application_surface, 0, 0, global.GuiW, global.GuiH, false, true, 0, 0);
                    global.local_player.Flashed = true;
                    global.local_player.Reloading = false;
                    global.local_player.knife_attack_timer = -1;
                    global.local_player.ReloadTimer = -1;
                    global.local_player.FlashedAlpha = (1 - (angular_diff / 180)) * (1 - (point_distance(x_pos, y_pos, global.local_player.x, global.local_player.y) / global.FlashBangMaxDistance) * .1);
                    global.local_player.FlashedAlpha = clamp(global.local_player.FlashedAlpha, 0, 1);
                }
            }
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
		for (var client_index = 0; client_index < array_length(client_keys); client_index++) {
			if (target_socket == "" || target_socket == client_keys[client_index]) sent_server_udp(server_socket, client_keys[client_index], send_buffer);
		}
	}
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

function server_remove_grenade(grenade_inst) {
	with (oNetworkManager) {
		buffer_seek(send_buffer, buffer_seek_start, 0);
		buffer_write(send_buffer, buffer_u8, PACKET.GRENADE_SYNC);
		buffer_write(send_buffer, buffer_u32, send_sequence++);
		buffer_write(send_buffer, buffer_u8, GRENADE_SYNC_ACTION.REMOVE);
		buffer_write(send_buffer, buffer_u16, grenade_inst.network_id);
		var client_keys = ds_map_keys_to_array(clients);
		for (var client_index = 0; client_index < array_length(client_keys); client_index++) sent_server_udp(server_socket, client_keys[client_index], send_buffer);
	}
}

function server_send_grenade_snapshots(target_socket = "") {
	var grenade_keys = ds_map_keys_to_array(oNetworkManager.grenade_registry);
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
		for (var client_index = 0; client_index < array_length(client_keys); client_index++) sent_server_udp(server_socket, client_keys[client_index], send_buffer);
	}
}
