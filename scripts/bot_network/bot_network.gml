// Hráči používají ID 0..max_clients, boti 256..65534, 65535 znamená prostředí.
enum BOT_SYNC_ACTION { STATE, MOTION, REMOVE, ROSTER, REQUEST, COMMAND }
enum BOT_FIELDS { IDENTITY = 1, GEAR = 2, VITALS = 4, ACTION = 8, INVENTORY = 16, STATS = 32, SUPPLIES = 64, ALL = 127 }

function find_network_actor(actor_id) {
	if (actor_id < 0 || actor_id == 65535) return noone;
	if (actor_id < 256) return find_instance_by_network_id(oPlayer, actor_id);
	var bot = ds_map_find_value(oNetworkManager.bot_registry, actor_id);
	if (is_undefined(bot) || is_struct(bot)) return noone;
	return instance_exists(bot) ? bot : noone;
}

function network_actor_stats(actor_id) {
	var actor = find_network_actor(actor_id);
	if (instance_exists(actor)) return actor.stats;
	if (actor_id >= 256 && actor_id != 65535) {
		var bot_stats = ds_map_find_value(oNetworkManager.bot_registry, actor_id);
		if (is_struct(bot_stats)) return bot_stats;
	}
	return undefined;
}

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

function server_send_bot_state(bot, fields, socket_key = "", groups = undefined) {
	with (oNetworkManager) {
		if (!is_server || !instance_exists(bot) || !bot.network_ready) return;
		if (is_undefined(groups)) groups = bot_network_groups(bot);
		buffer_seek(send_buffer, buffer_seek_start, 0);
		buffer_write(send_buffer, buffer_u8, PACKET.BOT_SYNC);
		buffer_write(send_buffer, buffer_u32, send_sequence++);
		buffer_write(send_buffer, buffer_u8, BOT_SYNC_ACTION.STATE);
		buffer_write(send_buffer, buffer_u16, bot.network_id);
		buffer_write(send_buffer, buffer_u8, fields);
		if (fields == BOT_FIELDS.ALL) {
			buffer_write(send_buffer, buffer_f32, bot.x);
			buffer_write(send_buffer, buffer_f32, bot.y);
			buffer_write(send_buffer, buffer_u16, round(bot.RotationAngle * 65535 / 360));
			var laser_aim = has_attachment(ITEM.laser, ATTACHMENTS.barrel, bot, bot.WeaponPositionID);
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
			for (var client_index = 0; client_index < array_length(client_keys); client_index++) sent_server_udp(server_socket, client_keys[client_index], send_buffer);
		}
	}
}

function server_send_bot_snapshots(socket_key = "") {
	var bot_keys = ds_map_keys_to_array(oNetworkManager.bot_registry);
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
			for (var client_index = 0; client_index < array_length(client_keys); client_index++) sent_server_udp(server_socket, client_keys[client_index], send_buffer);
		}
		if (refresh) {
			buffer_seek(send_buffer, buffer_seek_start, 0);
			buffer_write(send_buffer, buffer_u8, PACKET.BOT_SYNC);
			buffer_write(send_buffer, buffer_u32, send_sequence++);
			buffer_write(send_buffer, buffer_u8, BOT_SYNC_ACTION.ROSTER);
			buffer_write(send_buffer, buffer_u16, array_length(living_ids));
			for (var bot_index = 0; bot_index < array_length(living_ids); bot_index++) buffer_write(send_buffer, buffer_u16, living_ids[bot_index]);
			var client_keys = ds_map_keys_to_array(clients);
			for (var client_index = 0; client_index < array_length(client_keys); client_index++) sent_server_udp(server_socket, client_keys[client_index], send_buffer);
		}
	}
}

function server_remove_bot(bot) {
	if (!oNetworkManager.is_server || bot.network_id < 256) return;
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
			for (var client_index = 0; client_index < array_length(client_keys); client_index++) sent_server_udp(server_socket, client_keys[client_index], send_buffer);
		}
	}
}

function server_reset_bots() {
	instance_activate_object(oBot);
	var bot_keys = ds_map_keys_to_array(oNetworkManager.bot_registry);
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
		bot = instance_create_depth(spawn.pos_x, spawn.pos_y, spawn.draw_depth, oBot, {network_id: bot_id});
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
	oNetworkManager.bot_refresh_at = 0;
}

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
		var action = buffer_read(receive_buffer, buffer_u8);
		if (action == BOT_SYNC_ACTION.STATE) {
			var bot_id = buffer_read(receive_buffer, buffer_u16);
			var fields = buffer_read(receive_buffer, buffer_u8);
			var removed_at = ds_map_find_value(bot_remove_sequences, bot_id);
			if (!is_undefined(removed_at) && packet_sequence <= removed_at) return;
			if (packet_sequence < bot_roster_sequence && !array_contains(bot_roster, bot_id)) return;
			var bot = find_network_actor(bot_id);
			if (!instance_exists(bot) && fields != BOT_FIELDS.ALL) { client_request_bot_snapshots(); return; }
			if (fields == BOT_FIELDS.ALL) {
				var pos_x = buffer_read(receive_buffer, buffer_f32);
				var pos_y = buffer_read(receive_buffer, buffer_f32);
				var facing_angle = buffer_read(receive_buffer, buffer_u16) * 360 / 65535;
				var laser_aim = buffer_read(receive_buffer, buffer_bool);
				var aim_x = laser_aim ? buffer_read(receive_buffer, buffer_f16) : lengthdir_x(384, facing_angle);
				var aim_y = laser_aim ? buffer_read(receive_buffer, buffer_f16) : lengthdir_y(384, facing_angle);
				if (!instance_exists(bot)) {
					ds_map_delete(bot_remove_sequences, bot_id);
					bot = instance_create_layer(pos_x, pos_y, "LivingO", oBot, {network_id: bot_id, network_replica: true});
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
				var identity = [buffer_read(receive_buffer, buffer_string), buffer_read(receive_buffer, buffer_u8)];
				for (var field_index = 2; field_index < 8; field_index++) array_push(identity, buffer_read(receive_buffer, buffer_f32));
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
				if (packet_sequence > bot.network_group_sequences[1]) {
					bot.network_group_sequences[1] = packet_sequence;
					var field_index = 0;
					for (var slot_index = 0; slot_index < 2; slot_index++) {
						bot.WeaponID[slot_index] = gear[field_index++];
						bot.MaxAmmo[slot_index] = global.ItemIndex[# bot.WeaponID[slot_index], ITEMSTATS.MaxAmmo];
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
					if (hp > bot.stats.Health_points && bot.healing) damage_indicator("+" + string(round(hp - bot.stats.Health_points)), bot.x, bot.y - 30, c_green, spr_Icons, ICON.health);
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
					if (instance_exists(bot.machine_gun_object) && bot.State != STATES.MACHINE_GUN) bot.machine_gun_object.stats.Object = noone;
					bot.machine_gun_object = gun_x >= 0 ? find_machine_gun_at(gun_x, gun_y) : noone;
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
				Kills: kills, Deaths: deaths, Assists: assists, Money: money, Health_points: 0});
			return;
		}
		if (action == BOT_SYNC_ACTION.ROSTER) {
			if (packet_sequence <= bot_roster_sequence) return;
			bot_roster_sequence = packet_sequence;
			bot_roster = [];
			var bot_count = buffer_read(receive_buffer, buffer_u16);
			for (var bot_index = 0; bot_index < bot_count; bot_index++) array_push(bot_roster, buffer_read(receive_buffer, buffer_u16));
			var bot_keys = ds_map_keys_to_array(bot_registry);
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
		Weapon.x = x + lengthdir_x(weapon_offset, RotationAngle);
		Weapon.y = y + lengthdir_y(weapon_offset, RotationAngle);
		Weapon.image_angle = RotationAngle;
		Weapon.RotationAngle = RotationAngle;
		Weapon.Visible = Visible && State != STATES.MACHINE_GUN && stats.Health_points > 0;
		bot_update_shield();
		Legs.image_speed = Moving && State != STATES.Prone && !oNetworkManager.round_resolved ? (walking ? WALK_SPD : 1) * Legs.spd * global.time_step : 0;
		FlashLightX = headshot_x;//Weapon.x + lengthdir_x(WeaponDistance, RotationAngle);
		FlashLightY = headshot_y;// Weapon.y + lengthdir_y(WeaponDistance, RotationAngle);
		if (FlashLight != undefined) { FlashLight.x = FlashLightX; FlashLight.y = FlashLightY; FlashLight.angle = RotationAngle; FlashLight.visible = Visible; }
		if (instance_exists(machine_gun_object)) {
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
		if (Visible) create_shooting_effects(id, item_id);
	}
}

function apply_bot_command(bot, command_x, command_y) {
	with (bot) {
		set_state(STATES.MoveCommand);
		target_x = clamp(command_x, 0, room_width); target_y = clamp(command_y, 0, room_height);
		command_timer = command_time; command_stuck_timer = command_stuck_time;
		command_last_x = x; command_last_y = y; mv_timer = 0; MoveTime = 0;
	}
}

function handle_bot_sync_server(socket_key) {
	with (oNetworkManager) {
		var action = buffer_read(receive_buffer, buffer_u8);
		if (action == BOT_SYNC_ACTION.REQUEST) { server_send_bot_snapshots(socket_key); return; }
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

function server_reward_actor_kill(attacker_id, victim, item_id, body_part) {
	var attacker_stats = network_actor_stats(attacker_id);
	var team_kill = !is_undefined(attacker_stats) && attacker_stats.Team == victim.stats.Team;
	if (!team_kill) award_damage_assists(victim, attacker_id);
	with (oNetworkManager) {
		if (victim.object_index == oBot) victim.stats.Deaths++;
		else {
			var victim_stats = ds_map_find_value(player_stats, victim.network_id);
			if (!is_undefined(victim_stats)) ds_map_set(victim_stats, "Deaths", server_player_stat_value(victim_stats, "Deaths") + 1);
			if (victim.network_id == my_pid) global.game_struct.Match_deaths++;
		}
		if (attacker_id < 0 || attacker_id == victim.network_id || is_undefined(attacker_stats)) return team_kill;
		var reward = global.ItemIndex[# item_id, ITEMSTATS.reward];
		if (attacker_id >= 256) {
			attacker_stats.Money = team_kill ? max(0, attacker_stats.Money - TEAM_KILL_PENALTY) : attacker_stats.Money + reward;
			if (!team_kill) attacker_stats.Kills++;
		} else {
			var actor_score = ds_map_find_value(player_stats, attacker_id);
			if (!is_undefined(actor_score)) {
				var money = server_player_stat_value(actor_score, "Money");
				money = team_kill ? max(0, money - TEAM_KILL_PENALTY) : money + reward;
				ds_map_set(actor_score, "Money", money);
				if (!team_kill) {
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
				if (attacker_id == my_pid) { global.player_stats.Money = money; if (!team_kill) global.game_struct.Match_kills++; }
			}
		}
	}
	return team_kill;
}

function server_process_bot_hit(attacker_id, bot, body_part, impact_pos, item_id, penetration_damage, shot_start, projectile_id, server_authority, damage_source = noone) {
	if (bot.stats.Health_points <= 0) return;
	var previous_hp = bot.stats.Health_points;
	var result = server_calculate_authoritative_hit(attacker_id, bot, body_part, impact_pos, item_id, penetration_damage, shot_start, server_authority, projectile_id, damage_source);
	if (result.damage <= 0) return;
	bot.enemy_aimpunch = result.damage * result.aimpunch_modifier;
	bot.enemy_aimpunch_direction = point_direction(shot_start[0], shot_start[1], impact_pos[0], impact_pos[1]);
	hit_remote_object(result.damage, bot, body_part, impact_pos, result.hit_spd_mod, result.aimpunch_modifier, result.equip_dur, attacker_id, item_id);
	bot.stats.Health_points = max(0, previous_hp - result.damage);
	if (attacker_id == oNetworkManager.my_pid && instance_exists(oCrosshair)) oCrosshair.HitMarker = body_part <= HITBOX.HeadProne ? 4 : 0;
	if (bot.stats.Health_points <= 0) {
		bot.death_timestamp = current_time;
		server_reward_actor_kill(attacker_id, bot, item_id, body_part);
		server_check_round_end();
	}
	server_broadcast_hit(attacker_id, bot.network_id, result.damage, item_id, body_part, impact_pos, result.hit_spd_mod, result.aimpunch_modifier, result.equip_dur, bot.stats.Health_points);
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
		for (var client_index = 0; client_index < array_length(client_keys); client_index++) sent_server_udp(server_socket, client_keys[client_index], send_buffer);
	}
}
