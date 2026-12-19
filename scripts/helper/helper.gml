// Spolecne funkce hosta i klienta: ID, hledani instanci, lokalni obsluha hrace a vybaveni.

#region Sitova ID a hledani hracu i botu

function find_network_actor(actor_id) {
	if (!IS_NET || is_undefined(actor_id) || actor_id < 0 || actor_id == 65535) return noone;
	if (actor_id < 256) return find_instance_by_network_id(oPlayer, actor_id);
	if (!ds_exists(oNetworkManager.bot_registry, ds_type_map)) return noone;
	var bot = ds_map_find_value(oNetworkManager.bot_registry, actor_id);
	if (is_undefined(bot) || is_struct(bot)) return noone;
	return instance_exists(bot) ? bot : noone;
}

function network_actor_stats(actor_id) {
	if (!IS_NET || is_undefined(actor_id)) return undefined;
	var actor = find_network_actor(actor_id);
	if (instance_exists(actor)) return actor.stats;
	if (actor_id >= 256 && actor_id != 65535 && ds_exists(oNetworkManager.bot_registry, ds_type_map)) {
		var bot_stats = ds_map_find_value(oNetworkManager.bot_registry, actor_id);
		if (is_struct(bot_stats)) return bot_stats;
	}
	return undefined;
}

function projectile_network_key(actor_id, projectile_id) {
	return string(actor_id) + ":" + string(projectile_id);
}

function compute_item_network_id() {
    with (oNetworkManager) {
        // Použij volné item id
        if (ds_stack_size(free_item_ids) > 0) {
            return ds_stack_pop(free_item_ids);
        }
    }
}

function compute_bird_network_id() {
    with (oNetworkManager) {
        // Použij volné bird id
        if (ds_stack_size(free_bird_ids) > 0) {
            return ds_stack_pop(free_bird_ids);
        }
    }
}

function compute_grenade_network_id() {
    with (oNetworkManager) {
        if (free_grenade_ids != -1 && ds_exists(free_grenade_ids, ds_type_stack) && ds_stack_size(free_grenade_ids) > 0) {
            return ds_stack_pop(free_grenade_ids);
        }
    }
    return irandom(65535);
}

function compute_airplane_network_id() {
    with (oNetworkManager) {
        if (free_airplane_ids != -1 && ds_exists(free_airplane_ids, ds_type_stack) && ds_stack_size(free_airplane_ids) > 0) {
            return ds_stack_pop(free_airplane_ids);
        }
    }
    return irandom(65535);
}

function find_instance_by_network_id(object, net_id) {
	with (object) {
	    if (network_id == net_id) {
	            return id;
	    }
	}
	return noone;
}

#endregion

#region Spolecne zasahy a statistiky hosta i klienta

function server_player_stat_value(stats, stat_name){
	if(is_undefined(stats) || !ds_map_exists(stats, stat_name)) return 0;
	return ds_map_find_value(stats, stat_name);
}

// Vozidla pouzivaji stejny HitMap a pravidla asistence jako zive objekty.
function record_other_damage(victim, damage, attacker_pid, attacker = noone) {
	if (IS_NET && !oNetworkManager.is_server) return;
	var attacker_key = attacker_pid;
	if (!IS_NET) {
		if (!instance_exists(attacker) || (attacker.object_index != oPlayer && attacker.object_index != oBot)) return;
		attacker_key = attacker.object_index == oPlayer ? attacker.network_id : attacker.id;
	} else if (attacker_pid < 0 || attacker_pid == 65535) return;
	var actual_damage = min(max(0, damage), max(0, victim.stats.Health_points));
	if (actual_damage <= 0) return;
	var hit_stats = enemy_initialized(victim, attacker_key, "");
	ds_map_set(hit_stats, "AssistDamageReceived", ds_map_find_value(hit_stats, "AssistDamageReceived") + actual_damage);
}

// Volame jen pri prechodu vozidla z kladnych HP na nulu.
function record_other_kill(victim, attacker_pid, attacker = noone) {
	if (IS_NET && !oNetworkManager.is_server) return;
	var killer_key = attacker_pid;
	if (!IS_NET && instance_exists(attacker)) killer_key = attacker.object_index == oPlayer ? attacker.network_id : attacker.id;
	award_damage_assists(victim, killer_key);
	if (IS_NET) {
		if (attacker_pid >= 0 && attacker_pid < 256) {
			var score_data = oNetworkManager.player_stats[? attacker_pid];
			if (!is_undefined(score_data)) ds_map_set(score_data, "Other_Kills", server_player_stat_value(score_data, "Other_Kills") + 1);
		}
		send_stats_broadcast();
	} else if (instance_exists(attacker) && attacker.object_index == oPlayer && attacker.is_local) {
		global.player_stats.Other_Kills++;
	}
}

// Server posílá součty za zápas; opakovaný nebo starší paket nic nepřičte dvakrát.
function apply_multiplayer_statistics(score_data){
	if (is_undefined(score_data)) return;
	with (oNetworkManager) {
		for (var stat_index = 0; stat_index < 15; stat_index++) {
			var stat_key = career_stat_keys[stat_index];
			var stat_total = server_player_stat_value(score_data, stat_key);
			var stat_added = max(0, stat_total - career_stat_totals[stat_index]);
			variable_struct_set(global.player_stats, stat_key, variable_struct_get(global.player_stats, stat_key) + stat_added);
			career_stat_totals[stat_index] = max(career_stat_totals[stat_index], stat_total);
		}
	}
}

function hit_remote_object(damage, object, BodyPart, impact_pos, hit_spd_mod, aimpunch_modifier, equip_dur, attacker_pid, attacker_item_id = ITEM.None){
	var previous_hp = object.stats.Health_points;
	var is_tank_hit = (attacker_pid == -1 || attacker_pid == 65535) && attacker_item_id == ITEM.None;
	var is_bot = object.object_index == oBot;
	if(attacker_item_id != ITEM.None
	&& global.ItemIndex[# attacker_item_id, ITEMSTATS.Type] == "Weapon"
	&& global.ItemIndex[# attacker_item_id, ITEMSTATS.WeaponTypeClass] != WEAPON_CLASS.KNIFE){
		add_body_blood(object, damage, BodyPart, impact_pos[0], impact_pos[1]);
	}
	
	var blood_color = c_red;
	if(BodyPart <= HITBOX.HeadProne){
		blood_color = c_maroon;
	}

	object.attack_damage = damage;

	var armour_id = global.Inventory[# OtherSlot.Armour, INDEX.slot_id];
	var helmet_id = global.Inventory[# OtherSlot.Helmet, INDEX.slot_id];
	var shield_id = global.Inventory[# OtherSlot.Shield, INDEX.slot_id];
	var update_local_inventory = true;
	if (is_bot) {
		armour_id = object.ArmourID;
		helmet_id = object.HelmetID;
		shield_id = object.ShieldID;
		update_local_inventory = false;
	}
	
	if(IS_NET && object.object_index == oPlayer){
		update_local_inventory = (object.network_id == oNetworkManager.my_pid);

		if(!update_local_inventory){
			armour_id = object.network_armour_id;
			helmet_id = object.network_helmet_id;
			shield_id = object.network_shield_id;
		}
	}

	if (object.Visible) damage_indicator("-" + string(damage), impact_pos[0], impact_pos[1], c_white, spr_Icons, ICON.health);
	var blood_attacker = find_network_actor(attacker_pid);
	var blood_spray_dir = instance_exists(blood_attacker) && attacker_item_id != ITEM.Bomb && attacker_item_id != ITEM.laser
		? ((point_direction(blood_attacker.x, blood_attacker.y, impact_pos[0], impact_pos[1]) + 180) mod 360)
		: -1;
	create_blood(round(damage / 5), impact_pos[0], impact_pos[1], blood_color, round(damage / 2), blood_spray_dir, object.Visible);
	if (is_bot && instance_exists(global.local_player) && point_distance(object.x, object.y, global.local_player.x, global.local_player.y) <= 192) {
		create_blood_gui(object.x, object.y, damage, blood_color, blood_spray_dir, object.Visible);
	}
	// Authoritative durability already includes blocking; do not subtract it again.
	var previous_shield_dur = is_bot ? object.ArmourDurability[2]
		: (update_local_inventory ? global.Inventory[# OtherSlot.Shield, INDEX.slot_durability] : object.network_shield_dur);
	if (equip_dur[2] < previous_shield_dur) play_sound(object.x, object.y, snd_BulletMetal, object);
	hit_effects(BodyPart, armour_id, helmet_id, shield_id,
	equip_dur[0], equip_dur[1], equip_dur[2], impact_pos[0], impact_pos[1], blood_attacker, object, !is_bot);
	statistics_hit("Health", damage, object);
	if (is_bot) object.ArmourDurability = [equip_dur[0], equip_dur[1], equip_dur[2]];

	if(IS_NET && (object.object_index == oPlayer || is_bot)){
		if (!is_bot) with(object){
			network_armour_dur = equip_dur[0];
			network_helmet_dur = equip_dur[1];
			network_shield_dur = equip_dur[2];
		}

		var attacker = blood_attacker;
		var attacker_name = is_tank_hit ? "Tank" : "Player " + string(attacker_pid);
		var hitmap_attacker_key = attacker_pid;
		var hitmap_attacker = attacker;
		var actor_stats = network_actor_stats(attacker_pid);
		if (!is_undefined(actor_stats)) attacker_name = actor_stats.Name;
		if ((attacker_pid == -1 || attacker_pid == 65535)
		&& (attacker_item_id == ITEM.red_laser || attacker_item_id == ITEM.yellow_laser || attacker_item_id == ITEM.blue_laser)) {
			attacker_name = tr_name(attacker_item_id);
		}
		if (attacker_item_id == ITEM.Bomb) {
			hitmap_attacker_key = HITMAP_KEY_BOMB;
			attacker_name = tr_name(ITEM.Bomb);
			hitmap_attacker = noone;
		}

		var should_record_hitmap = oNetworkManager.is_server
			|| (!is_bot && object.is_local)
			|| (instance_exists(attacker) && attacker.object_index == oPlayer && attacker.is_local);

		if(should_record_hitmap){
			var effective_damage = min(damage, max(previous_hp, 0));
			hitmap_record_hit(object, hitmap_attacker, hitmap_attacker_key, attacker_name, object.network_id, object.stats.Name, effective_damage);
		}
	}

	if(!IS_NET || update_local_inventory){
		global.Inventory[# OtherSlot.Armour, INDEX.slot_durability] = equip_dur[0];
		global.Inventory[# OtherSlot.Helmet, INDEX.slot_durability] = equip_dur[1];
		global.Inventory[# OtherSlot.Shield, INDEX.slot_durability] = equip_dur[2];
	}
	if (damage >= 5 && (is_bot || is_tank_hit || (previous_hp > damage && !object.death_handled))) {
		with(object){
			AimPunchDir = irandom(sprite_get_number(spr_AimPunch) - 1);
			AimPunchTimer = AimPunchTime;
			AimPunchMultiplier = aimpunch_modifier;
			aimpunch_speed_multiplier = hit_spd_mod;
		}
	}
	if (is_bot && oNetworkManager.is_server && instance_exists(blood_attacker)
	&& blood_attacker.stats.Team != object.stats.Team) {
		object.ChasingObject = blood_attacker;
		with (object) ChasingObjectSpot(chasing_time);
	}
}

#endregion

#region Obecne pomocne funkce a diagnostika

function bit_state_has(st, flag){ 
	return (st & flag) != 0; 
}

function write_debug(text, file_name = "debug_log.txt"){
	var f = file_text_open_append(file_name);
	file_text_write_string(f, string(text));
	file_text_write_string(f, "\n");
	file_text_close(f);	
}

// Zavreme soubor po kazdem zaznamu, aby posledni stopa zustala i po nativnim padu.
function shutdown_trace(stage_text) {
    var trace_line = "[Shutdown " + string(current_time) + "] " + stage_text;
    write_debug(trace_line, "shutdown_log.txt");
    show_debug_message(trace_line);
}

#endregion

#region Spolecna obsluha hracu, tymu a cilu

function find_laser_emitter_at(pos_x, pos_y) {
	var laser_inst = instance_nearest(pos_x, pos_y, oLaserEmitter);
	if (instance_exists(laser_inst) && abs(laser_inst.x - pos_x) < .5 && abs(laser_inst.y - pos_y) < .5) {
		return laser_inst;
	}
	return noone;
}

function get_local_player(){
    with (oPlayer) {
        if (is_local == true) {
            return id;
        }
    }
    return noone;
}

function create_local_player(pid, spawn_pos = undefined) {
    // Hráč vložený do místnosti už má výbavu a vlastní GUI; nevytváříme druhého.
    var player = get_local_player();
	if (oNetworkManager.is_server) {
		var fallback_x = instance_exists(player) ? player.respawn_x : 200;
		var fallback_y = instance_exists(player) ? player.respawn_y : 200;
		spawn_pos = server_choose_player_spawn(fallback_x, fallback_y, instance_exists(player) ? player.stats.Team : TEAM.NONE);
	}
    if (instance_exists(player)) {
		player.x = spawn_pos[0];
		player.y = spawn_pos[1];
		player.target_x = player.x;
		player.target_y = player.y;
        player.network_id = pid;
        player.is_remote = false;
    } else {
        player = instance_create_layer(spawn_pos[0], spawn_pos[1], "LivingO", oPlayer,
			{network_id: pid, is_local: true, is_remote: false});
    }
    global.local_player = player;
    
    // Store player data
    with (oNetworkManager) {
        var player_data = ds_map_create();
        ds_map_add(player_data, "x", player.x);
        ds_map_add(player_data, "y", player.y);
        ds_map_add(player_data, "dir", player.RotationAngle);
        ds_map_add(player_data, "state", 0);
        ds_map_add(player_data, "moving_state", player.moving_state);
        ds_map_add(player_data, "Team", player.stats.Team);
        ds_map_add(player_data, "hp", player.stats.Health_points);
        
        // Initialize equipment with current values
        ds_map_add(player_data, "helmet_id", global.Inventory[# OtherSlot.Helmet, INDEX.slot_id]);
        ds_map_add(player_data, "helmet_dur", global.Inventory[# OtherSlot.Helmet, INDEX.slot_durability]);
        ds_map_add(player_data, "armour_id", global.Inventory[# OtherSlot.Armour, INDEX.slot_id]);
        ds_map_add(player_data, "armour_dur", global.Inventory[# OtherSlot.Armour, INDEX.slot_durability]);
        ds_map_add(player_data, "shield_id", global.Inventory[# OtherSlot.Shield, INDEX.slot_id]);
        ds_map_add(player_data, "shield_dur", global.Inventory[# OtherSlot.Shield, INDEX.slot_durability]);
        ds_map_add(player_data, "weapon_id", global.Inventory[# player.WeaponID, INDEX.slot_id]);
        ds_map_add(player_data, "weapon_scope", global.Inventory[# player.WeaponID, INDEX.slot_scope]);
        ds_map_add(player_data, "weapon_barrel", global.Inventory[# player.WeaponID, INDEX.slot_barrel]);
        ds_map_add(player_data, "weapon_grip", global.Inventory[# player.WeaponID, INDEX.slot_grip]);
        ds_map_add(player_data, "weapon_suppressor", global.Inventory[# player.WeaponID, INDEX.slot_suppressor]);
        ds_map_add(player_data, "weapon_ammo", global.Inventory[# player.WeaponID, INDEX.slot_ammo]);
        ds_map_add(player_data, "weapon_clip_ammo", global.Inventory[# player.WeaponID, INDEX.slot_clip_ammo]);
        
        ds_map_add(player_states, pid, player_data);
		if (is_server) {
			ds_map_set(player_data, "rating_ep", global.game_struct.Multi_ep);
			ds_map_set(player_data, "rating_rd", global.game_struct.Multi_rd);
			ds_map_set(player_data, "rating_games", global.game_struct.Multi_history.Played_games);
		}
		if (is_server && !ds_map_exists(player_stats, pid)) {
			var host_stats = ds_map_create();
			ds_map_add(host_stats, "Kills", 0);
			ds_map_add(host_stats, "Assists", 0);
			ds_map_add(host_stats, "Deaths", 0);
			ds_map_add(host_stats, "Money", global.player_stats.Money);
			ds_map_add(host_stats, "InaccuracyModifier", global.PlayerInaccuracy);
			ds_map_add(player_stats, pid, host_stats);
		}
    }
    
    return player;
}

/// @function create_remote_player(pid, x_pos, y_pos)
function apply_remote_player_network_state(player, pid) {
    if (!instance_exists(player) || !instance_exists(oNetworkManager)) return;

    var player_data = ds_map_find_value(oNetworkManager.player_states, pid);
    if (is_undefined(player_data)) return;

    var dir = ds_map_find_value(player_data, "dir");
    var bit_state = ds_map_find_value(player_data, "state");
    var moving_state_id = ds_map_find_value(player_data, "moving_state");
    var team_id = ds_map_find_value(player_data, "Team");
    var item_use_id = ds_map_find_value(player_data, "item_use_id");
    var hp = ds_map_find_value(player_data, "hp");
    var helmet_id = ds_map_find_value(player_data, "helmet_id");
    var helmet_dur = ds_map_find_value(player_data, "helmet_dur");
    var armour_id = ds_map_find_value(player_data, "armour_id");
    var armour_dur = ds_map_find_value(player_data, "armour_dur");
    var shield_id = ds_map_find_value(player_data, "shield_id");
    var shield_dur = ds_map_find_value(player_data, "shield_dur");
    var weapon_id = ds_map_find_value(player_data, "weapon_id");
    var weapon_scope = ds_map_find_value(player_data, "weapon_scope");
    var weapon_barrel = ds_map_find_value(player_data, "weapon_barrel");
    var weapon_grip = ds_map_find_value(player_data, "weapon_grip");
    var weapon_suppressor = ds_map_find_value(player_data, "weapon_suppressor");

    with (player) {
        if (!is_undefined(dir)) {
            RotationAngle = dir;
            target_direction = dir;
        }
        if (!is_undefined(bit_state)) {
            network_bit_state = bit_state;
            network_throw_grenade = (bit_state & PLAYER_FLAGS.THROWING_GRENADE) != 0;
			defusing = (bit_state & PLAYER_FLAGS.DEFUSING) != 0;
        }
        if (!is_undefined(moving_state_id)) {
            network_moving_state = moving_state_id;
            moving_state = moving_state_id;
        }
        if (!is_undefined(team_id)) stats.Team = team_id;
        if (!is_undefined(item_use_id)) network_item_use_id = item_use_id;
        if (!is_undefined(hp) && !is_undefined(stats)) stats.Health_points = hp;

        if (!is_undefined(helmet_id)) network_helmet_id = helmet_id;
        if (!is_undefined(helmet_dur)) network_helmet_dur = helmet_dur;
        if (!is_undefined(armour_id)) network_armour_id = armour_id;
        if (!is_undefined(armour_dur)) network_armour_dur = armour_dur;
        if (!is_undefined(shield_id)) network_shield_id = shield_id;
        if (!is_undefined(shield_dur)) network_shield_dur = shield_dur;

        if (!is_undefined(weapon_id)) network_weapon_id = weapon_id;
        if (!is_undefined(weapon_scope)) network_scope = weapon_scope;
        if (!is_undefined(weapon_barrel)) network_barrel = weapon_barrel;
        if (!is_undefined(weapon_grip)) network_grip = weapon_grip;
        if (!is_undefined(weapon_suppressor)) network_suppressor = weapon_suppressor;
    }
}

// Kapacitu zabírají pouze skuteční hráči, včetně mrtvých; bot může uvolnit místo.
function multiplayer_team_player_count(selected_team, excluded_pid = -1) {
	if (!IS_NET) return 0;
	var player_count = 0;
	var player_ids = ds_map_keys_to_array(oNetworkManager.player_states);
	if (!is_array(player_ids)) player_ids = [];
	for (var player_index = 0; player_index < array_length(player_ids); player_index++) {
		var player_pid = player_ids[player_index];
		if (player_pid == excluded_pid) continue;
		if (server_player_state_value(player_pid, "Team", TEAM.NONE) == selected_team) player_count++;
	}
	return player_count;
}

function multiplayer_team_has_room(selected_team, excluded_pid = -1) {
	if (!IS_NET) return true;
	var team_limit = max(0, floor(global.MapProperties[# global.MapID, MAP_STAT.max_players]));
	return multiplayer_team_player_count(selected_team, excluded_pid) < team_limit;
}

// Shared by the team menu and the console command. Multiplayer uses TEAM_SELECT.
function change_player_team(selected_team) {
	if (!instance_exists(global.local_player)
	|| (selected_team != TEAM.POLICE && selected_team != TEAM.TERRORIST)) return false;
	if (IS_NET) {
		if (global.local_player.stats.Team != selected_team && !multiplayer_team_has_room(selected_team, oNetworkManager.my_pid)) {
			console_write_debug(tr("Team_full"));
			return false;
		}
		if (oNetworkManager.is_server) {
			return server_set_player_team(oNetworkManager.my_pid, selected_team);
		}
		send_team_select_client(selected_team);
		return true;
	}

	var previous_team = global.local_player.stats.Team;
	if (previous_team == selected_team) return true;
	global.player_stats.Player_team = selected_team;
	global.local_player.stats.Team = selected_team;
	if (previous_team == TEAM.POLICE && selected_team == TEAM.TERRORIST) {
		// Policejní cíl nesmí blokovat položení vlastní bomby po změně týmu.
		instance_activate_object(oBomb);
		with (oBomb) instance_destroy(); // Clean Up resetuje příznak i časovač položené bomby.
		global.bomb_time = IS_NET == false ? BOMB_TIME_SINGLE : BOMB_TIME;
	}
	if (previous_team != TEAM.NONE) {
		var previous_wins = global.game_struct.Rounds_win;
		global.game_struct.Rounds_win = global.game_struct.Rounds_lost;
		global.game_struct.Rounds_lost = previous_wins;
	}
	if (room == rm_Desert && previous_team == TEAM.NONE) {
		with (oBot) {
			stats.Team = stats.Team == TEAM.NONE ? selected_team
				: (selected_team == TEAM.POLICE ? TEAM.TERRORIST : TEAM.POLICE);
			sprite_index = get_player_team_sprite(stats.Team);
			has_defuse_kit = stats.Team == TEAM.POLICE && has_defuse_kit;
		}
	}
	init_bot_db(global.MapID);
	instance_activate_object(oInterestPoint);
	with (oInterestPoint) update_interest();
	create_police_objective_bomb();
	save_game();
	return true;
}

// Singleplayer police can win by defusing this bomb or rescuing a hostage.
function create_police_objective_bomb() {
	if (IS_NET || global.player_stats.Player_team != TEAM.POLICE
	|| !instance_exists(oGameController) || instance_exists(oBomb)) return;
	var bomb_areas = global.MapProperties[# global.MapID, MAP_STAT.BombAreas];
	var area_keys = ds_map_keys_to_array(bomb_areas);
	if (!is_array(area_keys)) area_keys = [];
	if (array_length(area_keys) == 0) return;
	var area = bomb_areas[? area_keys[irandom(array_length(area_keys) - 1)]];
	global.bomb_time = 600 * game_get_speed(gamespeed_fps);
	var bomb = instance_create_layer(random_range(area[0], area[2]), random_range(area[1], area[3]), "ItemsO", oBomb);
	bomb.image_angle = irandom(359);
}

function find_nearest_available_hostage(xpos, ypos) {
	var nearest_hostage = noone;
	var nearest_distance = infinity;
	var hostage_count = instance_number(oHostage);

	for (var i = 0; i < hostage_count; i++) {
		var hostage = instance_find(oHostage, i);
		if (instance_exists(hostage) && !hostage.rescuing) {
			var hostage_distance = point_distance(xpos, ypos, hostage.x, hostage.y);
			if (hostage_distance < nearest_distance) {
				nearest_distance = hostage_distance;
				nearest_hostage = hostage;
			}
		}
	}

	return nearest_hostage;
}

function position_in_bomb_area(_x, _y, _map_id = global.MapID){
	if(_map_id < 0 || _map_id >= MAP.Total){
		return false;
	}

	var bomb_areas = global.MapProperties[# _map_id, MAP_STAT.BombAreas];
	if(!ds_exists(bomb_areas, ds_type_map)){
		return false;
	}

	var area_key = ds_map_find_first(bomb_areas);
	while(!is_undefined(area_key)){
		var area = bomb_areas[? area_key];
		if(is_array(area) && array_length(area) >= 4
		&& point_in_rectangle(_x, _y, area[0], area[1], area[2], area[3])){
			return true;
		}
		area_key = ds_map_find_next(bomb_areas, area_key);
	}

	return false;
}

function find_living_player_teammate(team, excluded_player = noone) {
	var player_count = instance_number(oPlayer);
	for (var player_index = 0; player_index < player_count; player_index++) {
		var player = instance_find(oPlayer, player_index);
		if (instance_exists(player)
		&& player != excluded_player
		&& player.stats.Team == team
		&& player.stats.Health_points > 0) {
			return player;
		}
	}
	return noone;
}

function create_remote_player(pid, x_pos, y_pos) {
    if (!layer_exists("LivingO")) return noone;
    var player = instance_create_layer(x_pos, y_pos, "LivingO", oPlayer,
		{network_id: pid, is_local: false, is_remote: true});
    player.target_x = x_pos;
    player.target_y = y_pos;
    apply_remote_player_network_state(player, pid);
	var player_stats = ds_map_find_value(oNetworkManager.player_stats, pid);
	if (!is_undefined(player_stats) && ds_map_exists(player_stats, "InaccuracyModifier")) {
		player.inaccuracy_modifier = ds_map_find_value(player_stats, "InaccuracyModifier");
	}

    return player;
}

#endregion

#region Spolecna obsluha predmetu a vybaveni

function equip_network_propagate(){
	/* oPlayer local function */
	if (is_local && IS_NET) {
		oNetworkManager.equipment_sync = true;

		// pokud je to server hráč (pid 0), musí aktualizovat player_states
		if (oNetworkManager.is_server) {
			var data = ds_map_find_value(oNetworkManager.player_states, network_id);
			if (is_undefined(data)) {
				data = ds_map_create();
				ds_map_add(oNetworkManager.player_states, network_id, data);
			}

			ds_map_set(data, "helmet_id",  global.Inventory[# OtherSlot.Helmet, INDEX.slot_id]);
			ds_map_set(data, "helmet_dur", global.Inventory[# OtherSlot.Helmet, INDEX.slot_durability]);
			ds_map_set(data, "armour_id",  global.Inventory[# OtherSlot.Armour, INDEX.slot_id]);
			ds_map_set(data, "armour_dur", global.Inventory[# OtherSlot.Armour, INDEX.slot_durability]);
			ds_map_set(data, "shield_id",  global.Inventory[# OtherSlot.Shield, INDEX.slot_id]);
			ds_map_set(data, "shield_dur", global.Inventory[# OtherSlot.Shield, INDEX.slot_durability]);
		}
	}
}

function weapon_network_propagate(){
	/* oPlayer local function */
	if (is_local && IS_NET) {
		oNetworkManager.weapon_sync = true;

		// pokud je to server hráč (pid 0), musí aktualizovat player_states
		if (oNetworkManager.is_server) {
			var data = ds_map_find_value(oNetworkManager.player_states, network_id);
			if (is_undefined(data)) {
				data = ds_map_create();
				ds_map_add(oNetworkManager.player_states, network_id, data);
			}

			ds_map_set(data, "weapon_id", global.Inventory[# WeaponID, INDEX.slot_id]);
			ds_map_set(data, "weapon_scope", global.Inventory[# WeaponID, INDEX.slot_scope]);
			ds_map_set(data, "weapon_barrel", global.Inventory[# WeaponID, INDEX.slot_barrel]);
			ds_map_set(data, "weapon_grip", global.Inventory[# WeaponID, INDEX.slot_grip]);
			ds_map_set(data, "weapon_suppressor", global.Inventory[# WeaponID, INDEX.slot_suppressor]);
			ds_map_set(data, "weapon_ammo", global.Inventory[# WeaponID, INDEX.slot_ammo]);
			ds_map_set(data, "weapon_clip_ammo", global.Inventory[# WeaponID, INDEX.slot_clip_ammo]);
		}
	}
}

/// @function destroy_pickup_instance(inst_id)
/// Routes pickup destruction through the networking layer when available
function destroy_pickup_instance(inst_id) {
    if (!instance_exists(inst_id)) return;

    if (inst_id.object_index == oItems && IS_NET) {
        request_item_pickup(inst_id);
    } else {
		instance_destroy(inst_id);
    }
}

function request_item_pickup(inst_id) {
	if (!instance_exists(inst_id) || !instance_exists(global.local_player)
	|| global.local_player.stats.Health_points <= 0 || is_inventory_full(inst_id.image_index)
	|| inst_id.network_id < 0 || inst_id.network_spawn_sequence < 0) return false;
	if (inst_id.image_index == ITEM.Bomb && global.local_player.stats.Team != TEAM.TERRORIST) return false;
	if (item_loadout_full(inst_id.image_index)) return false;
	if (oNetworkManager.is_server) {
		return server_process_item_pickup(oNetworkManager.my_pid, inst_id.network_id, inst_id.network_spawn_sequence, oNetworkManager.send_sequence++, false);
	}
	if (!oNetworkManager.is_connected || is_struct(oNetworkManager.pending_pickup)) return false;
	oNetworkManager.pending_pickup = {net_id: inst_id.network_id, spawn_sequence: inst_id.network_spawn_sequence,
		request_id: oNetworkManager.send_sequence, retry_at: 0, returning: false};
	send_item_pickup_request();
	return true;
}

function request_item_drop(ID, PositionX, PositionY, ObjectAmmo = -1, ObjectClipAmmo = -1, ObjectDurability = -1,ObjectAmount = 1, OWSA = -1, OWBA = -1, OWGA = -1, OWsuppressorA = -1){
    // V singleplayeru rovnou dropni item
    if (!IS_NET) {
        var dropped_item = ItemDrop(ID, PositionX, PositionY,
            ObjectAmmo, ObjectClipAmmo, ObjectDurability,
            ObjectAmount, OWSA, OWBA, OWGA, OWsuppressorA);
        if (instance_exists(dropped_item)) dropped_item.Visible = true;
        return;
    }else{
	    with (oNetworkManager) {
	        if (is_server) {
	            // Servere prostě to udělej rovnou
	            ItemDrop(ID, PositionX, PositionY,
	                ObjectAmmo, ObjectClipAmmo, ObjectDurability,
	                ObjectAmount, OWSA, OWBA, OWGA, OWsuppressorA, my_pid);
	        } else {
	            // Kliente pošli request o dropnutí itemu
	            buffer_seek(send_buffer, buffer_seek_start, 0);
	            buffer_write(send_buffer, buffer_u8,  PACKET.OBJECT_SYNC);
	            buffer_write(send_buffer, buffer_u32, send_sequence++);
	            buffer_write(send_buffer, buffer_u8,  0); // creatnutí itemu
	            buffer_write(send_buffer, buffer_u32, round_reset_sequence);

	            buffer_write(send_buffer, buffer_u8,  ID);
				buffer_write(send_buffer, buffer_u16, oItems);
	            buffer_write(send_buffer, buffer_f16, PositionX);
	            buffer_write(send_buffer, buffer_f16, PositionY);
	            buffer_write(send_buffer, buffer_u8,  OWSA);
	            buffer_write(send_buffer, buffer_u8,  OWBA);
	            buffer_write(send_buffer, buffer_u8,  OWGA);
	            buffer_write(send_buffer, buffer_u8,  OWsuppressorA);
	            buffer_write(send_buffer, buffer_s16, ObjectClipAmmo);
	            buffer_write(send_buffer, buffer_s16, ObjectAmmo);
	            buffer_write(send_buffer, buffer_f16, ObjectDurability);
				buffer_write(send_buffer, buffer_u16, ObjectAmount);

	            network_send_udp(client_socket, server_ip, server_port, send_buffer, buffer_tell(send_buffer));
	        }
	    }
	}
}

#endregion

#region Spolecny reset zapasu

// Restart the world while the persistent network manager keeps its sockets and client IDs.
function restart_multiplayer_match() {
	with (oNetworkManager) {
		var player_ids = ds_map_keys_to_array(player_states);
		if (!is_array(player_ids)) player_ids = [];
		for (var i = 0; i < array_length(player_ids); i++) {
			var pid = player_ids[i];
			var data = player_states[? pid];
			if (is_server && pid != my_pid) {
				var rating_ep = data[? "rating_ep"];
				var rating_rd = data[? "rating_rd"];
				var rating_games = data[? "rating_games"];
				var sudo_enabled = data[? "sudo"];
				ds_map_clear(data);
				data[? "rating_ep"] = rating_ep;
				data[? "rating_rd"] = rating_rd;
				data[? "rating_games"] = rating_games;
				data[? "sudo"] = sudo_enabled;
				data[? "Team"] = TEAM.NONE;
			} else {
				ds_map_destroy(data);
				ds_map_delete(player_states, pid);
			}
		}

		var stat_ids = ds_map_keys_to_array(player_stats);
		if (!is_array(stat_ids)) stat_ids = [];
		for (var i = 0; i < array_length(stat_ids); i++) {
			var score_data = player_stats[? stat_ids[i]];
			ds_map_clear(score_data);
			score_data[? "Kills"] = 0;
			score_data[? "Assists"] = 0;
			score_data[? "Deaths"] = 0;
			score_data[? "Money"] = ROUND_STARTING_MONEY;
			score_data[? "InaccuracyModifier"] = 1;
		}

		team_round_wins = array_create(TEAM.TERRORIST + 1, 0);
		career_stat_totals = array_create(15, 0);
		last_round_winner = TEAM.NONE;
		last_round_menu_score = 0;
		round_resolved = false;
		next_round_at = -1;
		team_bomb_bought = false;
		last_inventory_snapshot = "";
		pending_pickup = undefined;
		game_win_diamond_granted = false;
		// Sdílená pravidla hosta i klientovu SP zálohu zachováme mezi zápasy.
		final_rating_roster = [];
		pending_buy_item = ITEM.None;
		equipment_sync = true;
		weapon_sync = true;
		ds_map_clear(destructible_states);
		ds_map_clear(projectiles_seen);
		ds_map_clear(receive_sequences);
		ds_map_clear(bot_remove_sequences);
		bot_roster = [];
		bot_roster_sequence = -1;
		bot_refresh_at = 0;
		bot_request_at = 0;
		round_reset_sequence = 0;
		clear_round_items = false;
	}

	global.game_struct.Current_round = 1;
	global.game_struct.Rounds_win = 0;
	global.game_struct.Rounds_lost = 0;
	global.game_struct.Match_kills = 0;
	global.game_struct.Match_assists = 0;
	global.game_struct.Match_deaths = 0;
	global.game_struct.Win_streak = array_create(2, 0);
	global.game_struct.Loss_streak = array_create(2, 0);
	global.BotMatchStats = [];
	for (var i = 0; i < MAX_ROUNDS; i++) {
		global.game_struct.Kills_per_round[i] = 0;
		global.game_struct.Headshots_per_round[i] = 0;
		global.game_struct.Playing_time_per_round[i] = 0;
	}
	global.player_stats.Player_team = TEAM.NONE;
	global.player_stats.Money = ROUND_STARTING_MONEY;
	global.GodMode = false;
	global.PlayerInaccuracy = 1;
	global.time_step = 1;
	global.bomb_planted = false;
	global.bomb_timer = 0;
	global.bomb_planter_pid = -1;
	ds_grid_clear(global.Inventory, 0);
	ds_grid_clear(global.MouseSlot, 0);
	reset_player_door_keys();

	instance_activate_all();
	room_restart();
}

#endregion

#region Spolecna obsluha kulometu

function find_machine_gun_at(_x, _y) {
	var nearest_gun = instance_nearest(_x, _y, oMachineGun);
	if (instance_exists(nearest_gun) && point_distance(_x, _y, nearest_gun.x, nearest_gun.y) <= 2) {
		return nearest_gun;
	}
	return noone;
}

function find_machine_gun_by_pid(_pid) {
	var gun_count = instance_number(oMachineGun);
	for (var i = 0; i < gun_count; i++) {
		var gun = instance_find(oMachineGun, i);
		if (instance_exists(gun) && gun.operator_pid == _pid) return gun;
	}
	return noone;
}

function mount_local_player_to_machine_gun(_player, _gun) {
	if (!instance_exists(_player) || !instance_exists(_gun)) return false;

	global.Inventory[# OtherSlot.Primary, INDEX.slot_id] = _gun.stats.Id;
	global.Inventory[# OtherSlot.Primary, INDEX.slot_scope] = _gun.stats.Slot_scope;
	global.Inventory[# OtherSlot.Primary, INDEX.slot_barrel] = _gun.stats.Slot_barrel;
	global.Inventory[# OtherSlot.Primary, INDEX.slot_grip] = _gun.stats.Slot_grip;
	global.Inventory[# OtherSlot.Primary, INDEX.slot_suppressor] = _gun.stats.Slot_suppressor;
	global.Inventory[# OtherSlot.Primary, INDEX.slot_ammo] = _gun.stats.Ammo;
	global.Inventory[# OtherSlot.Primary, INDEX.slot_clip_ammo] = _gun.stats.Clip_ammo;

	_player.WeaponID = OtherSlot.Primary;
	_player.WeaponNumber = 0;
	_player.Moving = false;
	_player.Reloading = false;
	_player.ReloadTime = 0;
	_player.ReloadTimer = -1;
	_player.moving_state = STATES_PLAYER.machine_gun_state;

	var mount_pos = local_to_world(0, 96, _gun.image_angle, _gun);
	_player.x = mount_pos[0];
	_player.y = mount_pos[1];
	_gun.stats.Object = _player;
	return true;
}

function dismount_local_player_from_machine_gun(_player, _gun) {
	if (!instance_exists(_player) || !instance_exists(_gun)) return false;

	_gun.stats.Slot_scope = global.Inventory[# OtherSlot.Primary, INDEX.slot_scope];
	_gun.stats.Slot_barrel = global.Inventory[# OtherSlot.Primary, INDEX.slot_barrel];
	_gun.stats.Slot_grip = global.Inventory[# OtherSlot.Primary, INDEX.slot_grip];
	_gun.stats.Slot_suppressor = global.Inventory[# OtherSlot.Primary, INDEX.slot_suppressor];
	_gun.stats.Ammo = global.Inventory[# OtherSlot.Primary, INDEX.slot_ammo];
	_gun.stats.Clip_ammo = global.Inventory[# OtherSlot.Primary, INDEX.slot_clip_ammo];

	for (var i = 0; i < INDEX.Total; i++) {
		global.Inventory[# OtherSlot.Primary, i] = 0;
	}
	if (is_struct(_player.machine_gun_take_loadout)) {
		for (var i = 0; i < INDEX.Total; i++) {
			global.Inventory[# OtherSlot.Primary, i] = _player.machine_gun_take_loadout.primary[i];
		}
		_player.WeaponID = _player.machine_gun_take_loadout.weapon_slot;
		_player.WeaponNumber = _player.WeaponID - OtherSlot.Primary;
		_player.machine_gun_take_loadout = undefined;
	}

	_player.Reloading = false;
	_player.ReloadTime = 0;
	_player.ReloadTimer = -1;
	_player.player_has_scope = -1;
	_player.ScopeIn = false;
	_player.moving_state = STATES_PLAYER.none_state;
	_player.network_moving_state = STATES_PLAYER.none_state;
	_player.player_can_shoot = _player.stats.Health_points > 0;
	_player.CanShoot = _player.ShootTimer <= 0;
	_gun.stats.Object = noone;
	_gun.operator_pid = -1;
	return true;
}

#endregion


// Spolecna kontrola zamku: MP hodnoty pochazeji ze serveroveho STATS_SYNC.
function item_buy_limit_index(item_id) {
	if (global.ItemIndex[# item_id, ITEMSTATS.Type] == "Landmine") return 0;
	if (item_id == ITEM.HealingKit) return 6;
	var grenade_ids = [ITEM.HEGrenade, ITEM.flashbang, ITEM.smoke, ITEM.molotov, ITEM.StickyGrenade];
	for (var grenade_index = 0; grenade_index < array_length(grenade_ids); grenade_index++) {
		if (item_id == grenade_ids[grenade_index]) return grenade_index + 1;
	}
	return -1;
}

// Limit nesene vybavy je oddeleny od poctu nakupu za cele kolo.
function item_loadout_amount(item_id, amount = 1, player_pid = -1) {
	if (!IS_NET) return amount;
	var limit_index = item_buy_limit_index(item_id);
	if (limit_index < 0 && item_id != ITEM.Bomb) return amount;
	if (player_pid < 0) player_pid = oNetworkManager.my_pid;
	var carried_items;
	if (player_pid == oNetworkManager.my_pid) {
		carried_items = get_death_drop_items(global.local_player, true);
	} else {
		carried_items = server_player_state_value(player_pid, "inventory_items", []);
	}
	var carried_amount = 0;
	for (var carried_index = 0; carried_index < array_length(carried_items); carried_index++) {
		var carried = carried_items[carried_index];
		var same_item = carried[1] == item_id;
		if (limit_index == 0) same_item = item_buy_limit_index(carried[1]) == 0;
		if (same_item) carried_amount += max(1, carried[5]);
	}
	var limit_amount = limit_index == 0 || item_id == ITEM.HealingKit || item_id == ITEM.Bomb ? 1 : 2;
	return min(amount, max(0, limit_amount - carried_amount));
}

function item_loadout_full(item_id, amount = 1, player_pid = -1) {
	return item_loadout_amount(item_id, amount, player_pid) < amount;
}

function item_buy_locked(item_id, player_pid = -1) {
	if (item_loadout_full(item_id, 1, player_pid)) return true;
	if (!IS_NET) {
		return global.ItemIndex[# item_id, ITEMSTATS.is_locked]
			|| (item_id == ITEM.Bomb && instance_exists(oGameController) && oGameController.bomb_bought);
	}
	if (player_pid < 0) player_pid = oNetworkManager.my_pid;
	var buyer = find_network_actor(player_pid);
	if (item_id == ITEM.Bomb) return oNetworkManager.team_bomb_bought || !instance_exists(buyer) || buyer.stats.Team != TEAM.TERRORIST;
	var limit_index = item_buy_limit_index(item_id);
	if (limit_index < 0) return false;
	var score_data = ds_map_find_value(oNetworkManager.player_stats, player_pid);
	return server_player_stat_value(score_data, "round_buy_" + string(limit_index)) >= (limit_index == 0 || item_id == ITEM.HealingKit ? 1 : 2);
}
