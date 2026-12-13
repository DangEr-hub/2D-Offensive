/// @description Insert description here
// You can write your code in this editor

var previous_tank_x = x;
var previous_tank_y = y;
// Kulisa nema pohyb, cileni, strelbu ani prejizdeni postav.
if (tile_only) exit;

// Klient pouze plynule vykresluje stav serveru, sam tank neridi.
if (IS_NET && !oNetworkManager.is_server) {
    if (network_last_sequence >= 0) {
        var interpolation = 1 - exp(-delta_time / 1000000 * 20);
        // Vrak zustane presne na posledni serverove pozici a uhlu.
        if (instance_exists(top_part) && top_part.stats.Health_points <= 0) {
            interpolation = 1;
            velocity = 0;
        }
        if (point_distance(x, y, network_target_x, network_target_y) > 256) {
            x = network_target_x;
            y = network_target_y;
        }
        x = lerp(x, network_target_x, interpolation);
        y = lerp(y, network_target_y, interpolation);
        image_angle += angle_difference(network_target_angle, image_angle) * interpolation;
        RotationAngle = image_angle;
        if (instance_exists(top_part)) {
            top_part.x = x;
            top_part.y = y;
            top_part.RotationAngle += angle_difference(network_target_rotation, top_part.RotationAngle) * interpolation;
            top_part.RotationAngle = (top_part.RotationAngle + 360) mod 360;
            top_part.image_angle = top_part.RotationAngle;
        }
    }
    create_movement_dust(x - previous_tank_x, y - previous_tank_y);
    exit;
}
// Znicena vez zastavi i podvozek; zbytek tanku zustava prekazkou.
if (instance_exists(top_part) && top_part.stats.Health_points <= 0) {
    velocity = 0;
    canshoot = false;
    ChasingObject = noone;
    exit;
}
if (IS_NET && oNetworkManager.round_resolved) exit;


var px_threshold = 96;
// Jak daleko od pocatecni pozice muze dojet STRED tanku (predek je o 96 px dal).
var distance_from_start = max(0, move_length / 2 - px_threshold);

// Cil lezi od pocatecni pozice ve smeru aktualni jizdy.
// Po otoceni dir o 180 stupnu budou tyto souradnice ukazovat na opacny konec.
var end_x = start_pos[0] + lengthdir_x(distance_from_start, dir);
var end_y = start_pos[1] + lengthdir_y(distance_from_start, dir);
var distance_to_end = point_distance(x, y, end_x, end_y);

if (distance_from_start == 0) {
    // Trasa je prilis kratka, aby se na ni tank vesel.
    velocity = 0;
} else if (distance_to_end <= 0.001) {
    // Jsme na konci: otocime smer a dalsi krok se rozjedeme zpatky.
	x = end_x;
	y = end_y;
    dir = (dir + 180) mod 360;
    velocity = 0;
} else {
    velocity = min(velocity + rel_velocity, max_velocity);
    // Pojedeme nejvyse tak daleko, kolik zbyva do cile. Nikdy ho neprejedeme.
    var travel = min(velocity, distance_to_end);
    x += lengthdir_x(travel, dir);
    y += lengthdir_y(travel, dir);
}
//RotationAngle = (dir + 90) mod 360;
//image_angle = RotationAngle;
create_movement_dust(x - previous_tank_x, y - previous_tank_y);

// Prejeti vyhodnocuje pouze pohybujici se podvozek, nikoliv dlouha hlaven veze.
if (velocity > 0) {
    var hit_list = ds_list_create();
    var hit_count = collision_rectangle_list(bbox_left, bbox_top, bbox_right, bbox_bottom,
        oParentLivingObject, false, true, hit_list, false);
    stats.Starting_x = x;
    stats.Starting_y = y;
    for (var hit_index = 0; hit_index < hit_count; hit_index++) {
        var victim = hit_list[| hit_index];
        if (!instance_exists(victim) || (victim.object_index != oPlayer && victim.object_index != oBot)) continue;
        if (victim.stats.Health_points <= 0 || victim.stats.Team == TEAM.NONE) continue;
        if (collision_point(victim.x, victim.y, id, true, false) == noone) continue;
        hit_living_object(victim, HITBOX.BodyNoWeapon, id, ITEM.None, ITEM.None, ITEM.None, victim.x, victim.y);
    }
    ds_list_destroy(hit_list);

}

if(shoot_timer > -1){
	shoot_timer --;
}

if(shoot_timer == 0){
	canshoot = true;	
}

if (instance_exists(top_part)) {
    top_part.x = x;
    top_part.y = y;
    if (Team == TEAM.NONE) ChasingObject = noone;

    // V multiplayeru vybira cil server; staticky tank bez veze cil nepotrebuje.
    if ((!IS_NET || oNetworkManager.is_server) && Team != TEAM.NONE) {
        ChasingObject = noone;
        var obstacles = ds_list_create(); // Jeden seznam pouzijeme pro vsechny kandidaty.
        var target_types = [oPlayer, oBot]; // Hraci maji vzdy prednost pred boty.
        for (var target_type = 0; target_type < 2; target_type++) {
            var nearest_distance = range;
            for (var target_index = 0; target_index < instance_number(target_types[target_type]); target_index++) {
                var target = instance_find(target_types[target_type], target_index);
                if (!instance_exists(target) || target.stats.Health_points <= 0
                || target.stats.Team == TEAM.NONE || target.stats.Team == Team) continue;

                var target_distance = point_distance(x, y, target.x, target.y);
                if (target_distance <= nearest_distance) {
                    // Skryty hrac nesmi blokovat vyber dostupneho hrace nebo bota.
                    ds_list_clear(obstacles);
                    var obstacle_count = collision_line_list(x, y, target.x, target.y,
                        oParentTile, true, false, obstacles, false);
                    var target_blocked = false;
                    for (var obstacle_index = 0; obstacle_index < obstacle_count; obstacle_index++) {
                        var obstacle = obstacles[| obstacle_index];
                        if (obstacle == id || obstacle == top_part) continue;
                        target_blocked = true;
                        break;
                    }
                    if (target_blocked) continue;
                    nearest_distance = target_distance;
                    ChasingObject = target;
                }
            }
            if (instance_exists(ChasingObject)) break;
        }
        ds_list_destroy(obstacles);
        // Bez dostupneho cile zustane ChasingObject = noone, vez drzi posledni uhel.

        if (instance_exists(ChasingObject)) {
            // Sprit veze miri pri nulovem otoceni dolu, proto pridavame 90 stupnu.
            var target_angle = point_direction(x, y, ChasingObject.x, ChasingObject.y) + 90;
            // Rozdil uhlu zajisti plynuly prechod i pres 0/360 a otoceni o 180 stupnu.
             top_part.RotationAngle += angle_difference(target_angle,  top_part.RotationAngle) * clamp(rotation_speed * global.time_step, 0, 1);
             top_part.RotationAngle = (top_part.RotationAngle + 360) mod 360;
			
			 
             // Vez musi mirit na cil s toleranci 10 stupnu, i pres prechod 0/360.
             var aimed_at_target = abs(angle_difference(target_angle, top_part.RotationAngle)) <= 10;
             // Volny vyhled uz byl overen pri vyberu cile v tomto stepu.
			 if(canshoot && aimed_at_target){
                 var muzzle_angle = top_part.RotationAngle - 90;
                 var muzzle_x = top_part.x + lengthdir_x(shot_range, muzzle_angle);
                 var muzzle_y = top_part.y + lengthdir_y(shot_range, muzzle_angle);
				 var shot_x = random_range(ChasingObject.x - inaccuracy, ChasingObject.x + inaccuracy);
				var  shot_y = random_range(ChasingObject.y - inaccuracy, ChasingObject.y + inaccuracy);
				create_bullet_tracer(
					[muzzle_x, muzzle_y],
					[shot_x,shot_y],
					1,
					[
						stats.Item_id, 
						point_direction(muzzle_x, muzzle_y, shot_x, shot_y),
						25,
						global.ItemIndex[# stats.Item_id, ITEMSTATS.Range] * 2
					],
					id,
					global.ItemIndex[# stats.Item_id, ITEMSTATS.Damage],
					object_index,
					[stats.Owner_name, true],
					-1,
					[id.x, id.y],
                    false // Server odesle strelu existujicim PROJECTILE_SPAWN paketem.
				);	 
				canshoot = false;
				shoot_timer = shoot_time;
			 }
			 
        }
    }
}







