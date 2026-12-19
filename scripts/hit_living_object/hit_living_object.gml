function enemy_initialized(hitObj, enemy_key, enemy_name) {
    var enemyStatsMap;
	
	/* 
	Každý hráč či nepřítel má svou ds_mapu HitMap a v ní vnořenou ds_mapu
	Takže MĚ dál hráč s key = 12 a jménem DangEr 4 hity.... a bot s key = 45 mi dal 1 hit...
	Formát ds_mapy HitMap:
		HitMap = {
		  12 (key) -> {
		        "Name"           : "DangEr",
		        "HitsReceived"   : 4,
		        "DamageReceived" : 87,
		        "HitsGiven"      : 2,
		        "DamageGiven"    : 41
		       },

		  45 (key) -> {
		        "Name"           : "Elvis",
		        "HitsReceived"   : 1,
		        "DamageReceived" : 12,
		        "HitsGiven"      : 5,
		        "DamageGiven"    : 95
		       }
		}
	
	*/
	
	if(!instance_exists(hitObj)){ return; }

    if (!ds_map_exists(hitObj.HitMap, enemy_key)) {
        enemyStatsMap = ds_map_create();
        ds_map_add(enemyStatsMap, "Name", enemy_name);
        ds_map_add(enemyStatsMap, "HitsReceived", 0);
        ds_map_add(enemyStatsMap, "DamageReceived", 0);
		ds_map_add(enemyStatsMap, "AssistDamageReceived", 0);
        ds_map_add(enemyStatsMap, "HitsGiven", 0);
        ds_map_add(enemyStatsMap, "DamageGiven", 0);
        hitObj.HitMap[? enemy_key] = enemyStatsMap;
    } else {
        enemyStatsMap = hitObj.HitMap[? enemy_key];
		if(!ds_map_exists(enemyStatsMap, "AssistDamageReceived")){
			ds_map_add(enemyStatsMap, "AssistDamageReceived", 0);
		}
    }

    return enemyStatsMap;
}

function hitmap_record_hit(victim, attacker, attacker_key, attacker_name, victim_key, victim_name, damage) {
	var dmg = round(damage);
	var victimStatsMap = enemy_initialized(victim, attacker_key, attacker_name);
	if(!is_undefined(victimStatsMap)){
		ds_map_replace(victimStatsMap, "HitsReceived", ds_map_find_value(victimStatsMap, "HitsReceived") + 1);
		ds_map_replace(victimStatsMap, "DamageReceived", ds_map_find_value(victimStatsMap, "DamageReceived") + dmg);
		ds_map_replace(victimStatsMap, "AssistDamageReceived", ds_map_find_value(victimStatsMap, "AssistDamageReceived") + dmg);
	}

	var attackerStatsMap = enemy_initialized(attacker, victim_key, victim_name);
	if(!is_undefined(attackerStatsMap)){
	    ds_map_replace(attackerStatsMap, "HitsGiven", ds_map_find_value(attackerStatsMap, "HitsGiven") + 1);
	    ds_map_replace(attackerStatsMap, "DamageGiven", ds_map_find_value(attackerStatsMap, "DamageGiven") + dmg);
	}
}

function reset_hit_map(living_object) {
	if (!instance_exists(living_object) || !variable_instance_exists(living_object, "HitMap")) return;
	var hit_map = living_object.HitMap;
	if (!ds_exists(hit_map, ds_type_map)) return;

	var hit_keys = ds_map_keys_to_array(hit_map);
	if (!is_array(hit_keys)) hit_keys = [];
	for (var key_index = 0; key_index < array_length(hit_keys); key_index++) {
		var hit_data = hit_map[? hit_keys[key_index]];
		if (ds_exists(hit_data, ds_type_map)) ds_map_destroy(hit_data);
	}
	ds_map_clear(hit_map);
}

function award_damage_assists(victim, killer_key){
	if(!instance_exists(victim)){ return; }

	var is_other = victim.object_index == oTankTop || victim.object_index == oAirPlane;
	var maximum_hp = global.player_stats.Max_health;
	if(variable_struct_exists(victim.stats, "Max_health_points")){
		maximum_hp = victim.stats.Max_health_points;
	}
	var assist_threshold = maximum_hp * ASSIST_THRESHOLD;
	var attacker_keys = ds_map_keys_to_array(victim.HitMap);
	if (!is_array(attacker_keys)) attacker_keys = [];

	for(var i = 0; i < array_length(attacker_keys); i++){
		var attacker_key = attacker_keys[i];
		var hit_stats = victim.HitMap[? attacker_key];
		var assist_damage = 0;

		if(ds_map_exists(hit_stats, "AssistDamageReceived")){
			assist_damage = ds_map_find_value(hit_stats, "AssistDamageReceived");
			ds_map_set(hit_stats, "AssistDamageReceived", 0);
		}

		if(attacker_key == killer_key || assist_damage <= assist_threshold){
			continue;
		}

		var assister = noone;
		if(IS_NET){
			assister = find_network_actor(attacker_key);
		}else{
			if(instance_exists(global.local_player) && attacker_key == global.local_player.network_id){
				assister = global.local_player;
			}else if(instance_exists(attacker_key)){
				assister = attacker_key;
			}
		}

		if(!instance_exists(assister) || (!is_other && assister.stats.Team == victim.stats.Team)){
			continue;
		}

		if(assister.object_index == oPlayer){
			assister.stats.Assists++;
			if(!IS_NET && assister.is_local){
				global.game_struct.Match_assists++;
			}
			if(IS_NET && oNetworkManager.is_server && assister.is_local){
				global.game_struct.Match_assists++;
			}
			if(!IS_NET && assister.is_local){
				var assist_key = is_other ? "Other_Assists" : (victim.object_index == oBot ? "Bot_Assists" : "Player_Assists");
				global.player_stats[$ assist_key] += 1;
				if(instance_exists(oGameController)){
					oGameController.assists++;
				}else if(instance_exists(oEggyEloRatingSystem)){
					oEggyEloRatingSystem.assists++;
				}
			}
		}else if(assister.object_index == oBot){
			assister.stats.Assists++;
		}else{
			continue;
		}

		if(IS_NET && assister.object_index == oPlayer && instance_exists(oNetworkManager) && oNetworkManager.is_server){
			with(oNetworkManager){
				var assister_stats = ds_map_find_value(player_stats, attacker_key);
				if(is_undefined(assister_stats)){
					assister_stats = ds_map_create();
					ds_map_set(assister_stats, "Kills", 0);
					ds_map_set(assister_stats, "Deaths", 0);
					ds_map_set(assister_stats, "Assists", 0);
					ds_map_set(assister_stats, "Money", 0);
					ds_map_add(player_stats, attacker_key, assister_stats);
				}else if(!ds_map_exists(assister_stats, "Assists")){
					ds_map_set(assister_stats, "Assists", 0);
				}

				var assist_key = is_other ? "Other_Assists" : (victim.object_index == oBot ? "Bot_Assists" : "Player_Assists");
				ds_map_set(assister_stats, assist_key, server_player_stat_value(assister_stats, assist_key) + 1);
				ds_map_set(assister_stats, "Assists", ds_map_find_value(assister_stats, "Assists") + 1);
			}
		}
	}
}

function hitmap_record_given(attacker, victim_key, victim_name, damage) {
	var attackerStatsMap = enemy_initialized(attacker, victim_key, victim_name);
	if(!is_undefined(attackerStatsMap)){
	    ds_map_replace(attackerStatsMap, "HitsGiven", ds_map_find_value(attackerStatsMap, "HitsGiven") + 1);
	    ds_map_replace(attackerStatsMap, "DamageGiven", ds_map_find_value(attackerStatsMap, "DamageGiven") + damage);
	}
}

function configure_blood_splash(blood, spray_dir, is_gui){
	var gui_mod = 1;
	if(is_gui){
		gui_mod = 1.5;
	}
	
	blood.movDir = random(360);
	if(spray_dir >= 0 && random(1) < 0.8){
		blood.movDir = spray_dir + random_range(-65, 65);
	}

	var shape_roll = random(1);
	if(shape_roll < 0.25){
		blood.image_xscale = random_range(1.5, 2.5) * gui_mod;
		blood.image_yscale = random_range(0.15, 0.5) * gui_mod;
		blood.image_angle = blood.movDir + random_range(-15, 15);
	}else{
		var drop_scale = shape_roll < 0.8 ? random_range(0.55, 1.25) : random_range(0.2, 0.45);
		blood.image_xscale = drop_scale * gui_mod;
		blood.image_yscale = drop_scale * random_range(0.75, 1.1) * gui_mod;
		blood.image_angle = random(360);
	}
}

// Skryta krev pouziva stejnou frontu otisku jako nabojnice a zasobniky.
function queue_blood_stain(pos_x, pos_y, blood_color, spray_dir) {
	var stain = {
		pos_x: pos_x + random_range(-12, 12),
		pos_y: pos_y + random_range(-12, 12),
		sprite: spr_BloodSplash,
		frame: irandom(sprite_get_number(spr_BloodSplash) - 1),
		image_blend: blood_color,
		image_alpha: 0.6
	};
	configure_blood_splash(stain, spray_dir, false);
	queue_particle_stain(stain);
}

function create_blood(splash_number, xx, yy, color, part_number, spray_dir = -1, blood_visible = true){
	if (!blood_visible) {
		// Na jeden skryty zasah nejvyse tri staticke otisky, zadne letici partikly.
		repeat (min(splash_number, 3)) queue_blood_stain(xx, yy, color, spray_dir);
		return;
	}
	repeat(splash_number){
		BloodSplash = instance_create_layer(xx, yy, "ItemsO", oBloodSplash);
		BloodSplash.image_blend = color;
		configure_blood_splash(BloodSplash, spray_dir, false);
		BloodSplash.sizeChange = random_range(BloodSplash.image_xscale / 7, BloodSplash.image_xscale / 5);
	}
	if(instance_exists(oParticleSystem)){
		var size_scale = clamp(.7 + part_number / 70, .75, 1.5);
		var line_number = part_number > 0 ? clamp(round(part_number / 2), 5, 25) : 0;
		part_type_size(oParticleSystem.BloodParticle, .25 * size_scale, 1.25 * size_scale, 0, .05);
		part_type_size_x(oParticleSystem.blood_line, .5 * size_scale, 1.4 * size_scale, 0, 0);
		part_type_size_y(oParticleSystem.blood_line, .7 * size_scale, 1.8 * size_scale, 0, 0);
		if(spray_dir >= 0){
			var directed_count = round(part_number * 0.8);
			part_type_direction(oParticleSystem.BloodParticle, spray_dir - 65, spray_dir + 65, 0, 0);
			part_particles_create_colour(global.ParticleSystem, xx, yy, oParticleSystem.BloodParticle, color, directed_count);
			part_number -= directed_count;
			var directed_lines = round(line_number * .8);
			part_type_direction(oParticleSystem.blood_line, spray_dir - 65, spray_dir + 65, 0, 0);
			part_particles_create_colour(global.ParticleSystem, xx, yy, oParticleSystem.blood_line, color, directed_lines);
			line_number -= directed_lines;
		}
		part_type_direction(oParticleSystem.BloodParticle, 0, 359, 0, 0);
		part_particles_create_colour(global.ParticleSystem, xx, yy, oParticleSystem.BloodParticle, color, part_number);
		part_type_direction(oParticleSystem.blood_line, 0, 359, 0, 0);
		part_particles_create_colour(global.ParticleSystem, xx, yy, oParticleSystem.blood_line, color, line_number);
	}	
}

function create_blood_gui(world_x, world_y, splash_number, color = c_red, spray_dir = -1, blood_visible = true){
	if (!blood_visible) return;
	
	// --- kamera (world) ---
	var cam_x1 = oDraw.ViewX;
	var cam_y1 = oDraw.ViewY;
	var cam_x2 = cam_x1 + oDraw.ViewW;
	var cam_y2 = cam_y1 + oDraw.ViewH;

	var cam_cx = cam_x1 + oDraw.ViewW * 0.5;
	var cam_cy = cam_y1 + oDraw.ViewH * 0.5;

	// --- směr od kamery k objektu ---
	var dir = point_direction(global.local_player.x, global.local_player.y, world_x, world_y);
	
	// Určení jednotkového vektoru směru u dsin je mínus, protože GM má invertnuté osy, mínus je nahoru
	var dx = dcos(dir);
	var dy = -dsin(dir);

	// --- hledání průsečíku s hranou kamery ---
	var t_min = 10000;
	var ix = cam_cx;
	var iy = cam_cy;

	if(dx != 0){
		var t = (cam_x1 - cam_cx) / dx;
		var yy = cam_cy + dy * t;
		if(t > 0 && yy >= cam_y1 && yy <= cam_y2 && t < t_min){ t_min = t; ix = cam_x1; iy = yy; }
		
		t = (cam_x2 - cam_cx) / dx;
		yy = cam_cy + dy * t;
		if(t > 0 && yy >= cam_y1 && yy <= cam_y2 && t < t_min){ t_min = t; ix = cam_x2; iy = yy; }
	}

	if(dy != 0){
		var t = (cam_y1 - cam_cy) / dy;
		var xx = cam_cx + dx * t;
		if(t > 0 && xx >= cam_x1 && xx <= cam_x2 && t < t_min){ t_min = t; ix = xx; iy = cam_y1; }
		
		t = (cam_y2 - cam_cy) / dy;
		xx = cam_cx + dx * t;
		if(t > 0 && xx >= cam_x1 && xx <= cam_x2 && t < t_min){ t_min = t; ix = xx; iy = cam_y2; }
	}

	// --- world → GUI ---
	var eps = 1;
	var on_left   = abs(ix - cam_x1) < eps;
	var on_right  = abs(ix - cam_x2) < eps;
	var on_top    = abs(iy - cam_y1) < eps;
	var on_bottom = abs(iy - cam_y2) < eps;
	var margin = 32;
	ix += dx * margin;
	iy += dy * margin;
	var gui_x = (ix - oDraw.ViewX) * (global.GuiW / oDraw.ViewW);
	var gui_y = (iy - oDraw.ViewY) * (global.GuiH / oDraw.ViewH);

	// --- směr rozprsku (od hrany do středu kamery) ---
	var splash_dir = point_direction(ix, iy, cam_cx, cam_cy);
	if(spray_dir >= 0 && abs(angle_difference(spray_dir, splash_dir)) < 90){
		splash_dir = spray_dir;
	}

	// --- spawn GUI blood ---
	for(var i = 0; i < splash_number; i ++){
		var range = 128;

		var s_x = gui_x;
		var s_y = gui_y;

		if(on_left || on_right){
			s_y += random_range(-range, range);
		}

		if(on_top || on_bottom){
			s_x += random_range(-range, range);
		}

		var blood = instance_create_layer(s_x, s_y, "ItemsO", oBloodSplash);
		blood.is_gui = true;
		blood.gui_x = s_x;
		blood.gui_y = s_y;

		configure_blood_splash(blood, splash_dir, true);
		blood.fric = min(random_range(splash_number/7, splash_number/5), .7);
		blood.image_alpha = random_range(.75, .85);
		blood.visible = false;
		blood.sizeChange = 0;
		blood.alphaChange = random_range(0.05, 0.0525);
		blood.image_blend = color;
		
	}

}


function add_body_blood(hit_object, hit_damage, body_part, impact_x, impact_y) {
	if(!instance_exists(hit_object) || (hit_object.object_index != oPlayer && hit_object.object_index != oBot && hit_object.object_index != oHostage) || hit_damage <= 0) return;

	var hit_delta_x = impact_x - hit_object.x;
	var hit_delta_y = impact_y - hit_object.y;
	var hit_cos = dcos(hit_object.RotationAngle);
	var hit_sin = dsin(hit_object.RotationAngle);
	var stain_pos_x = sprite_get_xoffset(hit_object.sprite_index) + (hit_delta_x * hit_cos - hit_delta_y * hit_sin) / hit_object.body_visual_scale;
	var stain_pos_y = sprite_get_yoffset(hit_object.sprite_index) + (hit_delta_x * hit_sin + hit_delta_y * hit_cos) / hit_object.body_visual_scale;
	var stain_scale = clamp(0.15 + hit_damage / 150, 0.15, 0.5) * random_range(0.85, 1.15);

	var stains = hit_object.body_blood_stains;
	if(array_length(stains) >= 24) array_delete(stains, 0, 1);
	array_push(stains, {
		pos_x: stain_pos_x,
		pos_y: stain_pos_y,
		body_part: body_part,
		prone: hit_object.object_index != oHostage && hit_object.image_index >= TEXTURES.prone && hit_object.image_index < TEXTURES.grenade_throw,
		frame: irandom(sprite_get_number(spr_BloodSplash) - 1),
		scale: stain_scale,
		angle: irandom(359),
		blend: body_part <= HITBOX.HeadProne ? c_maroon : c_white,
		alpha: min(random_range(0.2, 0.4) * (1 + hit_damage/100), 1)
	});
	hit_object.body_blood_stains = stains;
}

function send_hit(attacking_item, hit_object, BodyPart, impact_pos, equip_dur) {
    if (!IS_NET) { return;}
    if (hit_object.object_index != oPlayer && hit_object.object_index != oBot) return;

    var attacker_pid = attacking_item.stats.Owner_id;
    var victim_pid = hit_object.network_id;
    if (victim_pid < 0 || (attacker_pid < 0 && !oNetworkManager.is_server)) return;
	if (!oNetworkManager.is_server && attacker_pid != oNetworkManager.my_pid) return;

    var damage = hit_object.attack_damage;
    var weapon_id = attacking_item.stats.Item_id;
    var penetration_damage = attacking_item.stats.Penetration_damage;
    var shot_start_x = attacking_item.stats.Starting_x;
    var shot_start_y = attacking_item.stats.Starting_y;
    var projectile_id = -1;
    if (variable_instance_exists(attacking_item, "bullet_network_id")) {
        projectile_id = attacking_item.bullet_network_id;
    }

    with (oNetworkManager) {
        if (is_server) {
                server_process_hit(attacker_pid, victim_pid, damage, BodyPart, [impact_pos[0], impact_pos[1]], hit_object.aimpunch_speed_multiplier, hit_object.AimPunchMultiplier, [equip_dur[0], equip_dur[1], equip_dur[2]], weapon_id, penetration_damage, [shot_start_x, shot_start_y], projectile_id, true);
        } else if (is_connected) {
                buffer_seek(send_buffer, buffer_seek_start, 0);
                buffer_write(send_buffer, buffer_u8, PACKET.HIT);
                buffer_write(send_buffer, buffer_u32, send_sequence++);
                buffer_write(send_buffer, buffer_u16, attacker_pid);
                buffer_write(send_buffer, buffer_u16, victim_pid);
                buffer_write(send_buffer, buffer_f16, damage);
                buffer_write(send_buffer, buffer_s32, projectile_id);
                buffer_write(send_buffer, buffer_u16, weapon_id);
                buffer_write(send_buffer, buffer_f16, penetration_damage);
                buffer_write(send_buffer, buffer_f16, shot_start_x);
                buffer_write(send_buffer, buffer_f16, shot_start_y);
                buffer_write(send_buffer, buffer_u8, BodyPart);
                buffer_write(send_buffer, buffer_f16, impact_pos[0]);
                buffer_write(send_buffer, buffer_f16, impact_pos[1]);
				buffer_write(send_buffer, buffer_f16, hit_object.aimpunch_speed_multiplier);
				buffer_write(send_buffer, buffer_f16, hit_object.AimPunchMultiplier);
				buffer_write(send_buffer, buffer_f16, equip_dur[0]); ///Armour dur
				buffer_write(send_buffer, buffer_f16, equip_dur[1]); ///Helmet dur
				buffer_write(send_buffer, buffer_f16, equip_dur[2]); ///Shield dur

                network_send_udp(client_socket, server_ip, server_port, send_buffer, buffer_tell(send_buffer));
        }
    }
}

// Compare the source of the attack with the defender's facing, including 0/360.
function shield_blocks_hit(hit_object, source_x, source_y){
	var danger_dir = point_direction(hit_object.x, hit_object.y, source_x, source_y);
	return abs(angle_difference(danger_dir, hit_object.RotationAngle)) < 60;
}

function hostage_hit_particles(body_part, particle_count, impact_x, impact_y, spray_dir, blood_visible = true) {
	create_blood(particle_count, impact_x, impact_y, body_part <= HITBOX.HeadProne ? c_maroon : c_red, particle_count, spray_dir, blood_visible);
	play_sound(impact_x, impact_y, body_part <= HITBOX.HeadProne ? choose(snd_HeadShot1, snd_HeadShot2) : snd_BulletHit);
}

function hit_living_object(hit_object, BodyPart, attacking_item, ArmourID, HelmetID, ShieldID, impact_x, impact_y){
	if!(instance_exists(hit_object)){
		return;
	}
	
	var is_player = (hit_object.object_index == oPlayer);
	var is_bot = (hit_object.object_index == oBot);
	var is_hostage = (hit_object.object_index == oHostage);
	if (is_hostage) {
		if (IS_NET && !oNetworkManager.is_server) return;
		var particle_count = clamp(round(attacking_item.stats.Damage / 2), 1, 30);
		var spray_dir = attacking_item.object_index == oBullet ? attacking_item.direction : -1;
		hostage_hit_particles(BodyPart, particle_count, impact_x, impact_y, spray_dir, hit_object.Visible);
		var attacker = attacking_item.stats.Object;
		if (IS_NET) {
			var attacker_pid = attacking_item.stats.Owner_id;
			var attacker_stats = ds_map_find_value(oNetworkManager.player_stats, attacker_pid);
			if (attacker_pid >= 0 && attacker_pid < 256 && !is_undefined(attacker_stats)) {
				var previous_money = server_player_stat_value(attacker_stats, "Money");
				var money = max(0, previous_money - HOSTAGE_HIT_PENALTY);
				var penalty = max(0, previous_money - money);
				ds_map_set(attacker_stats, "Money", money);
				ds_map_set(attacker_stats, "Hostage_penalty", server_player_stat_value(attacker_stats, "Hostage_penalty") + penalty);
				var player = find_network_actor(attacker_pid);
				if (instance_exists(player)) player.stats.Money = money;
				if (attacker_pid == oNetworkManager.my_pid){
					global.player_stats.Money = money; 
					if (penalty > 0) damage_indicator("- " + string(penalty), oDraw.money_pos.xx, oDraw.money_pos.yy, c_red, spr_Coin, 0);
				}
				send_stats_broadcast();
			}
			server_hostage_damage_broadcast(hit_object, particle_count, BodyPart, impact_x, impact_y, spray_dir);
		} else if (instance_exists(attacker) && attacker.object_index == oPlayer && attacker.is_local) {
			global.player_stats.Money = max(0, global.player_stats.Money - HOSTAGE_HIT_PENALTY);
			attacker.stats.Money = global.player_stats.Money;
			damage_indicator("- " + string(HOSTAGE_HIT_PENALTY), oDraw.money_pos.xx, oDraw.money_pos.yy, c_red, spr_Coin, 0);	
		}
		return;
	}
	var has_godmode = false;
	var armour_id = ITEM.None;
	var helmet_id = ITEM.None;
	var shield_id = ITEM.None;
	var helmet_durability = 0;
	var armour_durability = 0;
	var shield_durability = 0;
	var blood_color = c_red;
	var data = -1;
	var hp = hit_object.stats.Health_points;
	var attacker = attacking_item.stats.Object;
	var attacker_team = TEAM.NONE;
	if (instance_exists(attacker)) attacker_team = attacker.object_index == oTank ? attacker.Team : attacker.stats.Team;
	if (global.ItemIndex[# attacking_item.stats.Item_id, ITEMSTATS.WeaponTypeClass] == WEAPON_CLASS.KNIFE
	&& instance_exists(attacker)) {
		attacking_item.stats.Starting_x = attacker.x;
		attacking_item.stats.Starting_y = attacker.y;
	}
	var is_bomb_damage = attacking_item.stats.Item_id == ITEM.Bomb;
	var is_tank_damage = attacking_item.object_index == oTank;

	if(IS_NET && (is_player || is_bot) && !oNetworkManager.is_server){
		send_hit(attacking_item, hit_object, BodyPart, [impact_x, impact_y], [0, 0, 0]);
		return;
	}

	if(IS_NET && (is_player || is_bot) && oNetworkManager.is_server){
		// An environmental laser has no player owner to pass through send_hit.
		if(attacking_item.object_index == oLaserEmitter || is_tank_damage){
			server_process_hit(attacking_item.stats.Owner_id, hit_object.network_id,
				attacking_item.stats.Damage, BodyPart, [impact_x, impact_y], 1, 0, [0, 0, 0],
				attacking_item.stats.Item_id, attacking_item.stats.Penetration_damage,
				[attacking_item.x, attacking_item.y], -1, true, is_tank_damage ? attacking_item : noone);
			return;
		}
		send_hit(attacking_item, hit_object, BodyPart, [impact_x, impact_y], [0, 0, 0]);
		return;
	}
	
	/* Networking */
	if(is_player){
		if(IS_NET && hit_object.is_remote){
			has_godmode = bit_state_has(hit_object.network_bit_state, PLAYER_FLAGS.GODMODE);
			armour_id = hit_object.network_armour_id;
			helmet_id = hit_object.network_helmet_id;
			shield_id = hit_object.network_shield_id;
			armour_durability = hit_object.network_armour_dur;
			helmet_durability = hit_object.network_helmet_dur;
			shield_durability = hit_object.network_shield_dur;
		}else{
			has_godmode = global.GodMode;
			armour_id = ArmourID;
			helmet_id = HelmetID;
			shield_id = ShieldID;
			helmet_durability = global.Inventory[# OtherSlot.Helmet, INDEX.slot_durability];
			armour_durability = global.Inventory[# OtherSlot.Armour, INDEX.slot_durability];
			shield_durability = global.Inventory[# OtherSlot.Shield, INDEX.slot_durability];
		}
	}
	/*************/
	
	if(is_bot){
		armour_id = hit_object.ArmourID;
		helmet_id = hit_object.HelmetID;
		shield_id = hit_object.ShieldID;
		armour_durability = hit_object.ArmourDurability[0];
		helmet_durability = hit_object.ArmourDurability[1];
		shield_durability = hit_object.ArmourDurability[2];
	}
	
	
	/* Offline gameplay  */
	if!(IS_NET){
		has_godmode = global.GodMode;	
		armour_id = ArmourID;
		helmet_id = HelmetID;
		shield_id = ShieldID;
	}
	/********************/
	
	if(is_bot){
		has_godmode = false;
	}
	
	/* Hit marker */
	if(instance_exists(attacker) && attacker.object_index == oPlayer && attacker.is_local == true && hit_object.Visible && !position_under_visible_roof(hit_object.x, hit_object.y)){
		oCrosshair.HitMarker = 0;
		if(BodyPart <= HITBOX.HeadProne){
			oCrosshair.HitMarker = 4;
		}
	}
	/**************/

	if(hp > 0 && has_godmode == false){
		var Damage = attacking_item.stats.Damage;
		var penetration_power = is_tank_damage ? 1 : global.ItemIndex[# attacking_item.stats.Item_id, ITEMSTATS.PenetrationPower];
		var aim_punch_modifier = clamp(penetration_power / (attacking_item.stats.Penetration_damage + 1), 0, 1);
		hit_object.attack_damage = Damage;
		
		/* Stealth damage with knife */
		if(global.ItemIndex[# attacking_item.stats.Item_id, ITEMSTATS.WeaponTypeClass] == WEAPON_CLASS.KNIFE){
			if(apply_stealth_damage(hit_object)){
				Damage *= STEALTH_DMG_MOD;
			}
		}
		hit_object.attack_damage = Damage;
		/*****************************/
		
		if(is_bot && instance_exists(attacker)
		&& variable_instance_exists(attacker, "stats")
		&& attacker_team != hit_object.stats.Team){
			hit_object.ChasingObject = attacker;
			with(hit_object){
				ChasingObjectSpot(chasing_time);
			}
		}
		
		if(BodyPart >= HITBOX.LegProne){
			DamageMultiplier = LEG_MULTIPLIER;
		}else if(BodyPart >= HITBOX.ArmNoWeapon){
			DamageMultiplier = ARM_MULTIPLIER;
		}else if(BodyPart >= HITBOX.BodyNoWeapon){
			DamageMultiplier = BODY_MULTIPLIER;
			if(armour_durability > 0 && global.ItemIndex[# armour_id, ITEMSTATS.Defense] == 1){
				hit_object.attack_damage *= penetration_power;
				aim_punch_modifier *= .05;
			}
		}else if(BodyPart >= HITBOX.Head){
			DamageMultiplier = HEADSHOT_MULTIPLIER;
			blood_color = c_maroon;
			if(helmet_durability > 0 && global.ItemIndex[# helmet_id, ITEMSTATS.Defense] == 1){
				hit_object.attack_damage *= penetration_power;
				aim_punch_modifier *= .05;
			}
		}

		hit_object.AimPunchMultiplier = aim_punch_modifier;
		hit_object.aimpunch_speed_multiplier = 1 - aim_punch_modifier;
		
		var shield_modifier = 1;
		var shield_source_x = attacking_item.stats.Starting_x;
		var shield_source_y = attacking_item.stats.Starting_y;
		// Blizko muze byt strela az za stitem
		var shield_attack_type = global.ItemIndex[# attacking_item.stats.Item_id, ITEMSTATS.Type];
		if (instance_exists(attacker) && (shield_attack_type == "Weapon"
		|| global.ItemIndex[# attacking_item.stats.Item_id, ITEMSTATS.WeaponTypeClass] == WEAPON_CLASS.KNIFE)) {
			shield_source_x = attacker.x;
			shield_source_y = attacker.y;
		}
		var shield_blocks = !is_tank_damage && hit_object.shield_equip && shield_durability > 0
			&& shield_blocks_hit(hit_object, shield_source_x, shield_source_y);
		if(shield_blocks){
			shield_modifier = global.ItemIndex[# shield_id, ITEMSTATS.Defense];
			play_sound(hit_object.x, hit_object.y, snd_BulletMetal, hit_object);
		}
		
		hit_object.attack_damage = ceil(hit_object.attack_damage * DamageMultiplier * (global.hard_mode == true ? 2 : 1) * shield_modifier);
		
		if (is_tank_damage) {
			hit_object.attack_damage = attacking_item.stats.Damage;
			aim_punch_modifier = 1;
			hit_object.AimPunchMultiplier = 1;
			hit_object.aimpunch_speed_multiplier = 0;
		}
		if(hit_object.attack_damage < 5){
			aim_punch_modifier = 0;
			hit_object.AimPunchMultiplier = 0;
			hit_object.aimpunch_speed_multiplier = 1;
		}else{
			hit_object.AimPunchTimer = hit_object.AimPunchTime;
		}
		
		if(hit_object.object_index == oBot){
			hit_object.enemy_aimpunch = hit_object.attack_damage * aim_punch_modifier;
		}
		if(attacking_item.object_index == oBullet){
			add_body_blood(hit_object, hit_object.attack_damage, BodyPart, impact_x, impact_y);
		}
		var blood_spray_dir = attacking_item.object_index == oBullet ? ((attacking_item.direction + 180) mod 360) : -1;
		create_blood(round(hit_object.attack_damage / 2), impact_x, impact_y, blood_color, round(hit_object.attack_damage / 2), blood_spray_dir + 180, hit_object.Visible);	
		
		if(!is_player || (is_player && hit_object.is_local == false)){
			if(point_distance(hit_object.x, hit_object.y, global.local_player.x, global.local_player.y) <= 192){						
				create_blood_gui(hit_object.x, hit_object.y, hit_object.attack_damage, BodyPart <= HITBOX.HeadProne ? c_maroon : c_red, blood_spray_dir, hit_object.Visible);
			}
		}
		
		if(is_player && hit_object.is_local == true){
			create_blood_gui(attacking_item.stats.Starting_x, attacking_item.stats.Starting_y, hit_object.attack_damage, BodyPart <= HITBOX.HeadProne ? c_maroon : c_red, blood_spray_dir, hit_object.Visible);	
		}

		var attacker_key = -1;
		var attacker_name = "";
		var victim_key = -1;
		var victim_name = "";

		#region Hitmap
		if (is_bomb_damage) {
			attacker_key = HITMAP_KEY_BOMB;
			attacker_name = tr_name(ITEM.Bomb);
		} else if (instance_exists(attacker)) {
		    if (attacker.object_index == oPlayer) {
		        attacker_key  = attacker.network_id;  // PID hráče
		        attacker_name = attacker.Name;
		    } else {
				///Bot
		        attacker_key  = attacker.id;
		        attacker_name = attacker.object_index == oTank ? attacking_item.stats.Owner_name : attacker.stats.Name;
		    }
		} else {
		    // Attacker neexistuje, respektive je přes siť
		    attacker_key  = attacking_item.stats.Owner_id;
		    attacker_name = attacking_item.stats.Owner_name;
		}

		if (is_player) {
		    victim_key  = hit_object.network_id;
		    victim_name = hit_object.Name;
		} else {
			// Pro bota
		    victim_key  = hit_object.id;
		    victim_name = hit_object.stats.Name;
		}
		
		var should_record_hitmap = !is_hostage;
		if (IS_NET && !oNetworkManager.is_server && is_player && hit_object.is_remote) {
			should_record_hitmap = false;
		}

		if (should_record_hitmap) {
			var hitmap_attacker = is_bomb_damage || (instance_exists(attacker) && attacker.object_index == oTank) ? noone : attacker;
			hitmap_record_hit(hit_object, hitmap_attacker, attacker_key, attacker_name, victim_key, victim_name, min(hit_object.attack_damage, hp));
		}
		
		#endregion
		
		// PID attackera (jen pro hráče)
		var attacker_pid = -1;
		if (instance_exists(attacker)) {
		    if (attacker.object_index == oPlayer) {
		        attacker_pid = attacker.network_id;
		    }
		} else {
		    // síťová střela – Owner_id je PID hráče
		    attacker_pid = attacking_item.stats.Owner_id;
		}
		
		var reward = global.ItemIndex[# attacking_item.stats.Item_id, ITEMSTATS.reward];

		if (hp <= hit_object.attack_damage) {
			if (!IS_NET && is_player && hit_object.is_local) {
				var death_key = "Other_Deaths";
				if (attacker != hit_object) {
					var attacker_type = instance_exists(attacker) ? attacker.object_index : attacking_item.stats.Object_index;
					if (attacker_type == oBot) death_key = "Bot_Deaths";
					if (attacker_type == oPlayer) death_key = "Player_Deaths";
				}
				global.player_stats[$ death_key] += 1;
			}
			if (!is_hostage && !(instance_exists(attacker) && attacker_team == hit_object.stats.Team)) {
				award_damage_assists(hit_object, attacker_key);
			}

			if (!IS_NET) {
				if(!is_hostage && instance_exists(attacker) && attacker.object_index == oPlayer && attacker.is_local){
					if (attacker_team == hit_object.stats.Team && attacker_key != victim_key) { /// Nesmi dostat penalizaci za zabiti sebe
						global.player_stats.Money = max(0, global.player_stats.Money - TEAM_KILL_PENALTY);
						damage_indicator("+ " + string(TEAM_KILL_PENALTY), oDraw.money_pos.xx, oDraw.money_pos.yy, c_red, spr_Coin, 0);	
					} else if (attacker_team != hit_object.stats.Team) {
						global.player_stats.Money += reward;
						if (reward > 0) damage_indicator("+ " + string(reward), oDraw.money_pos.xx, oDraw.money_pos.yy, MAIN_COLOR, spr_Coin, 0);	
						attacker.stats.Kills++;
						global.game_struct.Match_kills++;
						var kill_key = is_bot ? "Bot_Kills" : "Player_Kills";
						global.player_stats[$ kill_key] += 1;

						if(global.ranked_game){
							oGameController.kills++;
						}
					}
				}else if(!is_hostage && instance_exists(attacker) && attacker.object_index == oBot){
					if (attacker_team != hit_object.stats.Team) {
						attacker.stats.Kills++;
						attacker.stats.Money += reward;
					}
				}

				if(is_bot){
					hit_object.stats.Deaths++;
				}
		    } else if (oNetworkManager.is_server && !is_hostage) {
		        // MULTIPLAYER REWARD – jen host zapisuje statistiky (anti-cheat)
		        if (attacker_pid >= 0) {
		            with (oNetworkManager) {
		                var attacker_stats = ds_map_find_value(player_stats, attacker_pid);
		                if (is_undefined(attacker_stats)) {
		                    attacker_stats = ds_map_create();
		                    ds_map_set(attacker_stats, "Kills", 0);
		                    ds_map_set(attacker_stats, "Deaths", 0);
		                    ds_map_set(attacker_stats, "Assists", 0);
		                    ds_map_set(attacker_stats, "Money", 0);
		                    ds_map_add(player_stats, attacker_pid, attacker_stats);
		                }

		                ds_map_set(attacker_stats, "Kills", ds_map_find_value(attacker_stats, "Kills") + 1);
		                ds_map_set(attacker_stats, "Money", ds_map_find_value(attacker_stats, "Money") + reward);
		            }
		        }

		        if (is_player) {
		            var victim_pid = hit_object.network_id;
		            with (oNetworkManager) {
		                var victim_stats = ds_map_find_value(player_stats, victim_pid);
		                if (is_undefined(victim_stats)) {
		                    victim_stats = ds_map_create();
		                    ds_map_set(victim_stats, "Kills", 0);
		                    ds_map_set(victim_stats, "Deaths", 0);
		                    ds_map_set(victim_stats, "Assists", 0);
		                    ds_map_set(victim_stats, "Money", 0);
		                    ds_map_add(player_stats, victim_pid, victim_stats);
		                }
		                ds_map_set(victim_stats, "Deaths", ds_map_find_value(victim_stats, "Deaths") + 1);
		            }
		        }
		    }

		    hit_object.KilledByName = attacking_item.stats.Owner_name;
		    hit_object.KilledByWeapon = is_tank_damage ? "Tank" : tr_name(attacking_item.stats.Item_id);
			if(is_bot){
				hit_object.death_timestamp = current_time;
			}
			hit_object.stats.Health_points = -1;
		} else {
			statistics_hit("Health", hit_object.attack_damage, hit_object);
		}
		

	
		if (is_player) hit_object.AimPunchDir = irandom(sprite_get_number(spr_AimPunch) - 1);
		// Globalni zasahy patri pouze lokalnimu strelci, ne ostatnim botum.
		var counts_for_accuracy = attacking_item.object_index == oBullet
			&& (attacking_item.stats.Tracer_image == 0 || attacking_item.stats.Tracer_image == 3);
		if (!IS_NET && counts_for_accuracy && instance_exists(attacker)
		&& attacker.object_index == oPlayer && attacker.is_local && attacker_team != hit_object.stats.Team) {
			var stat_prefix = is_bot ? "Bot_" : "Player_";
			global.player_stats[$ stat_prefix + "Hit_shots"] += 1;
			oGameController.hit_shots++;
			if (BodyPart <= HITBOX.HeadProne) {
				global.player_stats[$ stat_prefix + "Headshot_hits"] += 1;
				oGameController.headshot_hits++;
				if (hp <= hit_object.attack_damage) {
					global.player_stats[$ stat_prefix + "Headshots"] += 1;
					oGameController.headshots++;
				}
			}
		}


		hit_effects(BodyPart, armour_id, helmet_id, shield_id, armour_durability, helmet_durability, shield_durability, impact_x, impact_y, attacking_item.stats.Object, hit_object, is_player, shield_blocks);

		
        if (IS_NET && is_player) {
			var synced_equip_dur = [
				hit_object.network_armour_dur,
				hit_object.network_helmet_dur,
				hit_object.network_shield_dur
			];

			if(is_player && hit_object.is_local){
				synced_equip_dur = [
					global.Inventory[# OtherSlot.Armour, INDEX.slot_durability],
					global.Inventory[# OtherSlot.Helmet, INDEX.slot_durability],
					global.Inventory[# OtherSlot.Shield, INDEX.slot_durability]
				];
			}

            send_hit(attacking_item, hit_object, BodyPart, [impact_x, impact_y], synced_equip_dur);
        }
		
		if (hit_object.Visible) damage_indicator("-" + string(round(hit_object.attack_damage)), impact_x, impact_y, c_white, spr_Icons, ICON.health);
		hit_object.attack_damage = 0; ///Nezapomenout vynulovat!!!!!
	}
}

function apply_stealth_damage(hit_object){
	if(hit_object.object_index == oBot){
		return hit_object.ChasingObjectSpotted == false;
	}else{
		return false;	
	}
}

function hit_effects(BodyPart, armour_id, helmet_id, shield_id, armour_durability, helmet_durability, shield_durability, impact_x, impact_y, attacking_object, hit_object, is_player, shield_blocks = false) {
	
	var randomDirection = random(360);
	
	if(instance_exists(attacking_object)){
		randomDirection = random_range(attacking_object.RotationAngle - 180 - 90, attacking_object.RotationAngle - 180 + 90);
	}
	
	if (shield_blocks && shield_durability > 0) {
		var dmg_loss = hit_object.attack_damage / 50 / global.ItemIndex[# shield_id, ITEMSTATS.Defense];
	    if (is_player) {
	        if (hit_object.is_local && hit_object.shield_equip == true) {
	            global.Inventory[# OtherSlot.Shield, INDEX.slot_durability] = max(global.Inventory[# OtherSlot.Shield, INDEX.slot_durability] - dmg_loss, 0);
	        } else {
	            hit_object.network_shield_dur = max(hit_object.network_shield_dur - dmg_loss, 0);
	        }
	    } else {
	        hit_object.ArmourDurability[2] = max(hit_object.ArmourDurability[2] - dmg_loss, 0);
	    }
	}

    // DAMAGE TO BODY
    if (BodyPart > HITBOX.HeadProne) {

        if (global.ItemIndex[# armour_id, ITEMSTATS.Defense] != 1 || armour_durability <= 0
        || BodyPart >= HITBOX.ArmNoWeapon) {

			play_sound(impact_x, impact_y, snd_BulletHit, attacking_object);

        } else {
            dmg_loss = hit_object.attack_damage / 50;
            if (is_player) {
                if (hit_object.is_local) {
                    global.Inventory[# OtherSlot.Armour, INDEX.slot_durability] = max(global.Inventory[# OtherSlot.Armour, INDEX.slot_durability] - dmg_loss, 0);
                } else {
                    hit_object.network_armour_dur = max(hit_object.network_armour_dur - dmg_loss, 0);
                }
            } else {
                hit_object.ArmourDurability[0] = max(hit_object.ArmourDurability[0] - dmg_loss, 0);
            }

            if (hit_object.Visible && global.DrawParticles && instance_exists(oParticleSystem)) {
                for (var i = 0; i < round(max(hit_object.attack_damage / 5, 10)); i++) {
                    part_type_direction(oParticleSystem.headshot_particle, randomDirection, randomDirection, 0, 0);
                    part_type_orientation(oParticleSystem.headshot_particle, randomDirection, randomDirection, 0, 0, false);
                    part_particles_create_colour(global.ParticleSystem, impact_x, impact_y, oParticleSystem.headshot_particle, c_gray, 1);
                }
            }

            var sound_effect = snd_BulletHitArmour1;

			play_sound(impact_x, impact_y, sound_effect, attacking_object);
        }

    } else {
		
        if (global.ItemIndex[# helmet_id, ITEMSTATS.Defense] != 1 || helmet_durability <= 0) {

            var sound_effect2 = choose(snd_HeadShot1, snd_HeadShot2);
			play_sound(impact_x, impact_y, sound_effect2, attacking_object);

        } else {
            var dmg_loss2 = hit_object.attack_damage / 50;

            if (is_player) {
                if (hit_object.is_local) {
                    global.Inventory[# OtherSlot.Helmet, INDEX.slot_durability] = max(global.Inventory[# OtherSlot.Helmet, INDEX.slot_durability] - dmg_loss2, 0);
                } else {
                    hit_object.network_helmet_dur = max(hit_object.network_helmet_dur - dmg_loss2, 0);
                }
            } else {
                hit_object.ArmourDurability[1] = max(hit_object.ArmourDurability[1] - dmg_loss2, 0);
            }

            if (hit_object.Visible && global.DrawParticles && instance_exists(oParticleSystem)) {
                for (var j = 0; j < round(max(hit_object.attack_damage / 5, 10)); j++) {
                    part_type_direction(oParticleSystem.headshot_particle, randomDirection, randomDirection, 0, 0);
                    part_type_orientation(oParticleSystem.headshot_particle, randomDirection, randomDirection, 0, 0, false);
                    part_particles_create(global.ParticleSystem, impact_x, impact_y, oParticleSystem.headshot_particle, 1);
                }
            }

			play_sound(impact_x, impact_y, snd_HeadShotHelmet, attacking_object);
        }
    }
}
