// Spolecne odeslani strel a vizualy explozi. Prijem paketu je v server/client.

#region Odeslani strel hostem i klientem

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

#endregion

#region Spolecne vizualy explozi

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

#endregion
