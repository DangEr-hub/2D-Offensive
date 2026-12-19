// Sitova synchronizace pouze botu. Obecne zasahy a odmeny jsou v server; hledani akteru v helper.

// Hráči používají ID 0..max_clients, boti 256..65534, 65535 znamená prostředí.
enum BOT_SYNC_ACTION { STATE, MOTION, REMOVE, ROSTER, REQUEST, COMMAND, TAKE }
enum BOT_FIELDS { IDENTITY = 1, GEAR = 2, VITALS = 4, ACTION = 8, INVENTORY = 16, STATS = 32, SUPPLIES = 64, ALL = 127 }

#region Spolecna data botu

function bot_network_flags(bot) {
	var flags = 0;
	if (abs(bot.XSpeed) + abs(bot.YSpeed) > .01) flags |= PLAYER_FLAGS.MOVING;
	if (bot.Reloading) flags |= PLAYER_FLAGS.RELOADING;
	if (bot.Flashed) flags |= PLAYER_FLAGS.FLASHED;
	if (bot.State == STATES.Prone) flags |= PLAYER_FLAGS.PRONE;
	if (bot.EquippedGrenadeTimer > -1) flags |= PLAYER_FLAGS.THROWING_GRENADE;
	if (bot.EquippedLandMineTimer > -1) flags |= PLAYER_FLAGS.LAYING_MINE;
	if (bot.planting) flags |= PLAYER_FLAGS.PLANTING;
	if (bot.healing) flags |= PLAYER_FLAGS.HEALING;
	if (bot.walking) flags |= PLAYER_FLAGS.WALKING;
	if (bot.equip_timer > -1) flags |= PLAYER_FLAGS.EQUIPPING;
	return flags;
}

// Časovače nejsou součástí porovnání: klient je posouvá sám a dostane je při změně akce.
function bot_network_groups(bot) {
	var gear = [];
	var inventory = [];
	var supplies = [];
	for (var slot_index = 0; slot_index < 2; slot_index++) {
		array_push(gear, bot.WeaponID[slot_index]);
		for (var attachment_index = 0; attachment_index < ATTACHMENTS.total; attachment_index++) {
			array_push(gear, bot.attachments[slot_index][attachment_index]);
		}
		array_push(inventory, bot.Ammo[slot_index], bot.ClipAmmo[slot_index]);
	}
	array_push(gear, bot.ArmourID, bot.HelmetID, bot.ShieldID, bot.has_defuse_kit);
	for (var grenade_index = 0; grenade_index < 4; grenade_index++) array_push(supplies, bot.Grenades[grenade_index]);
	for (var mine_index = 0; mine_index < 3; mine_index++) array_push(supplies, bot.LandMines[mine_index]);
	array_push(supplies, bot.health_packs);
	var visual_state = bot.State;
	if (visual_state != STATES.Prone && visual_state != STATES.Shielding && visual_state != STATES.MACHINE_GUN
	&& visual_state != STATES.FleeDanger && visual_state != STATES.MoveAwayFromGrenade) {
		visual_state = (abs(bot.XSpeed) + abs(bot.YSpeed) > .01) ? STATES.Move : STATES.Idle;
	}
	return [
		[bot.stats.Name, bot.stats.Team, bot.stats.Weight, bot.stats.Height, bot.stats.Age,
			bot.stats.Max_health_points, bot.stats.Max_stamina_points, bot.rank_ep],
		gear,
		[bot.stats.Health_points, bot.stats.Stamina_points,
			bot.ArmourDurability[0], bot.ArmourDurability[1], bot.ArmourDurability[2]],
		[visual_state, bot_network_flags(bot), bot.WeaponPositionID, bot.EquippedGrenadeID, bot.EquippedLandMineID],
		inventory,
		[bot.stats.Kills, bot.stats.Deaths, bot.stats.Assists, bot.stats.Money],
		supplies
	];
}

function bot_network_group_changed(previous_group, current_group) {
	if (is_undefined(previous_group)) return true;
	for (var field_index = 0; field_index < array_length(current_group); field_index++) {
		if (previous_group[field_index] != current_group[field_index]) return true;
	}
	return false;
}

#endregion

#region Server - stav, spawn a reset botu

function server_send_bot_state(bot, fields, socket_key = "", groups = undefined, take_pid = 65535) {
	with (oNetworkManager) {
		if (!is_server || (!is_struct(bot) && !instance_exists(bot)) || !bot.network_ready) return;
		if (is_undefined(groups)) groups = bot_network_groups(bot);
		buffer_seek(send_buffer, buffer_seek_start, 0);
		buffer_write(send_buffer, buffer_u8, PACKET.BOT_SYNC);
		buffer_write(send_buffer, buffer_u32, send_sequence++);
		buffer_write(send_buffer, buffer_u8, BOT_SYNC_ACTION.STATE);
		buffer_write(send_buffer, buffer_u16, bot.network_id);
		buffer_write(send_buffer, buffer_u8, fields);
		if (fields == BOT_FIELDS.ALL) {
			buffer_write(send_buffer, buffer_u32, bot.network_spawn_sequence);
			buffer_write(send_buffer, buffer_u16, take_pid);
			if (take_pid != 65535) {
				buffer_write(send_buffer, buffer_u32, bot.take_sequence);
				buffer_write(send_buffer, buffer_u8, bot.take_round);
			}
			buffer_write(send_buffer, buffer_f32, bot.x);
			buffer_write(send_buffer, buffer_f32, bot.y);
			buffer_write(send_buffer, buffer_u16, round(bot.RotationAngle * 65535 / 360));
			var laser_aim = !is_struct(bot) && has_attachment(ITEM.laser, ATTACHMENTS.barrel, bot, bot.WeaponPositionID);
			buffer_write(send_buffer, buffer_bool, laser_aim);
			if (laser_aim) {
				buffer_write(send_buffer, buffer_f16, bot.crosshair_x - bot.x);
				buffer_write(send_buffer, buffer_f16, bot.crosshair_y - bot.y);
			}
		}
		if (fields & BOT_FIELDS.IDENTITY) {
			buffer_write(send_buffer, buffer_string, groups[0][0]);
			buffer_write(send_buffer, buffer_u8, groups[0][1]);
			for (var field_index = 2; field_index < 8; field_index++) buffer_write(send_buffer, buffer_f32, groups[0][field_index]);
		}
		if (fields & BOT_FIELDS.GEAR) {
			var gear = groups[1];
			var gear_ids = 2 * (1 + ATTACHMENTS.total) + 3;
			for (var field_index = 0; field_index < gear_ids; field_index++) buffer_write(send_buffer, buffer_u16, gear[field_index]);
			buffer_write(send_buffer, buffer_bool, bot.has_defuse_kit);
		}
		if (fields & BOT_FIELDS.VITALS) {
			buffer_write(send_buffer, buffer_f32, bot.stats.Health_points);
			buffer_write(send_buffer, buffer_f32, bot.stats.Stamina_points);
			for (var durability_index = 0; durability_index < 3; durability_index++) buffer_write(send_buffer, buffer_f32, bot.ArmourDurability[durability_index]);
		}
		if (fields & BOT_FIELDS.ACTION) {
			buffer_write(send_buffer, buffer_u8, groups[3][0]);
			buffer_write(send_buffer, buffer_u16, groups[3][1]);
			buffer_write(send_buffer, buffer_u8, bot.WeaponPositionID);
			buffer_write(send_buffer, buffer_u16, bot.EquippedGrenadeID);
			buffer_write(send_buffer, buffer_u16, bot.EquippedLandMineID);
			var timers = [bot.ReloadTime, bot.healing_time, bot.EquippedGrenadeTimer, bot.EquippedLandMineTimer,
				bot.FlashedTimer, bot.equip_timer, bot.equip_time, bot.planting_value];
			for (var timer_index = 0; timer_index < 8; timer_index++) buffer_write(send_buffer, buffer_f16, timers[timer_index]);
			buffer_write(send_buffer, buffer_f32, instance_exists(bot.machine_gun_object) ? bot.machine_gun_object.x : -1);
			buffer_write(send_buffer, buffer_f32, instance_exists(bot.machine_gun_object) ? bot.machine_gun_object.y : -1);
		}
		if (fields & BOT_FIELDS.INVENTORY) {
			for (var field_index = 0; field_index < 4; field_index++) buffer_write(send_buffer, buffer_s16, groups[4][field_index]);
		}
		if (fields & BOT_FIELDS.STATS) {
			for (var field_index = 0; field_index < 4; field_index++) buffer_write(send_buffer, buffer_f32, groups[5][field_index]);
		}
		if (fields & BOT_FIELDS.SUPPLIES) {
			for (var field_index = 0; field_index < 8; field_index++) buffer_write(send_buffer, buffer_s16, groups[6][field_index]);
		}
		if (socket_key != "") {
			sent_server_udp(server_socket, socket_key, send_buffer);
		} else {
			var client_keys = ds_map_keys_to_array(clients);
			if (!is_array(client_keys)) client_keys = [];
			for (var client_index = 0; client_index < array_length(client_keys); client_index++) sent_server_udp(server_socket, client_keys[client_index], send_buffer);
		}
	}
}

function server_send_bot_snapshots(socket_key = "") {
	var bot_keys = ds_map_keys_to_array(oNetworkManager.bot_registry);
	if (!is_array(bot_keys)) bot_keys = [];
	for (var bot_index = 0; bot_index < array_length(bot_keys); bot_index++) {
		var bot = find_network_actor(bot_keys[bot_index]);
		if (instance_exists(bot) && bot.network_ready && bot.stats.Health_points > 0) server_send_bot_state(bot, BOT_FIELDS.ALL, socket_key);
		else if (!instance_exists(bot)) server_send_bot_removal(bot_keys[bot_index], socket_key);
	}
}

function server_sync_bots() {
	with (oNetworkManager) {
		if (ds_map_size(clients) == 0) return;
		var refresh = current_time >= bot_refresh_at;
		if (refresh) bot_refresh_at = current_time + 2000;
		var bot_keys = ds_map_keys_to_array(bot_registry);
		if (!is_array(bot_keys)) bot_keys = [];
		var moving_bots = [];
		var living_ids = [];
		for (var bot_index = 0; bot_index < array_length(bot_keys); bot_index++) {
			var bot = find_network_actor(bot_keys[bot_index]);
			if (!instance_exists(bot)) {
				if (refresh) server_send_bot_removal(bot_keys[bot_index]);
				continue;
			}
			if (!bot.network_ready || bot.stats.Health_points <= 0) continue;
			array_push(living_ids, bot.network_id);
			var groups = bot_network_groups(bot);
			var fields = 0;
			for (var group_index = 0; group_index < 7; group_index++) {
				if (refresh || bot_network_group_changed(bot.network_sent_groups[group_index], groups[group_index])) fields |= 1 << group_index;
			}
			// Jednotlivé náboje brokovnice zahajují další část stejného reloadu.
			if ((fields & BOT_FIELDS.INVENTORY) && bot.Reloading) fields |= BOT_FIELDS.ACTION;
			if (fields != 0) {
				server_send_bot_state(bot, fields, "", groups);
				bot.network_sent_groups = groups;
			}
			var aim_changed = has_attachment(ITEM.laser, ATTACHMENTS.barrel, bot, bot.WeaponPositionID)
				&& point_distance(bot.crosshair_x, bot.crosshair_y, bot.network_sent_aim_x, bot.network_sent_aim_y) > 1;
			if (point_distance(bot.x, bot.y, bot.network_sent_x, bot.network_sent_y) > .05
			|| abs(angle_difference(bot.RotationAngle, bot.network_sent_angle)) > .1
			|| aim_changed || current_time >= bot.network_motion_at) array_push(moving_bots, bot);
		}
		// Nejvýše 48 botů v jednom UDP datagramu, aby se nefragmentoval na síti.
		for (var batch_start = 0; batch_start < array_length(moving_bots); batch_start += 48) {
			var batch_count = min(48, array_length(moving_bots) - batch_start);
			buffer_seek(send_buffer, buffer_seek_start, 0);
			buffer_write(send_buffer, buffer_u8, PACKET.BOT_SYNC);
			buffer_write(send_buffer, buffer_u32, send_sequence++);
			buffer_write(send_buffer, buffer_u8, BOT_SYNC_ACTION.MOTION);
			buffer_write(send_buffer, buffer_u8, batch_count);
			for (var motion_index = batch_start; motion_index < batch_start + batch_count; motion_index++) {
				var bot = moving_bots[motion_index];
				buffer_write(send_buffer, buffer_u16, bot.network_id);
				buffer_write(send_buffer, buffer_f32, bot.x);
				buffer_write(send_buffer, buffer_f32, bot.y);
				buffer_write(send_buffer, buffer_u16, round(bot.RotationAngle * 65535 / 360));
				var laser_aim = has_attachment(ITEM.laser, ATTACHMENTS.barrel, bot, bot.WeaponPositionID);
				buffer_write(send_buffer, buffer_bool, laser_aim);
				if (laser_aim) {
					buffer_write(send_buffer, buffer_f16, bot.crosshair_x - bot.x);
					buffer_write(send_buffer, buffer_f16, bot.crosshair_y - bot.y);
				}
				bot.network_sent_x = bot.x;
				bot.network_sent_y = bot.y;
				bot.network_sent_angle = bot.RotationAngle;
				bot.network_sent_aim_x = bot.crosshair_x;
				bot.network_sent_aim_y = bot.crosshair_y;
				bot.network_motion_at = current_time + 1000;
			}
			var client_keys = ds_map_keys_to_array(clients);
			if (!is_array(client_keys)) client_keys = [];
			for (var client_index = 0; client_index < array_length(client_keys); client_index++) sent_server_udp(server_socket, client_keys[client_index], send_buffer);
		}
		if (refresh) {
			// Potvrzene prevzeti opakujeme do ACK; ztrata UDP nesmi zahodit vybaveni.
			var take_keys = ds_map_keys_to_array(clients);
			if (!is_array(take_keys)) take_keys = [];
			for (var take_index = 0; take_index < array_length(take_keys); take_index++) {
				var take_pid = clients[? take_keys[take_index]];
				var take_data = server_get_player_state(take_pid);
				var pending_take = take_data[? "taken_bot"];
				if (!is_struct(pending_take)) continue;
				if (round_resolved || server_player_state_value(take_pid, "hp", 0) <= 0) ds_map_delete(take_data, "taken_bot");
				else {
					pending_take.stats.Health_points = server_player_state_value(take_pid, "hp", 0);
					server_send_bot_state(pending_take, BOT_FIELDS.ALL, take_keys[take_index], pending_take.groups, take_pid);
				}
			}
			buffer_seek(send_buffer, buffer_seek_start, 0);
			buffer_write(send_buffer, buffer_u8, PACKET.BOT_SYNC);
			buffer_write(send_buffer, buffer_u32, send_sequence++);
			buffer_write(send_buffer, buffer_u8, BOT_SYNC_ACTION.ROSTER);
			buffer_write(send_buffer, buffer_u16, array_length(living_ids));
			for (var bot_index = 0; bot_index < array_length(living_ids); bot_index++) buffer_write(send_buffer, buffer_u16, living_ids[bot_index]);
			var client_keys = ds_map_keys_to_array(clients);
			if (!is_array(client_keys)) client_keys = [];
			for (var client_index = 0; client_index < array_length(client_keys); client_index++) sent_server_udp(server_socket, client_keys[client_index], send_buffer);
		}
	}
}

function server_remove_bot(bot) {
	if (!IS_NET || !oNetworkManager.is_server || bot.network_id < 256
	|| !ds_exists(oNetworkManager.bot_registry, ds_type_map)) return;
	bot.stats.network_removal = {pos_x: bot.x, pos_y: bot.y, facing_angle: bot.RotationAngle, died: bot.stats.Health_points <= 0};
	ds_map_set(oNetworkManager.bot_registry, bot.network_id, bot.stats);
	server_send_bot_removal(bot.network_id);
}

// REMOVE obnovuje i konecne statistiky, napr. kill granatem po smrti majitele.
function server_send_bot_removal(bot_id, socket_key = "") {
	with (oNetworkManager) {
		var bot_stats = network_actor_stats(bot_id);
		if (!is_server || !is_struct(bot_stats) || !variable_struct_exists(bot_stats, "network_removal")) return;
		var removal = bot_stats.network_removal;
		buffer_seek(send_buffer, buffer_seek_start, 0);
		buffer_write(send_buffer, buffer_u8, PACKET.BOT_SYNC);
		buffer_write(send_buffer, buffer_u32, send_sequence++);
		buffer_write(send_buffer, buffer_u8, BOT_SYNC_ACTION.REMOVE);
		buffer_write(send_buffer, buffer_u16, bot_id);
		buffer_write(send_buffer, buffer_bool, removal.died);
		buffer_write(send_buffer, buffer_f32, removal.pos_x);
		buffer_write(send_buffer, buffer_f32, removal.pos_y);
		buffer_write(send_buffer, buffer_u16, round(removal.facing_angle * 65535 / 360));
		buffer_write(send_buffer, buffer_u8, bot_stats.Team);
		buffer_write(send_buffer, buffer_string, bot_stats.Name);
		buffer_write(send_buffer, buffer_f32, bot_stats.Rank_ep);
		buffer_write(send_buffer, buffer_f32, bot_stats.Kills);
		buffer_write(send_buffer, buffer_f32, bot_stats.Deaths);
		buffer_write(send_buffer, buffer_f32, bot_stats.Assists);
		buffer_write(send_buffer, buffer_f32, bot_stats.Money);
		if (socket_key != "") sent_server_udp(server_socket, socket_key, send_buffer);
		else {
			var client_keys = ds_map_keys_to_array(clients);
			if (!is_array(client_keys)) client_keys = [];
			for (var client_index = 0; client_index < array_length(client_keys); client_index++) sent_server_udp(server_socket, client_keys[client_index], send_buffer);
		}
	}
}

// Počítáme i mrtvé účastníky: uvolní místo až odchodem ze serveru nebo změnou týmu.
function server_update_bot_ratings() {
	if (!IS_NET || !oNetworkManager.is_server) return;
	with (oNetworkManager) {
		var team_ep = array_create(TEAM.TERRORIST + 1, 0);
		var team_rd = array_create(TEAM.TERRORIST + 1, 0);
		var team_count = array_create(TEAM.TERRORIST + 1, 0);
		var player_ids = ds_map_keys_to_array(player_states);
		if (!is_array(player_ids)) player_ids = [];
		for (var player_index = 0; player_index < array_length(player_ids); player_index++) {
			var player_pid = player_ids[player_index];
			var player_team = server_player_state_value(player_pid, "Team", TEAM.NONE);
			if (player_team != TEAM.POLICE && player_team != TEAM.TERRORIST) continue;
			team_ep[player_team] += server_player_state_value(player_pid, "rating_ep", global.game_struct.Multi_ep);
			team_rd[player_team] += server_player_state_value(player_pid, "rating_rd", global.game_struct.Multi_rd);
			team_count[player_team]++;
		}
		var bot_ids = ds_map_keys_to_array(bot_registry);
		if (!is_array(bot_ids)) bot_ids = []; // Prazdny registr pri startu jeste nema zadne klice.
		for (var bot_index = 0; bot_index < instance_number(oBot); bot_index++) {
			var pending_bot = instance_find(oBot, bot_index);
			if (!array_contains(bot_ids, pending_bot.network_id)) array_push(bot_ids, pending_bot.network_id);
		}
		for (var bot_index = 0; bot_index < array_length(bot_ids); bot_index++) {
			var bot = find_instance_by_network_id(oBot, bot_ids[bot_index]);
			var bot_stats = instance_exists(bot) ? bot.stats : network_actor_stats(bot_ids[bot_index]);
			if (!is_struct(bot_stats) || (bot_stats.Team != TEAM.POLICE && bot_stats.Team != TEAM.TERRORIST)) continue;
			if (variable_struct_exists(bot_stats, "network_removal") && !bot_stats.network_removal.died) continue;
			var previous_ep = bot_stats.Rank_ep;
			var previous_rd = bot_stats.Rank_rd;
			var source_team = bot_stats.Team == TEAM.POLICE ? TEAM.TERRORIST : TEAM.POLICE;
			if (team_count[source_team] == 0) source_team = bot_stats.Team;
			bot_stats.Rank_ep = team_count[source_team] > 0 ? team_ep[source_team] / team_count[source_team] : global.game_struct.Multi_ep;
			bot_stats.Rank_rd = team_count[source_team] > 0 ? team_rd[source_team] / team_count[source_team] : global.game_struct.Multi_rd;
			if (previous_ep != bot_stats.Rank_ep || previous_rd != bot_stats.Rank_rd) server_record_rating_actor(bot_ids[bot_index], true);
			server_record_rating_actor(bot_ids[bot_index]);
			if (instance_exists(bot)) {
				bot.rank_ep = bot_stats.Rank_ep;
				bot.rank_boost = get_rank_boost(bot.rank_ep);
				bot.rank_less = get_rank_less(bot.rank_ep);
			}
		}
	}
}

function server_fill_bot_teams() {
	if (!IS_NET || !oNetworkManager.is_server || !layer_exists("LivingO") || server_match_finished()) return;
	with (oNetworkManager) {
		var team_limit = max(0, floor(global.MapProperties[# global.MapID, MAP_STAT.max_players]));
		if (team_limit == 0) return;
		var bot_slots = array_create(TEAM.TERRORIST + 1, team_limit);
		var bot_counts = array_create(TEAM.TERRORIST + 1, 0);
		var player_ids = ds_map_keys_to_array(player_states);
		if (!is_array(player_ids)) player_ids = [];
		for (var player_index = 0; player_index < array_length(player_ids); player_index++) {
			var player_team = server_player_state_value(player_ids[player_index], "Team", TEAM.NONE);
			if (player_team == TEAM.POLICE || player_team == TEAM.TERRORIST) bot_slots[player_team] = max(0, bot_slots[player_team] - 1);
		}

		// V registru jsou i mrtví boti; právě vytvořené instance se registrují až v Alarm[0].
		var bot_ids = ds_map_keys_to_array(bot_registry);
		if (!is_array(bot_ids)) bot_ids = []; // Roomovi boti se zaregistruji az v Alarm[0].
		for (var bot_index = 0; bot_index < instance_number(oBot); bot_index++) {
			var pending_bot = instance_find(oBot, bot_index);
			if (!array_contains(bot_ids, pending_bot.network_id)) array_push(bot_ids, pending_bot.network_id);
		}
		for (var bot_index = 0; bot_index < array_length(bot_ids); bot_index++) {
			var bot_id = bot_ids[bot_index];
			var bot = find_instance_by_network_id(oBot, bot_id);
			var bot_stats = instance_exists(bot) ? bot.stats : network_actor_stats(bot_id);
			if (!is_struct(bot_stats) || (!instance_exists(bot) && !variable_struct_exists(bot_stats, "network_spawn"))) continue;
			var bot_team = bot_stats.Team;
			if (bot_team == TEAM.NONE) {
				bot_team = bot_slots[TEAM.POLICE] - bot_counts[TEAM.POLICE] > bot_slots[TEAM.TERRORIST] - bot_counts[TEAM.TERRORIST] ? TEAM.POLICE : TEAM.TERRORIST;
				bot_stats.Team = bot_team;
			}
			if (bot_team != TEAM.POLICE && bot_team != TEAM.TERRORIST) continue;
			if (bot_counts[bot_team] >= bot_slots[bot_team]) {
				server_record_rating_actor(bot_id, true);
				if (instance_exists(bot)) {
					if (instance_exists(bot.machine_gun_object)) with (bot) bot_release_machine_gun();
					server_remove_bot(bot);
					instance_destroy(bot, false); // Bez dropů; Clean Up odstraní hitboxy a vybavení.
				}
				// Statistiku majitele rozletěných střel ponecháme, ale bota už v dalším kole neobnovíme.
				variable_struct_remove(bot_stats, "network_spawn");
				if (variable_struct_exists(bot_stats, "network_removal") && bot_stats.network_removal.died) {
					bot_stats.network_removal.died = false;
					server_send_bot_removal(bot_id);
				}
				continue;
			}
			bot_counts[bot_team]++;
			if (instance_exists(bot) && !bot.network_ready && !variable_struct_exists(bot_stats, "network_spawn")) {
				var spawn_pos = server_choose_player_spawn(bot.x, bot.y, bot_team);
				bot.x = spawn_pos[0]; bot.y = spawn_pos[1];
				bot.target_x = bot.x; bot.target_y = bot.y;
			}
		}
		for (var bot_team = TEAM.POLICE; bot_team <= TEAM.TERRORIST; bot_team++) {
			while (bot_counts[bot_team] < bot_slots[bot_team]) {
				var spawn_pos = server_choose_player_spawn(global.local_player.respawn_x, global.local_player.respawn_y, bot_team);
				var bot = instance_create_layer(spawn_pos[0], spawn_pos[1], "LivingO", oBot);
				bot.stats.Team = bot_team;
				bot_counts[bot_team]++;
			}
		}
		bot_refresh_at = 0;
	}
	server_update_bot_ratings();
}

function server_reset_bots() {
	instance_activate_object(oCharDead);
	oNetworkManager.clear_round_corpses = true;
	instance_activate_object(oBot);
	var bot_keys = ds_map_keys_to_array(oNetworkManager.bot_registry);
	if (!is_array(bot_keys)) bot_keys = [];
	for (var bot_index = 0; bot_index < array_length(bot_keys); bot_index++) {
		var bot_id = bot_keys[bot_index];
		var bot_stats = network_actor_stats(bot_id);
		if (!is_struct(bot_stats) || !variable_struct_exists(bot_stats, "network_spawn")) continue;
		var spawn = bot_stats.network_spawn;
		var bot = find_network_actor(bot_id);
		if (instance_exists(bot)) {
			with (bot) {
				activate_player_parts([HeadHB, BodyHB, ArmHB, LegHB, Weapon, Shield, Legs]);
				if (instance_exists(machine_gun_object)) bot_release_machine_gun();
			}
			instance_destroy(bot);
		}
		variable_struct_remove(bot_stats, "network_removal");
		var spawn_pos = server_choose_player_spawn(spawn.pos_x, spawn.pos_y, bot_stats.Team);
		bot = instance_create_depth(spawn_pos[0], spawn_pos[1], spawn.draw_depth, oBot, {network_id: bot_id});
		bot.stats = bot_stats;
		bot.stats.Health_points = bot.stats.Max_health_points;
		bot.stats.Damage_health_points = bot.stats.Health_points;
		bot.stats.Stamina_points = bot.stats.Max_stamina_points;
		bot.stats.Damage_stamina_points = bot.stats.Stamina_points;
		bot.rank_ep = bot_stats.Rank_ep;
		bot.rank_boost = get_rank_boost(bot.rank_ep);
		bot.rank_less = get_rank_less(bot.rank_ep);
		bot.predefined_primary = spawn.primary;
		bot.predefined_secondary = spawn.secondary;
	}
	server_fill_bot_teams();
	oNetworkManager.bot_refresh_at = 0;
}

#endregion

#region Server - zasahy a prevzeti bota

function handle_bot_sync_server(socket_key) {
	with (oNetworkManager) {
		if (!ds_map_exists(clients, socket_key)) return;
		var action = buffer_read(receive_buffer, buffer_u8);
		if (action == BOT_SYNC_ACTION.REQUEST) { server_send_bot_snapshots(socket_key); return; }
		if (action == BOT_SYNC_ACTION.TAKE) {
			var take_id = buffer_read(receive_buffer, buffer_u16);
			var confirmed = buffer_read(receive_buffer, buffer_bool);
			var take_spawn = buffer_read(receive_buffer, buffer_u32);
			var take_pid = clients[? socket_key];
			var take_data = server_get_player_state(take_pid);
			var pending_take = take_data[? "taken_bot"];
			if (confirmed) {
				if (is_struct(pending_take) && pending_take.network_id == take_id && pending_take.network_spawn_sequence == take_spawn) ds_map_delete(take_data, "taken_bot");
			} else server_take_bot(take_pid, take_id, take_spawn);
			return;
		}
		if (action != BOT_SYNC_ACTION.COMMAND) return;
		var bot = find_network_actor(buffer_read(receive_buffer, buffer_u16));
		var command_x = buffer_read(receive_buffer, buffer_f32);
		var command_y = buffer_read(receive_buffer, buffer_f32);
		var player = find_network_actor(ds_map_find_value(clients, socket_key));
		if (instance_exists(bot) && bot.object_index == oBot && instance_exists(player)
		&& player.stats.Health_points > 0 && bot.stats.Health_points > 0
		&& player.stats.Team == bot.stats.Team && point_distance(player.x, player.y, bot.x, bot.y) <= 1024) apply_bot_command(bot, command_x, command_y);
	}
}

function server_process_bot_hit(attacker_id, bot, body_part, impact_pos, item_id, penetration_damage, shot_start, projectile_id, server_authority, damage_source = noone) {
	if (bot.stats.Health_points <= 0) return;
	var previous_hp = bot.stats.Health_points;
	var result = server_calculate_authoritative_hit(attacker_id, bot, body_part, impact_pos, item_id, penetration_damage, shot_start, server_authority, projectile_id, damage_source);
	if (result.damage <= 0) return;
	server_record_actor_hit(attacker_id, bot, item_id, body_part, result.damage);
	bot.enemy_aimpunch = result.damage * result.aimpunch_modifier;
	bot.enemy_aimpunch_direction = point_direction(shot_start[0], shot_start[1], impact_pos[0], impact_pos[1]);
	hit_remote_object(result.damage, bot, body_part, impact_pos, result.hit_spd_mod, result.aimpunch_modifier, result.equip_dur, attacker_id, item_id);
	bot.stats.Health_points = max(0, previous_hp - result.damage);
	if (attacker_id == oNetworkManager.my_pid && bot.Visible && !position_under_visible_roof(bot.x, bot.y) && instance_exists(oCrosshair)) oCrosshair.HitMarker = body_part <= HITBOX.HeadProne ? 4 : 0;
	if (bot.stats.Health_points <= 0) {
		bot.death_timestamp = current_time;
		server_reward_actor_kill(attacker_id, bot, item_id, body_part);
		server_check_round_end();
	}
	server_broadcast_hit(attacker_id, bot.network_id, result.damage, item_id, body_part, impact_pos, result.hit_spd_mod, result.aimpunch_modifier, result.equip_dur, bot.stats.Health_points);
}

function server_take_bot(pid, bot_id, spawn_sequence) {
	with (oNetworkManager) {
		if (!is_server || round_resolved) return;
		var player = find_network_actor(pid);
		var bot = find_network_actor(bot_id);
		if (!instance_exists(player) || player.stats.Health_points > 0 || player.stats.Team == TEAM.NONE
		|| !instance_exists(bot) || bot.object_index != oBot || !bot.network_ready || bot.stats.Health_points <= 0
		|| bot.stats.Team != player.stats.Team || bot.network_spawn_sequence != spawn_sequence) return;
		server_record_rating_actor(bot_id, true);
		if (instance_exists(bot.machine_gun_object)) with (bot) bot_release_machine_gun();
		if (bot.WeaponID[bot.WeaponPositionID] == ITEM.None && bot.WeaponID[1 - bot.WeaponPositionID] != ITEM.None) {
			bot.WeaponPositionID = 1 - bot.WeaponPositionID;
			bot.WeaponNumber = bot.WeaponPositionID;
		}

		// Pred snapshotem omezime prevzatou vybavu; prebytek se zahodi bez dropu.
		for (var grenade_index = 0; grenade_index < array_length(bot.Grenades); grenade_index++) {
			bot.Grenades[grenade_index] = min(bot.Grenades[grenade_index], 2);
		}
		var mine_remaining = 1;
		for (var mine_index = 0; mine_index < array_length(bot.LandMines); mine_index++) {
			bot.LandMines[mine_index] = min(bot.LandMines[mine_index], mine_remaining);
			mine_remaining -= bot.LandMines[mine_index];
		}
		bot.health_packs = min(bot.health_packs, 1);

		// Ulozime stejna data, ktera uz umi poslat BOT STATE; zadny druhy format inventare.
		var snapshot = {};
		var fields = ["network_id", "network_ready", "network_spawn_sequence", "x", "y", "RotationAngle",
			"has_defuse_kit", "ArmourDurability", "WeaponPositionID", "EquippedGrenadeID", "EquippedLandMineID",
			"ReloadTime", "healing_time", "EquippedGrenadeTimer", "EquippedLandMineTimer", "FlashedTimer",
			"equip_timer", "equip_time", "planting_value", "machine_gun_object"];
		for (var field_index = 0; field_index < array_length(fields); field_index++) snapshot[$ fields[field_index]] = variable_instance_get(bot, fields[field_index]);
		snapshot.groups = bot_network_groups(bot);
		snapshot.stats = {Health_points: bot.stats.Health_points, Stamina_points: bot.stats.Stamina_points};
		snapshot.take_sequence = send_sequence;
		snapshot.take_round = team_round_wins[TEAM.POLICE] + team_round_wins[TEAM.TERRORIST];
		var source_stats = bot.stats;
		var data = server_get_player_state(pid);
		ds_map_set(data, "inventory_items", get_death_drop_items(bot, true));
		ds_map_set(data, "hp", snapshot.stats.Health_points);
		ds_map_set(data, "max_hp", bot.stats.Max_health_points);
		ds_map_set(data, "x", bot.x); ds_map_set(data, "y", bot.y);
		ds_map_set(data, "dir", bot.RotationAngle);
		ds_map_set(data, "state", 0);
		ds_map_set(data, "moving_state", bot.State == STATES.Prone ? STATES_PLAYER.prone_state : STATES_PLAYER.none_state);
		ds_map_set(data, "pending_spawn", [bot.x, bot.y]);
		ds_map_set(data, "adrenaline_until", 0); ds_map_set(data, "steroids_until", 0);
		var equipment_names = ["armour", "helmet", "shield"];
		var equipment_ids = [bot.ArmourID, bot.HelmetID, bot.ShieldID];
		for (var equipment_index = 0; equipment_index < 3; equipment_index++) {
			ds_map_set(data, equipment_names[equipment_index] + "_id", equipment_ids[equipment_index]);
			ds_map_set(data, equipment_names[equipment_index] + "_dur", bot.ArmourDurability[equipment_index]);
		}
		for (var weapon_slot = 0; weapon_slot < 2; weapon_slot++) {
			var prefix = weapon_slot == 0 ? "primary" : "secondary";
			ds_map_set(data, prefix + "_id", bot.WeaponID[weapon_slot]);
			ds_map_set(data, prefix + "_ammo", bot.Ammo[weapon_slot]);
			ds_map_set(data, prefix + "_clip_ammo", bot.ClipAmmo[weapon_slot]);
			ds_map_set(data, prefix + "_amount", bot.WeaponID[weapon_slot] == ITEM.None ? 0 : 1);
			ds_map_set(data, prefix + "_durability", global.ItemIndex[# bot.WeaponID[weapon_slot], ITEMSTATS.BaseDurability]);
			var sockets = ["scope", "barrel", "grip", "suppressor"];
			for (var socket_index = 0; socket_index < ATTACHMENTS.total; socket_index++) ds_map_set(data, prefix + "_" + sockets[socket_index], bot.attachments[weapon_slot][socket_index]);
		}
		var active_slot = bot.WeaponPositionID;
		ds_map_set(data, "active_weapon_slot", OtherSlot.Primary + active_slot);
		ds_map_set(data, "defuse_has_kit", bot.has_defuse_kit);
		ds_map_set(data, "weapon_id", bot.WeaponID[active_slot]);
		ds_map_set(data, "weapon_ammo", bot.Ammo[active_slot]);
		ds_map_set(data, "weapon_clip_ammo", bot.ClipAmmo[active_slot]);
		var active_sockets = ["scope", "barrel", "grip", "suppressor"];
		for (var socket_index = 0; socket_index < ATTACHMENTS.total; socket_index++) ds_map_set(data, "weapon_" + active_sockets[socket_index], bot.attachments[active_slot][socket_index]);

		client_apply_player_respawn(pid, snapshot.stats.Health_points, bot.x, bot.y, bot.stats.Max_health_points);
		player.RotationAngle = bot.RotationAngle;
		player.target_direction = bot.RotationAngle;
		player.moving_state = data[? "moving_state"];
		if (pid == my_pid) take_control_of_bot(bot);
		else {
			ds_map_set(data, "taken_bot", snapshot);
			instance_destroy(bot);
		}
		source_stats.Health_points = 0;
		player_respawn_broadcast(pid, snapshot.stats.Health_points, snapshot.x, snapshot.y);
		if (pid != my_pid) {
			var client_keys = ds_map_keys_to_array(clients);
			if (!is_array(client_keys)) client_keys = [];
			for (var client_index = 0; client_index < array_length(client_keys); client_index++) {
				if (clients[? client_keys[client_index]] == pid) server_send_bot_state(snapshot, BOT_FIELDS.ALL, client_keys[client_index], snapshot.groups, pid);
			}
		}
		equipment_sync = true; weapon_sync = true;
	}
}

#endregion

#region Klient - prijem stavu a vykreslovani botu

function client_request_bot_snapshots() {
	with (oNetworkManager) {
		if (!is_connected || current_time < bot_request_at) return;
		bot_request_at = current_time + 1000;
		buffer_seek(send_buffer, buffer_seek_start, 0);
		buffer_write(send_buffer, buffer_u8, PACKET.BOT_SYNC);
		buffer_write(send_buffer, buffer_u32, send_sequence++);
		buffer_write(send_buffer, buffer_u8, BOT_SYNC_ACTION.REQUEST);
		network_send_udp(client_socket, server_ip, server_port, send_buffer, buffer_tell(send_buffer));
	}
}

function client_remove_bot(bot, died) {
	if (!instance_exists(bot)) return;
	if (died) {
		var corpse = instance_create_depth(bot.x, bot.y, bot.depth + 1, oCharDead);
		corpse.mask_index = spr_BotDead;
		corpse.sprite_index = bot.sprite_index;
		corpse.image_index = 3;
		corpse.image_angle = bot.RotationAngle;
		play_sound(bot.x, bot.y, choose(snd_Death1, snd_Death2), bot);
	}
	if (died) {
		bot.stats.Health_points = 0;
		bot.stats.Deaths = max(1, bot.stats.Deaths);
		ds_map_set(oNetworkManager.bot_registry, bot.network_id, bot.stats);
	}
	instance_destroy(bot);
}

function handle_bot_sync_client(packet_sequence) {
	with (oNetworkManager) {
		// Predchozi kolo uz nesmi obnovit starou kopii ani jeji vybaveni.
		if (packet_sequence < round_reset_sequence) return;
		var action = buffer_read(receive_buffer, buffer_u8);
		if (action == BOT_SYNC_ACTION.STATE) {
			var bot_id = buffer_read(receive_buffer, buffer_u16);
			var fields = buffer_read(receive_buffer, buffer_u8);
			if (bot_id < 256 || bot_id == 65535 || fields == 0 || (fields & ~BOT_FIELDS.ALL) != 0) return;
			var removed_at = ds_map_find_value(bot_remove_sequences, bot_id);
			if (!is_undefined(removed_at) && packet_sequence <= removed_at) return;
			if (packet_sequence < bot_roster_sequence && !array_contains(bot_roster, bot_id)) return;
			var bot = find_network_actor(bot_id);
			if ((!instance_exists(bot) || !bot.network_ready) && fields != BOT_FIELDS.ALL) { client_request_bot_snapshots(); return; }
			var take_pid = 65535;
			if (fields == BOT_FIELDS.ALL) {
				var spawn_sequence = buffer_read(receive_buffer, buffer_u32);
				if (spawn_sequence < round_reset_sequence) return;
				take_pid = buffer_read(receive_buffer, buffer_u16);
				if (take_pid != 65535) {
					var take_sequence = buffer_read(receive_buffer, buffer_u32);
					var take_round = buffer_read(receive_buffer, buffer_u8);
					var take_key = "take:" + string(bot_id) + ":" + string(spawn_sequence);
					if (take_pid != my_pid) return;
					var local_round = team_round_wins[TEAM.POLICE] + team_round_wins[TEAM.TERRORIST];
					var local_hit_sequence = receive_sequences[? "hit:" + string(my_pid)] ?? -1;
					if (ds_map_exists(receive_sequences, take_key) || take_round < local_round
					|| (global.local_player.stats.Health_points <= 0 && max(player_life_sequence[my_pid], local_hit_sequence) > take_sequence)) {
						send_bot_take_request(bot_id, spawn_sequence, true);
						return;
					}
					// MATCH_STATE muze prijit pozdeji; platne prevzeti zatim nepotvrzujeme.
					if (take_round > local_round || round_resolved) return;
				}
				var pos_x = buffer_read(receive_buffer, buffer_f32);
				var pos_y = buffer_read(receive_buffer, buffer_f32);
				var facing_angle = buffer_read(receive_buffer, buffer_u16) * 360 / 65535;
				var laser_aim = buffer_read(receive_buffer, buffer_bool);
				var aim_x = laser_aim ? buffer_read(receive_buffer, buffer_f16) : lengthdir_x(384, facing_angle);
				var aim_y = laser_aim ? buffer_read(receive_buffer, buffer_f16) : lengthdir_y(384, facing_angle);
				if (instance_exists(bot)) {
					if (spawn_sequence < bot.network_spawn_sequence) return;
					if (spawn_sequence > bot.network_spawn_sequence) {
						// Novy zivot potrebuje cisty HitMap, casovace, efekty i vlastni casti tela.
						client_remove_bot(bot, false);
						bot = noone;
					}
				}
				if (!instance_exists(bot)) {
					ds_map_delete(bot_remove_sequences, bot_id);
					bot = instance_create_layer(pos_x, pos_y, "LivingO", oBot, {network_id: bot_id, network_replica: true});
					bot.network_spawn_sequence = spawn_sequence;
					// Zpozdene zpravy z predchoziho zivota nesmi ovlivnit novou kopii.
					bot.network_group_sequences = array_create(7, spawn_sequence - 1);
					bot.network_motion_sequence = spawn_sequence - 1;
					bot.RotationAngle = facing_angle;
				}
				if (packet_sequence > bot.network_motion_sequence) {
					bot.network_target_x = pos_x;
					bot.network_target_y = pos_y;
					bot.network_target_angle = facing_angle;
					bot.network_motion_sequence = packet_sequence;
					bot.crosshair_x = pos_x + aim_x; bot.crosshair_y = pos_y + aim_y;
				}
			}
			if (fields & BOT_FIELDS.IDENTITY) {
				// Cteni musi byt po jednom: poradi vyhodnoceni prvku pole neni zarucene.
				var identity = array_create(8);
				identity[0] = buffer_read(receive_buffer, buffer_string);
				identity[1] = buffer_read(receive_buffer, buffer_u8);
				for (var field_index = 2; field_index < 8; field_index++) identity[field_index] = buffer_read(receive_buffer, buffer_f32);
				if (packet_sequence > bot.network_group_sequences[0]) {
					bot.network_group_sequences[0] = packet_sequence;
					bot.stats.Name = identity[0]; bot.stats.Team = identity[1];
					bot.stats.Weight = identity[2]; bot.stats.Height = identity[3]; bot.stats.Age = identity[4];
					bot.stats.Max_health_points = identity[5]; bot.stats.Max_stamina_points = identity[6];
					bot.rank_ep = identity[7];
					bot.stats.Rank_ep = bot.rank_ep;
					bot.rank_boost = get_rank_boost(bot.rank_ep);
					bot.rank_less = get_rank_less(bot.rank_ep);
					bot.sprite_index = get_player_team_sprite(bot.stats.Team, bot.network_id);
				}
			}
			if (fields & BOT_FIELDS.GEAR) {
				var gear_ids = 2 * (1 + ATTACHMENTS.total) + 3;
				var gear = [];
				for (var field_index = 0; field_index < gear_ids; field_index++) array_push(gear, buffer_read(receive_buffer, buffer_u16));
				var has_kit = buffer_read(receive_buffer, buffer_bool);
				// Neplatne ID nesmi projit do ItemIndex ani do vykreslovani textur.
				var valid_gear = true;
				for (var field_index = 0; field_index < gear_ids; field_index++) {
					if (gear[field_index] < ITEM.None || gear[field_index] >= ITEM.Total) valid_gear = false;
				}
				if (valid_gear) for (var slot_index = 0; slot_index < 2; slot_index++) {
					var item_id = gear[slot_index * (1 + ATTACHMENTS.total)];
					if (item_id != ITEM.None && (!server_valid_weapon_id(item_id)
					|| !is_real(global.ItemIndex[# item_id, ITEMSTATS.AmmoSpriteID]))) valid_gear = false;
				}
				if (!valid_gear) { client_request_bot_snapshots(); return; }
				if (packet_sequence > bot.network_group_sequences[1]) {
					bot.network_group_sequences[1] = packet_sequence;
					var field_index = 0;
					for (var slot_index = 0; slot_index < 2; slot_index++) {
						bot.WeaponID[slot_index] = gear[field_index++];
						bot.MaxAmmo[slot_index] = bot.WeaponID[slot_index] == ITEM.None ? 0 : global.ItemIndex[# bot.WeaponID[slot_index], ITEMSTATS.MaxAmmo];
						for (var attachment_index = 0; attachment_index < ATTACHMENTS.total; attachment_index++) bot.attachments[slot_index][attachment_index] = gear[field_index++];
					}
					bot.ArmourID = gear[field_index++]; bot.HelmetID = gear[field_index++]; bot.ShieldID = gear[field_index++];
					bot.has_defuse_kit = has_kit;
				}
			}
			if (fields & BOT_FIELDS.VITALS) {
				var hp = buffer_read(receive_buffer, buffer_f32);
				var stamina_points = buffer_read(receive_buffer, buffer_f32);
				var durability = [];
				for (var durability_index = 0; durability_index < 3; durability_index++) array_push(durability, buffer_read(receive_buffer, buffer_f32));
				if (packet_sequence > bot.network_group_sequences[2]) {
					bot.network_group_sequences[2] = packet_sequence;
					if (hp > bot.stats.Health_points && bot.healing && bot.Visible) damage_indicator("+" + string(round(hp - bot.stats.Health_points)), bot.x, bot.y - 30, c_green, spr_Icons, ICON.health);
					if (hp > bot.stats.Health_points) bot.body_blood_stains = [];
					if (!bot.network_ready || hp >= bot.stats.Health_points) { bot.stats.Damage_health_points = hp; bot.HPTimer = -1; }
					else if (bot.HPTimer == -1) bot.HPTimer = game_get_speed(gamespeed_fps) * .5;
					bot.stats.Health_points = hp;
					bot.stats.Stamina_points = stamina_points;
					bot.stats.Damage_stamina_points = stamina_points;
					bot.ArmourDurability = durability;
				}
			}
			if (fields & BOT_FIELDS.ACTION) {
				var bot_state = buffer_read(receive_buffer, buffer_u8);
				var flags = buffer_read(receive_buffer, buffer_u16);
				var active_slot = buffer_read(receive_buffer, buffer_u8);
				var grenade_id = buffer_read(receive_buffer, buffer_u16);
				var mine_id = buffer_read(receive_buffer, buffer_u16);
				var timers = [];
				for (var timer_index = 0; timer_index < 8; timer_index++) array_push(timers, buffer_read(receive_buffer, buffer_f16));
				var gun_x = buffer_read(receive_buffer, buffer_f32);
				var gun_y = buffer_read(receive_buffer, buffer_f32);
				if (active_slot > 1 || grenade_id >= ITEM.Total || mine_id >= ITEM.Total) {
					client_request_bot_snapshots();
					return;
				}
				if (packet_sequence > bot.network_group_sequences[3]) {
					bot.network_group_sequences[3] = packet_sequence;
					if (bot.Reloading && !(flags & PLAYER_FLAGS.RELOADING)) with (bot) bot_reload_particles();
					bot.State = bot_state; bot.WeaponPositionID = clamp(active_slot, 0, 1); bot.WeaponNumber = bot.WeaponPositionID;
					bot.Moving = (flags & PLAYER_FLAGS.MOVING) != 0;
					bot.walking = (flags & PLAYER_FLAGS.WALKING) != 0;
					bot.Reloading = (flags & PLAYER_FLAGS.RELOADING) != 0;
					bot.Flashed = (flags & PLAYER_FLAGS.FLASHED) != 0;
					bot.healing = (flags & PLAYER_FLAGS.HEALING) != 0;
					bot.planting = (flags & PLAYER_FLAGS.PLANTING) != 0;
					bot.EquippedGrenadeID = grenade_id; bot.EquippedLandMineID = mine_id;
					bot.EquippedGrenade = global.ItemIndex[# grenade_id, ITEMSTATS.BulletCasingID];
					bot.EquippedLandMine = global.ItemIndex[# mine_id, ITEMSTATS.BulletCasingID];
					bot.ReloadTime = timers[0]; bot.healing_time = timers[1];
					bot.EquippedGrenadeTimer = timers[2]; bot.EquippedLandMineTimer = timers[3];
					bot.FlashedTimer = timers[4]; bot.equip_timer = timers[5]; bot.equip_time = timers[6]; bot.planting_value = timers[7];
					var next_gun = bot.State == STATES.MACHINE_GUN && gun_x >= 0 ? find_machine_gun_at(gun_x, gun_y) : noone;
					if (instance_exists(bot.machine_gun_object) && bot.machine_gun_object != next_gun
					&& bot.machine_gun_object.stats.Object == bot) bot.machine_gun_object.stats.Object = noone;
					bot.machine_gun_object = next_gun;
					if (instance_exists(bot.machine_gun_object)) bot.machine_gun_object.stats.Object = bot;
				}
			}
			if (fields & BOT_FIELDS.INVENTORY) {
				var inventory = [];
				for (var field_index = 0; field_index < 4; field_index++) array_push(inventory, buffer_read(receive_buffer, buffer_s16));
				if (packet_sequence > bot.network_group_sequences[4]) {
					bot.network_group_sequences[4] = packet_sequence;
					for (var slot_index = 0; slot_index < 2; slot_index++) { bot.Ammo[slot_index] = inventory[slot_index * 2]; bot.ClipAmmo[slot_index] = inventory[slot_index * 2 + 1]; }

				}
			}
			if (fields & BOT_FIELDS.STATS) {
				var counters = [];
				for (var field_index = 0; field_index < 4; field_index++) array_push(counters, buffer_read(receive_buffer, buffer_f32));
				if (packet_sequence > bot.network_group_sequences[5]) {
					bot.network_group_sequences[5] = packet_sequence;
					bot.stats.Kills = counters[0]; bot.stats.Deaths = counters[1]; bot.stats.Assists = counters[2]; bot.stats.Money = counters[3];
				}
			}
			if (fields & BOT_FIELDS.SUPPLIES) {
				var supplies = [];
				for (var field_index = 0; field_index < 8; field_index++) array_push(supplies, buffer_read(receive_buffer, buffer_s16));
				if (packet_sequence > bot.network_group_sequences[6]) {
					bot.network_group_sequences[6] = packet_sequence;
					for (var grenade_index = 0; grenade_index < 4; grenade_index++) bot.Grenades[grenade_index] = supplies[grenade_index];
					for (var mine_index = 0; mine_index < 3; mine_index++) bot.LandMines[mine_index] = supplies[4 + mine_index];
					bot.health_packs = supplies[7];
				}
			}
			bot.network_ready = true;
			if (take_pid == my_pid) {
				ds_map_set(receive_sequences, take_key, packet_sequence);
				if (local_hit_sequence > packet_sequence) bot.stats.Health_points = global.local_player.stats.Health_points;
				take_control_of_bot(bot);
				send_bot_take_request(bot_id, spawn_sequence, true);
			}
			return;
		}
		if (action == BOT_SYNC_ACTION.MOTION) {
			var bot_count = buffer_read(receive_buffer, buffer_u8);
			for (var bot_index = 0; bot_index < bot_count; bot_index++) {
				var bot_id = buffer_read(receive_buffer, buffer_u16);
				var pos_x = buffer_read(receive_buffer, buffer_f32);
				var pos_y = buffer_read(receive_buffer, buffer_f32);
				var facing_angle = buffer_read(receive_buffer, buffer_u16) * 360 / 65535;
				var laser_aim = buffer_read(receive_buffer, buffer_bool);
				var aim_x = laser_aim ? buffer_read(receive_buffer, buffer_f16) : lengthdir_x(384, facing_angle);
				var aim_y = laser_aim ? buffer_read(receive_buffer, buffer_f16) : lengthdir_y(384, facing_angle);
				var bot = find_network_actor(bot_id);
				if (!instance_exists(bot)) {
					if (!ds_map_exists(bot_remove_sequences, bot_id)) client_request_bot_snapshots();
					continue;
				}
				if (packet_sequence <= bot.network_motion_sequence) continue;
				bot.network_motion_sequence = packet_sequence;
				bot.network_target_x = pos_x; bot.network_target_y = pos_y; bot.network_target_angle = facing_angle;
				bot.crosshair_x = pos_x + aim_x; bot.crosshair_y = pos_y + aim_y;
			}
			return;
		}
		if (action == BOT_SYNC_ACTION.REMOVE) {
			var bot_id = buffer_read(receive_buffer, buffer_u16);
			var died = buffer_read(receive_buffer, buffer_bool);
			var pos_x = buffer_read(receive_buffer, buffer_f32);
			var pos_y = buffer_read(receive_buffer, buffer_f32);
			var facing_angle = buffer_read(receive_buffer, buffer_u16) * 360 / 65535;
			var team_id = buffer_read(receive_buffer, buffer_u8);
			var bot_name = buffer_read(receive_buffer, buffer_string);
			var rank_ep = buffer_read(receive_buffer, buffer_f32);
			var kills = buffer_read(receive_buffer, buffer_f32);
			var deaths = buffer_read(receive_buffer, buffer_f32);
			var assists = buffer_read(receive_buffer, buffer_f32);
			var money = buffer_read(receive_buffer, buffer_f32);
			var removed_at = bot_remove_sequences[? bot_id] ?? -1;
			if (packet_sequence <= removed_at) return;
			var bot = find_network_actor(bot_id);
			if (instance_exists(bot)) {
				var latest_state = bot.network_motion_sequence;
				for (var group_index = 0; group_index < 7; group_index++) latest_state = max(latest_state, bot.network_group_sequences[group_index]);
				if (packet_sequence <= latest_state) return;
				bot.x = pos_x; bot.y = pos_y; bot.RotationAngle = facing_angle;
				client_remove_bot(bot, died);
			} else if (died && removed_at < 0) {
				var corpse = instance_create_depth(pos_x, pos_y, 0, oCharDead);
				corpse.mask_index = spr_BotDead;
				corpse.sprite_index = get_player_team_sprite(team_id, bot_id);
				corpse.image_index = 3;
				corpse.image_angle = facing_angle;
			}
			ds_map_set(bot_remove_sequences, bot_id, packet_sequence);
			ds_map_set(bot_registry, bot_id, {Name: bot_name, Team: team_id, Rank_ep: rank_ep,
				Kills: kills, Deaths: deaths, Assists: assists, Money: money, Health_points: 0, network_removal: {died: died}});
			return;
		}
		if (action == BOT_SYNC_ACTION.ROSTER) {
			if (packet_sequence <= bot_roster_sequence) return;
			bot_roster_sequence = packet_sequence;
			bot_roster = [];
			var bot_count = buffer_read(receive_buffer, buffer_u16);
			for (var bot_index = 0; bot_index < bot_count; bot_index++) array_push(bot_roster, buffer_read(receive_buffer, buffer_u16));
			var bot_keys = ds_map_keys_to_array(bot_registry);
			if (!is_array(bot_keys)) bot_keys = [];
			for (var bot_index = 0; bot_index < array_length(bot_keys); bot_index++) {
				var bot_id = bot_keys[bot_index];
				var bot = find_network_actor(bot_id);
				if (!array_contains(bot_roster, bot_id) && instance_exists(bot)) {
					var latest_state = bot.network_motion_sequence;
					for (var group_index = 0; group_index < 7; group_index++) latest_state = max(latest_state, bot.network_group_sequences[group_index]);
					if (packet_sequence <= latest_state) continue;
					// Chybejici ID znamena odebrani kopie, nikoliv dukaz smrti.
					client_remove_bot(bot, false);
					client_request_bot_snapshots();
				}
			}
			for (var bot_index = 0; bot_index < bot_count; bot_index++) if (!instance_exists(find_network_actor(bot_roster[bot_index]))) client_request_bot_snapshots();
		}
	}
}

function client_step_bot(bot) {
	if (!IS_NET) { instance_destroy(bot); return; }
	with (bot) {
		if (!network_ready) exit;
		var interpolation = 1 - exp(-delta_time / 1000000 * 20);
		if (point_distance(x, y, network_target_x, network_target_y) > 256) { x = network_target_x; y = network_target_y; }
		x = lerp(x, network_target_x, interpolation);
		y = lerp(y, network_target_y, interpolation);
		RotationAngle += angle_difference(network_target_angle, RotationAngle) * interpolation;
		RotationAngle = (RotationAngle + 360) mod 360;
		var frame_step = oNetworkManager.round_resolved ? 0 : min(3, delta_time / 1000000 * game_get_speed(gamespeed_fps)) * global.time_step;
		if (Reloading) {
			var duration = max(1, global.ItemIndex[# WeaponID[WeaponPositionID], ITEMSTATS.ReloadSpeed]);
			var previous_time = ReloadTime;
			ReloadTime = min(duration, ReloadTime + frame_step);
			if (previous_time < duration * .5 && ReloadTime >= duration * .5) play_sound(x, y, snd_Reload, id);
		} else ReloadTime = 0;
		if (healing) healing_time = min(global.ItemIndex[# ITEM.HealingKit, ITEMSTATS.ReloadSpeed], healing_time + frame_step);
		if (planting) planting_value = min(planting_max, planting_value + frame_step);
		if (EquippedGrenadeTimer > -1) EquippedGrenadeTimer = max(-1, EquippedGrenadeTimer - frame_step);
		if (EquippedLandMineTimer > -1) EquippedLandMineTimer = max(-1, EquippedLandMineTimer - frame_step);
		if (FlashedTimer > -1) FlashedTimer = max(-1, FlashedTimer - frame_step);
		if (equip_timer > -1) { equip_timer = max(-1, equip_timer - frame_step); equip_time += frame_step; }
		if (ShootTimer > -1) ShootTimer = max(-1, ShootTimer - frame_step);
		if (ShootTimer == -1) CanShoot = true;
		if (HPTimer > 0) HPTimer = max(0, HPTimer - frame_step);
		if (HPTimer == 0) {
			stats.Damage_health_points = max(stats.Health_points, stats.Damage_health_points - stats.Max_health_points / 100 * frame_step);
			if (stats.Damage_health_points <= stats.Health_points) HPTimer = -1;
		}
		has_suppressor = has_attachment(ITEM.suppressor, ATTACHMENTS.suppressor, id, WeaponPositionID);
		bot_update_texture();
		var weapon_offset = State == STATES.Prone ? 64 : 0;
		if (instance_exists(Weapon)) {
			Weapon.x = x + lengthdir_x(weapon_offset, RotationAngle);
			Weapon.y = y + lengthdir_y(weapon_offset, RotationAngle);
			Weapon.image_angle = RotationAngle;
			Weapon.RotationAngle = RotationAngle;
		}
		bot_update_shield();
		if (instance_exists(Legs)) Legs.image_speed = Moving && State != STATES.Prone && !oNetworkManager.round_resolved ? (walking ? WALK_SPD : 1) * Legs.spd * global.time_step : 0;
		FlashLightX = headshot_x;
		FlashLightY = headshot_y;
		if (is_struct(FlashLight)) FlashLight.visible = false;
		if (State == STATES.MACHINE_GUN && instance_exists(machine_gun_object)) {
			machine_gun_object.stats.Object = id;
			machine_gun_object.image_angle = RotationAngle;
			machine_gun_object.stats.Ammo = Ammo[WeaponPositionID];
			machine_gun_object.stats.Clip_ammo = ClipAmmo[WeaponPositionID];
		}
	}
}

function bot_network_shoot_effects(bot, item_id) {
	with (bot) {
		var shot_duration = max(2, global.ItemIndex[# item_id, ITEMSTATS.ShootTimer]);
		// Brokovnice posílá více projektilů ve stejném snímku.
		if (!CanShoot && alarm[3] == shot_duration) exit;
		CanShoot = false;
		ShootTimer = shot_duration;
		alarm[3] = ShootTimer;
		create_shooting_effects(id, item_id);
	}
}

#endregion

#region Prikazy a prevzeti bota

function apply_bot_command(bot, command_x, command_y) {
	with (bot) {
		set_state(STATES.MoveCommand);
		target_x = clamp(command_x, 0, room_width); target_y = clamp(command_y, 0, room_height);
		command_timer = command_time; command_stuck_timer = command_stuck_time;
		command_last_x = x; command_last_y = y; mv_timer = 0; MoveTime = 0;
	}
}

function command_network_bot(bot, command_x, command_y) {
	if (!IS_NET || oNetworkManager.is_server) { apply_bot_command(bot, command_x, command_y); return; }
	with (oNetworkManager) {
		buffer_seek(send_buffer, buffer_seek_start, 0);
		buffer_write(send_buffer, buffer_u8, PACKET.BOT_SYNC);
		buffer_write(send_buffer, buffer_u32, send_sequence++);
		buffer_write(send_buffer, buffer_u8, BOT_SYNC_ACTION.COMMAND);
		buffer_write(send_buffer, buffer_u16, bot.network_id);
		buffer_write(send_buffer, buffer_f32, command_x);
		buffer_write(send_buffer, buffer_f32, command_y);
		network_send_udp(client_socket, server_ip, server_port, send_buffer, buffer_tell(send_buffer));
	}
}

// Prenos vybaveni je spolecny pro singleplayer a serverem potvrzene prevzeti.
function send_bot_take_request(bot_id, spawn_sequence, confirmed = false) {
	with (oNetworkManager) {
		if (is_server || !is_connected) return;
		buffer_seek(send_buffer, buffer_seek_start, 0);
		buffer_write(send_buffer, buffer_u8, PACKET.BOT_SYNC);
		buffer_write(send_buffer, buffer_u32, send_sequence++);
		buffer_write(send_buffer, buffer_u8, BOT_SYNC_ACTION.TAKE);
		buffer_write(send_buffer, buffer_u16, bot_id);
		buffer_write(send_buffer, buffer_bool, confirmed);
		buffer_write(send_buffer, buffer_u32, spawn_sequence);
		network_send_udp(client_socket, server_ip, server_port, send_buffer, buffer_tell(send_buffer));
	}
}

function take_control_of_bot(bot) {
	// V SP prebira hrac bota az bez vlastnich zivotu; Lifes zustava na nule.
	if (!IS_NET && global.player_stats.Lifes > 0) return;
	var player = global.local_player;
	if(!instance_exists(bot) || bot.object_index != oBot || bot.stats.Health_points <= 0 || bot.stats.Team != player.stats.Team) return;
	reset_hit_map(player);
	player.body_blood_stains = [];
	if (IS_NET) {
		ds_grid_clear(global.Inventory, 0);
		ds_grid_clear(global.MouseSlot, 0);
	}

	var taken_machine_gun = bot.machine_gun_object;
	var taken_prone = bot.State == STATES.Prone;
	if(bot.State == STATES.MACHINE_GUN || instance_exists(bot.machine_gun_object)){
		with(bot) bot_release_machine_gun();
	}

	for(var weapon_slot = 0; weapon_slot < 2; weapon_slot++){
		var weapon_id = bot.WeaponID[weapon_slot];
		if(weapon_id != ITEM.None){
			insert_item_to_slot(OtherSlot.Primary + weapon_slot, weapon_id, 1,
				bot.Ammo[weapon_slot], bot.ClipAmmo[weapon_slot],
				global.ItemIndex[# weapon_id, ITEMSTATS.BaseDurability],
				bot.attachments[weapon_slot][ATTACHMENTS.scope],
				bot.attachments[weapon_slot][ATTACHMENTS.barrel],
				bot.attachments[weapon_slot][ATTACHMENTS.grip],
				bot.attachments[weapon_slot][ATTACHMENTS.suppressor], "Weapon");
		}
	}

	if(bot.ShieldID != ITEM.None){
		insert_item_to_slot(OtherSlot.Shield, bot.ShieldID, 1, 0, 0, bot.ArmourDurability[2],
			ITEM.None, ITEM.None, ITEM.None, ITEM.None, "Shield");
	}
	if(bot.ArmourID != ITEM.None){
		insert_item_to_slot(OtherSlot.Armour, bot.ArmourID, 1, 0, 0, bot.ArmourDurability[0],
			ITEM.None, ITEM.None, ITEM.None, ITEM.None, "Armour");
	}
	if(bot.HelmetID != ITEM.None){
		insert_item_to_slot(OtherSlot.Helmet, bot.HelmetID, 1, 0, 0, bot.ArmourDurability[1],
			ITEM.None, ITEM.None, ITEM.None, ITEM.None, "Helmet");
	}

	var grenade_ids = [ITEM.HEGrenade, ITEM.flashbang, ITEM.smoke, ITEM.molotov];
	for(var grenade_index = 0; grenade_index < array_length(grenade_ids); grenade_index++){
		if(bot.Grenades[grenade_index] > 0){
			gain_item(grenade_ids[grenade_index], bot.Grenades[grenade_index], 0, 0, 0,
				ITEM.None, ITEM.None, ITEM.None, ITEM.None, false);
		}
	}

	var landmine_ids = [ITEM.HELandMine, ITEM.CELandMine, ITEM.LELandMine];
	for(var landmine_index = 0; landmine_index < array_length(landmine_ids); landmine_index++){
		if(bot.LandMines[landmine_index] > 0){
			gain_item(landmine_ids[landmine_index], bot.LandMines[landmine_index], 0, 0, 0,
				ITEM.None, ITEM.None, ITEM.None, ITEM.None, false);
		}
	}

	if (bot.health_packs > 0) gain_item(ITEM.HealingKit, bot.health_packs, 0, 0, 0, ITEM.None, ITEM.None, ITEM.None, ITEM.None, false);
	if (bot.has_defuse_kit) gain_item(ITEM.defuse_kit, 1, 0, 0, 0, ITEM.None, ITEM.None, ITEM.None, ITEM.None, false);

	player.x = bot.x;
	player.y = bot.y;
	if (!IS_NET) {
		var card_ids = [ITEM.gold_card, ITEM.magenta_card, ITEM.red_card, ITEM.aqua_card,
			ITEM.green_card, ITEM.black_card, ITEM.white_card];
		for (var card_index = 0; card_index < array_length(card_ids); card_index++) {
			if (find_item(card_ids[card_index]) != -1) continue;
			// Pri plnem inventari vybaveni nezahodime: zustane lezet u prevzateho bota.
			if (is_inventory_full(card_ids[card_index])) {
				for (var slot_index = INVENTORY_SIZE - 1; slot_index >= 0; slot_index--) {
					var slot_item = global.Inventory[# slot_index, INDEX.slot_id];
					if (array_contains(card_ids, slot_item)) continue;
					request_item_drop(slot_item, player.x, player.y,
						global.Inventory[# slot_index, INDEX.slot_ammo], global.Inventory[# slot_index, INDEX.slot_clip_ammo],
						global.Inventory[# slot_index, INDEX.slot_durability], global.Inventory[# slot_index, INDEX.SlotAmount],
						global.Inventory[# slot_index, INDEX.slot_scope], global.Inventory[# slot_index, INDEX.slot_barrel],
						global.Inventory[# slot_index, INDEX.slot_grip], global.Inventory[# slot_index, INDEX.slot_suppressor]);
					for (var field_index = 0; field_index < INDEX.Total; field_index++) global.Inventory[# slot_index, field_index] = 0;
					break;
				}
			}
			gain_item(card_ids[card_index], 1, 0, 0, 0, ITEM.None, ITEM.None, ITEM.None, ITEM.None, false);
		}
	}
	player.RotationAngle = bot.RotationAngle;
	player.sprite_index = bot.sprite_index;
	player.image_index = taken_prone ? TEXTURES.prone : TEXTURES.no_weapon;
	player.depth = layer_get_depth("LivingO");
	player.visible = true;
	player.Visible = true;
	if(instance_exists(player.Legs)){
		player.Legs.Visible = true;
		player.Legs.visible = true;
	}
	if(instance_exists(player.Knife)) player.Knife.visible = true;
	player.stats.Health_points = bot.stats.Health_points;
	player.stats.Max_health_points = bot.stats.Max_health_points;
	player.stats.Damage_health_points = player.stats.Health_points;
	player.stats.Stamina_points = bot.stats.Stamina_points;
	player.stats.Damage_stamina_points = bot.stats.Stamina_points;
	player.WeaponNumber = bot.WeaponPositionID;
	player.WeaponID = OtherSlot.Primary + bot.WeaponPositionID;
	if(global.Inventory[# player.WeaponID, INDEX.slot_id] == ITEM.None){
		player.WeaponID = global.Inventory[# OtherSlot.Primary, INDEX.slot_id] != ITEM.None
			? OtherSlot.Primary : OtherSlot.Secondary;
		player.WeaponNumber = player.WeaponID - OtherSlot.Primary;
	}
	player.weapon_shooting_mode = 0;
	player.moving_state = taken_prone ? STATES_PLAYER.prone_state : STATES_PLAYER.none_state;
	player.LegHB.visible = taken_prone;
	player.Legs.visible = !taken_prone;
	player.WX = taken_prone ? 64 : 8;
	player.WY = taken_prone ? 64 : 8;
	if(taken_prone){
		player.HeadHB.image_index = HITBOX.HeadProne;
		player.BodyHB.image_index = HITBOX.BodyProne;
		player.ArmHB.image_index = HITBOX.ArmProne;
		player.LegHB.image_index = HITBOX.LegProne;
	}
	player.Reloading = false;
	player.ReloadTime = 0;
	player.ReloadTimer = -1;
	player.equip_timer = -1;
	player.shooting = false;
	player.CanShoot = true;
	player.ShootTimer = -1;
	player.ScopeIn = false;
	player.player_can_shoot = true;
	player.death_handled = false;
	player.death_from_server = false;
	player.HPTimer = -1;
	player.Healing = false;
	player.HealingTime = -1;
	player.healing_pending = false;
	player.selected_bot = noone;
	player.bot_select_index = -1;

	if(instance_exists(taken_machine_gun)){
		player.machine_gun_take_loadout = {
			gun: taken_machine_gun,
			primary: array_create(INDEX.Total, 0),
			weapon_slot: player.WeaponID
		};
		for(var slot_index = 0; slot_index < INDEX.Total; slot_index++){
			player.machine_gun_take_loadout.primary[slot_index] = global.Inventory[# OtherSlot.Primary, slot_index];
		}
		if(!mount_local_player_to_machine_gun(player, taken_machine_gun)){
			player.machine_gun_take_loadout = undefined;
		}
	}

	instance_destroy(bot);
	if (IS_NET) {
		with (player) { equip_network_propagate(); weapon_network_propagate(); }
	}

	with(objZUIMain) zui_destroy();
	oDraw.spectating = false;
	oDraw.spectate_target = noone;
	oDraw.RespawnMenu = false;
	if (oDraw.BackGround >= 0 && surface_exists(oDraw.BackGround)) surface_free(oDraw.BackGround);
	oDraw.BackGround = -1;
	oDraw.alarm[0] = -1;
	with (oSpectateControl) instance_destroy();
}

#endregion
