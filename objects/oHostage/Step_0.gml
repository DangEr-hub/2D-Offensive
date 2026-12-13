var moved = false;

if (place_meeting(x, y, oWater)) {
	in_water = true;
	in_water_timer = game_get_speed(gamespeed_fps);
} else {
	if (in_water_timer > -1) in_water_timer -= global.time_step;
	in_water = in_water_timer > -1;
}

if (VisibilityTimer > 0) {
	VisibilityTimer--;
} else {
	Visible = false;
}

if (check_vis_timer > 0) {
	check_vis_timer--;
} else if (instance_exists(global.local_player)) {
	check_vis_timer = check_vis_time;
	var observer = global.local_player;
	if (instance_exists(oDraw) && oDraw.spectating && instance_exists(oDraw.spectate_target)) observer = oDraw.spectate_target;
	var in_fov;
	if (observer == global.local_player) {
		var observer_ax = real(observer.ax), observer_ay = real(observer.ay);
		var observer_bx = real(observer.bx), observer_by = real(observer.by);
		var observer_cx = real(observer.cx), observer_cy = real(observer.cy);
		in_fov = point_in_triangle(bbox_left, bbox_top, observer_ax, observer_ay, observer_bx, observer_by, observer_cx, observer_cy)
			|| point_in_triangle(bbox_right, bbox_top, observer_ax, observer_ay, observer_bx, observer_by, observer_cx, observer_cy)
			|| point_in_triangle(bbox_left, bbox_bottom, observer_ax, observer_ay, observer_bx, observer_by, observer_cx, observer_cy)
			|| point_in_triangle(bbox_right, bbox_bottom, observer_ax, observer_ay, observer_bx, observer_by, observer_cx, observer_cy);
	} else {
		in_fov = abs(angle_difference(point_direction(observer.x, observer.y, x, y), observer.RotationAngle)) <= global.field_view;
	}

	if (in_fov
	&& collision_line(x, y, observer.x, observer.y, oParentTile, true, false) == noone
	&& collision_line(x, y, observer.x, observer.y, oSmokeTile, true, false) == noone) {
		Visible = true;
		VisibilityTimer = VisibilityTime;
	}
}

if (instance_exists(Legs)) Legs.Visible = Visible;
if (instance_exists(HeadHB)) HeadHB.Visible = Visible;
if (instance_exists(BodyHB)) BodyHB.Visible = Visible;
if (instance_exists(ArmHB)) ArmHB.Visible = Visible;

if (hit_timer > -1) {
	hit_timer--;
}

stats.Health_points = clamp(stats.Health_points, 0, stats.Max_health_points);
stats.Damage_health_points = clamp(stats.Damage_health_points, 0, stats.Max_health_points);

if (HPTimer > 0) {
	HPTimer = max(0, HPTimer - global.time_step);
} else if (HPTimer == 0) {
	stats.Damage_health_points = max(
		stats.Health_points,
		stats.Damage_health_points - stats.Max_health_points / 100
	);

	if (stats.Damage_health_points <= stats.Health_points) {
		HPTimer = -1;
	}
}

if (stats.Health_points <= 0) {
	if (instance_exists(Legs)) instance_destroy(Legs);
	if (instance_exists(HeadHB)) instance_destroy(HeadHB);
	if (instance_exists(BodyHB)) instance_destroy(BodyHB);
	if (instance_exists(ArmHB)) instance_destroy(ArmHB);

	var EnemyDead = instance_create_depth(x, y, depth, oCharDead);
	EnemyDead.mask_index = spr_BotDead;
	EnemyDead.sprite_index = sprite_index;
	EnemyDead.image_index = 1;
	EnemyDead.image_angle = image_angle;

	instance_destroy();
	exit;
}

// Čím méně životů zbývá, tím rychlejší a hlubší je dech.
var injury = 1 - stats.Health_points / max(1, stats.Max_health_points);
var br_amp = lerp(.012, .04, injury);
var br_spd = lerp(.11, .28, injury);
var br_dt_ms = min(delta_time / 1000, 50) * global.time_step;
br_phase = (br_phase + br_spd * br_dt_ms) mod 360;
body_visual_scale = 1 + br_amp * dsin(br_phase);
if (injury == 0 && array_length(body_blood_stains) > 0) body_blood_stains = [];

// Smrt neukončuje kolo; po jeho ukončení se už nerozbíhá následování ani záchrana.
if (IS_NET && (oNetworkManager.round_resolved || oDraw.bomb_detonation_pending)) {
	Legs.image_speed = 0;
	exit;
}
var has_movement_authority = !IS_NET || oNetworkManager.is_server;
if (!has_movement_authority) {
	// Klient nehledá vlastní cestu; pouze vyhlazuje stav přijatý od serveru.
	var old_x = x;
	var old_y = y;
	var network_blend = 1 - power(0.001, min(delta_time / 1000000, 0.05));
	x = lerp(x, network_target_x, network_blend);
	y = lerp(y, network_target_y, network_blend);
	var angle_delta = ((network_target_angle - RotationAngle + 540) mod 360) - 180;
	RotationAngle = (RotationAngle + angle_delta * network_blend + 360) mod 360;
	image_angle = RotationAngle;
	moved = point_distance(old_x, old_y, x, y) > 0.01;
} else if (rescuing) {
	if (!instance_exists(rescuing_player)
	|| rescuing_player.stats.Team != TEAM.POLICE
	|| rescuing_player.stats.Health_points <= 0) {
		rescuing = false;
		rescuing_player = noone;
		if (IS_NET) server_send_interest_hostages();
	}

	if (instance_exists(rescuing_player)) {
		var distance_to_player = point_distance(x, y, rescuing_player.x, rescuing_player.y);
		if (distance_to_player > follow_distance + 0.5) {
			if (follow_grid == -1) {
				follow_grid = mp_grid_create(0, 0, ceil(room_width / 32), ceil(room_height / 32), 32, 32);
				follow_path = path_add();
			}
			if (current_time >= follow_repath_at) {
				follow_repath_at = current_time + 500;
				mp_grid_clear_all(follow_grid);
				instance_activate_object(oParentTile);
				// Rezerva pokryje masku rukojmího při libovolném natočení.
				var mask_x = max(abs(sprite_get_bbox_left(mask_index) - sprite_get_xoffset(mask_index)),
					abs(sprite_get_bbox_right(mask_index) - sprite_get_xoffset(mask_index)));
				var mask_y = max(abs(sprite_get_bbox_top(mask_index) - sprite_get_yoffset(mask_index)),
					abs(sprite_get_bbox_bottom(mask_index) - sprite_get_yoffset(mask_index)));
				var clearance = ceil(point_distance(0, 0, mask_x, mask_y)) + 1;
				var grid_id = follow_grid;
				with (oParentTile) {
					// Blokujeme středy buněk uvnitř rozšířeného obdélníku překážky.
					var cell_left = ceil((bbox_left - clearance - 16) / 32);
					var cell_top = ceil((bbox_top - clearance - 16) / 32);
					var cell_right = floor((bbox_right + clearance - 16) / 32);
					var cell_bottom = floor((bbox_bottom + clearance - 16) / 32);
					if (cell_left <= cell_right && cell_top <= cell_bottom) {
						mp_grid_add_rectangle(grid_id, cell_left * 32, cell_top * 32,
							cell_right * 32 + 31, cell_bottom * 32 + 31);
					}
				}
				// Z aktuální pozice smíme vyjít i těsně u zdi; skutečný pohyb stále kontroluje masku.
				mp_grid_clear_cell(follow_grid, floor(x / 32), floor(y / 32));
				var goal_x = rescuing_player.x;
				var goal_y = rescuing_player.y;
				var best_goal_distance = infinity;
				// Hráč může stát těsně u překážky; cíl hledáme i v jeho nejbližším okolí.
				for (var cell_x = max(0, floor(goal_x / 32) - 2); cell_x <= min(ceil(room_width / 32) - 1, floor(rescuing_player.x / 32) + 2); cell_x++) {
					for (var cell_y = max(0, floor(rescuing_player.y / 32) - 2); cell_y <= min(ceil(room_height / 32) - 1, floor(rescuing_player.y / 32) + 2); cell_y++) {
						if (mp_grid_get_cell(follow_grid, cell_x, cell_y) != 0) continue;
						var candidate_x = cell_x * 32 + 16;
						var candidate_y = cell_y * 32 + 16;
						var candidate_distance = point_distance(candidate_x, candidate_y, rescuing_player.x, rescuing_player.y);
						if (candidate_distance < best_goal_distance) {
							best_goal_distance = candidate_distance;
							goal_x = candidate_x;
							goal_y = candidate_y;
						}
					}
				}
				path_clear_points(follow_path);
				if (best_goal_distance < infinity) mp_grid_path(follow_grid, follow_path, x, y, goal_x, goal_y, false);
				follow_point = 1;
			}

			if (follow_point < path_get_number(follow_path)) {
				var target_x = path_get_point_x(follow_path, follow_point);
				var target_y = path_get_point_y(follow_path, follow_point);
				var target_angle = point_direction(x, y, target_x, target_y);
				// Nejkratší úhlová cesta přes 0/360 stupňů; maximálně 6 stupňů za běžný Step.
				var angle_delta = ((target_angle - RotationAngle + 540) mod 360) - 180;
				RotationAngle = (RotationAngle + clamp(angle_delta, -6 * global.time_step, 6 * global.time_step) + 360) mod 360;
				image_angle = RotationAngle;
				var move_distance = min(follow_speed * global.time_step, point_distance(x, y, target_x, target_y));
				var move_steps = max(1, ceil(move_distance));
				var move_x = lengthdir_x(move_distance / move_steps, target_angle);
				var move_y = lengthdir_y(move_distance / move_steps, target_angle);
				repeat (move_steps) {
					if (place_meeting(x + move_x, y + move_y, oParentTile)) break;
					x += move_x;
					y += move_y;
					moved = true;
				}
				if (point_distance(x, y, target_x, target_y) < 0.1) follow_point++;
			}
		} else {
			// Po novém rozběhnutí nebudeme pokračovat po staré cestě.
			if (follow_path != -1) path_clear_points(follow_path);
			follow_repath_at = 0;
		}
	}
} else {
	if (follow_path != -1) path_clear_points(follow_path);
	follow_repath_at = 0;
}

Legs.image_speed = moved ? (Legs.spd * global.time_step) : 0;

var has_rescue_authority = !IS_NET
	|| (instance_exists(oNetworkManager) && oNetworkManager.is_server);

if (rescuing && !rescue_completed && has_rescue_authority) {
	var hostage_areas = global.MapProperties[# global.MapID, MAP_STAT.HostageAreas];
	var area_keys = ds_map_keys_to_array(hostage_areas);
	var bbox_inset_x = (bbox_right - bbox_left) * .25;
	var bbox_inset_y = (bbox_bottom - bbox_top) * .25;
	var rescue_left = bbox_left + bbox_inset_x;
	var rescue_right = bbox_right - bbox_inset_x;
	var rescue_top = bbox_top + bbox_inset_y;
	var rescue_bottom = bbox_bottom - bbox_inset_y;

	for (var area_index = 0; area_index < array_length(area_keys); area_index++) {
		var area = hostage_areas[? area_keys[area_index]];
		var touches_area = rescue_right >= area[0]
			&& rescue_left <= area[2]
			&& rescue_bottom >= area[1]
			&& rescue_top <= area[3];

		if (touches_area) {
			rescue_completed = true;
			if (IS_NET) server_send_interest_hostages();

			if (instance_exists(oGameController)) {
				oGameController.hostage_rescued = true;
			}

			global.bomb_planted = false;
			global.bomb_timer = 0;
			global.bomb_planter_pid = -1;
			with (oBomb) instance_destroy();

			if (instance_exists(oDraw)) {
				oDraw.bomb_detonation_pending = false;
				oDraw.round_end_timer = -1;
			}

			var round_result = instance_exists(global.local_player)
				&& global.local_player.stats.Team == TEAM.POLICE
				? "Win"
				: "Loss";
			round_end(round_result, TEAM.POLICE);
			break;
		}
	}
}
