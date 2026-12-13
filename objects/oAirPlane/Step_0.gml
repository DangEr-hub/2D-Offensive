if (network_visual_only) {
	// Let pokračuje mezi pakety. Korekce může ubrat nejvýš 15 % kroku.
	speed = 0;
	var frame_step = min(delta_time * game_get_speed(gamespeed_fps) / 1000000, 3);
	var travel = network_move_speed * frame_step;
	var travel_x = lengthdir_x(travel, network_target_direction);
	var travel_y = lengthdir_y(travel, network_target_direction);
	network_target_x += travel_x;
	network_target_y += travel_y;
	x += travel_x;
	y += travel_y;

	var correction_blend = 1 - power(.90, frame_step);
	var correction_x = (network_target_x - x) * correction_blend;
	var correction_y = (network_target_y - y) * correction_blend;
	var correction_length = point_distance(0, 0, correction_x, correction_y);
	var correction_limit = travel * .15;
	if (correction_length > correction_limit) {
		var correction_scale = correction_limit / correction_length;
		correction_x *= correction_scale;
		correction_y *= correction_scale;
	}
	x += correction_x;
	y += correction_y;
	direction = network_target_direction;
	image_angle += angle_difference(network_target_direction, image_angle) * correction_blend;
} else {
	var frame_step = IS_NET ? min(delta_time * game_get_speed(gamespeed_fps) / 1000000, 3) : 1;
	speed = base_spd * global.time_step * frame_step;
}

part_pos = [local_to_world(32, 139), local_to_world(32, 116)];

if (audio_emitter_exists(Emitter)) {
	var listener_target = get_audio_listener_target();
	var emitter_x = instance_exists(listener_target) ? get_spatial_audio_x(x, listener_target) : x;
	audio_emitter_position(Emitter, emitter_x, y, 0);
	if (instance_exists(global.local_player)) {
		audio_emitter_gain(Emitter, clamp(global.local_player.muffled_sounds, 0, 1));
		audio_emitter_pitch(Emitter, max(1 / 256, global.local_player.muffled_sounds * global.time_step));
	}
}

if (global.DrawParticles && instance_exists(oParticleSystem)) {
    part_particles_create(global.ParticleSystem, part_pos[0][0], part_pos[0][1], oParticleSystem.fire_particle, 2);
    part_particles_create(global.ParticleSystem, part_pos[1][0], part_pos[1][1], oParticleSystem.fire_particle, 2);
    part_particles_create(global.ParticleSystem, part_pos[0][0], part_pos[0][1], oParticleSystem.flame_particle, 2);
    part_particles_create(global.ParticleSystem, part_pos[1][0], part_pos[1][1], oParticleSystem.flame_particle, 2);
}

if(fog_timer > -1){ fog_timer -= global.time_step; }

if(fog_timer == -1){
	var Fog = create_fog(part_pos[0][0], part_pos[0][1], 15, random(360), 0.25, random_range(.5, 1), 
		5, .5, 
		.25, 2 * game_get_speed(gamespeed_fps),
		[lengthdir_x(5, image_angle - 180), lengthdir_y(5, image_angle - 180), true]
	);
	create_fog(part_pos[1][0], part_pos[1][1], 15, random(360), 0.25, random_range(.5, 1), 
		5, .5, 
		.25, 2 * game_get_speed(gamespeed_fps),
		[lengthdir_x(5, image_angle - 180), lengthdir_y(5, image_angle - 180), true]
	);	
	fog_timer = 5;
}

if (network_authority && IS_NET && oNetworkManager.is_server) {
	network_sync_timer -= global.time_step;
	if (network_sync_timer <= 0) {
		server_process_airplane_update(id);
		network_sync_timer = 10;
	}
}

if (network_authority) {
	var s_width = sprite_get_width(sprite_index);
	if(x <= oDraw.ViewX - s_width*3 || x >= oDraw.ViewX + oDraw.ViewW + s_width*3 ||
	y <= oDraw.ViewY - s_width*3 || y >= oDraw.ViewY + oDraw.ViewH + s_width*3 ||
	x <= 0 - s_width || x >= room_width + s_width || y <= 0 - s_width || y >= room_height + s_width){
		if (IS_NET && oNetworkManager.is_server) {
			server_process_airplane_destroy(id, false);
		}
		instance_destroy(id);
	}
}

if(network_authority && stats.Health_points <= 0){
	if (IS_NET && oNetworkManager.is_server) {
		server_process_airplane_destroy(id, true);
	}
	explosion_create(10, [x, y], stats.Damage, true, id, stats.Item_id);
}











