/* Begin Step oBulletTracer */
// Tankove strely na klientovi jsou pouze vizualni, zaniknou paketem exploze.
if (IS_NET && !oNetworkManager.is_server && image_index == 1 && stats.Owner_id == 65535) exit;
xx = stats.Starting_x; 
yy = stats.Starting_y; 
if(impact_ex != -1 && impact_ey != -1){ xx = impact_ex; yy = impact_ey; } 


var ignored_instances = [];
if (instance_exists(stats.Object) && stats.Object.object_index == oTank) {
    array_push(ignored_instances, stats.Object);
    if (instance_exists(stats.Object.top_part)) array_push(ignored_instances, stats.Object.top_part);
}
var wall_collision = process_bullet_collision(xx, yy, x, y, stats.Shot_x, stats.Shot_y, oParentTile, false, ignored_instances);
if(wall_collision != noone
&& shot_hits_machine_gun_operator(wall_collision.inst_id, xx, yy, stats.Shot_x, stats.Shot_y)){
	wall_collision = noone;
}
if(wall_collision != noone && wall_collision.inst_id.hideable){
	hideable_col = true;
}

// Pokud je zeď příliš tenká, je potřeba to řešit přes pozici a ne přes kolizi
if(wall_collision == noone && instance_exists(stats.Object)){
	var col = noone;
    if (array_length(ignored_instances) > 0) {
        var cover_hit = find_collision_point(stats.Object_x, stats.Object_y, stats.Shot_x, stats.Shot_y, oParentTile, ignored_instances);
        if (array_length(cover_hit) > 0) col = cover_hit[2];
    } else col = collision_line(stats.Object_x, stats.Object_y, stats.Shot_x, stats.Shot_y, oParentTile, true, false);
	var hits_machine_gun_operator = col != noone
		&& shot_hits_machine_gun_operator(col, stats.Object_x, stats.Object_y, stats.Shot_x, stats.Shot_y);
	// Tank zapocitame az pri skutecnem dopadu, ne predem pri hledani krytu.
	if(col != noone && col.object_index != oBarrel && col.object_index != oTank && col.object_index != oTankTop
    && !hits_machine_gun_operator && stats.Item_id != ITEM.basic_machine_gun){
		if(col.hideable){
			var hideable_collision = find_collision_point(
				stats.Object_x,
				stats.Object_y,
				stats.Shot_x,
				stats.Shot_y,
				col
			);
			if(array_length(hideable_collision) > 0){
				var distance_to_cover = point_distance(
					stats.Object_x,
					stats.Object_y,
					hideable_collision[0],
					hideable_collision[1]
				);
				var tracer_distance = point_distance(stats.Object_x, stats.Object_y, x, y);
				if(tracer_distance >= distance_to_cover){
					hideable_col = true;
				}
			}
		}

		var glass_modifier = 1;
		if(col.transparent){
			glass_modifier = 50;
		}		
		stats.Penetration_damage += PENETRATION_VALUE / global.ItemIndex[#stats.Item_id, ITEMSTATS.PenetrationPower] / glass_modifier;
	}
}

var bullet_damage = 0;
if(wall_collision != noone){
	bullet_damage = stats.Damage * global.ItemIndex[#stats.Item_id, ITEMSTATS.damage_drop](point_distance(stats.Starting_x, stats.Starting_y, wall_collision.xx, wall_collision.yy));
	var tank_target = noone;
    if (wall_collision.inst_id.object_index == oTank && instance_exists(wall_collision.inst_id.top_part)) tank_target = wall_collision.inst_id.top_part;
    else if (wall_collision.inst_id.object_index == oTankTop) tank_target = wall_collision.inst_id;
	// Barel posuzujeme podle průraznosti před tímto nárazem, ne po něm.
	var penetration_before_impact = stats.Penetration_damage;
	if(impact_flag == true && !instance_exists(tank_target)){
		var glass_modifier = 1;
		if(wall_collision.inst_id.transparent){
			glass_modifier = 50;
		}		
		stats.Penetration_damage += PENETRATION_VALUE / global.ItemIndex[#stats.Item_id, ITEMSTATS.PenetrationPower] / glass_modifier;
	}
	
		
	if(!is_undefined(HitList) && ds_exists(HitList, ds_type_list) && ds_list_find_index(HitList, wall_collision.inst_id) == -1){
		impact_sx = wall_collision.xx + lengthdir_x(10, image_angle);
		impact_sy = wall_collision.yy + lengthdir_y(10, image_angle);
		impact_flag = true;
		impact_wall = wall_collision.inst_id;

        // Podvozek i vez sdileji zivoty veze; jedna strela ubere HP pouze jednou.
        if (instance_exists(tank_target) && ds_list_find_index(HitList, tank_target) == -1) {
            var own_tank = instance_exists(stats.Object) && stats.Object.object_index == oTank
                && stats.Object.top_part == tank_target;
            if (!own_tank && (!IS_NET || oNetworkManager.is_server)) {
                // Jen predchozi prekazky snizuji tento zasah. Vlastni pancir tanku az dalsi cil.
                var tank_damage = bullet_damage * global.ItemIndex[# stats.Item_id, ITEMSTATS.PenetrationPower]
                    / (penetration_before_impact + 1) * 0.25;
                if (tank_damage > 0 && tank_target.stats.Health_points > 0) tank_target.HPTimer = game_get_speed(gamespeed_fps) * .5;
                var previous_hp = tank_target.stats.Health_points;
                record_other_damage(tank_target, tank_damage, stats.Owner_id, stats.Object);
                tank_target.stats.Health_points = max(0, previous_hp - max(0, tank_damage));
                if (previous_hp > 0 && tank_target.stats.Health_points <= 0) record_other_kill(tank_target, stats.Owner_id, stats.Object);
            }
            // Pruchod tankem zapocteme hned, aby byl oslabeny i cil tesne za nim.
            stats.Penetration_damage += PENETRATION_VALUE / global.ItemIndex[# stats.Item_id, ITEMSTATS.PenetrationPower];
            if (tank_target != impact_wall) ds_list_add(HitList, tank_target);
        }
		
		#region Variables
		var wall_sound = snd_BulletConcrete;
		var WallParticles = clamp(round(bullet_damage / 5), 2, 24);
		if(image_index == 2){
			WallParticles = 1;	
		}
		var wall_color = get_wall_impact_color(wall_collision.inst_id,
			wall_collision.xx + lengthdir_x(2, direction),
			wall_collision.yy + lengthdir_y(2, direction));
		if(wall_collision.inst_id.Type == MATERIAL.METAL){
			wall_sound = snd_BulletMetal;
		}else if(wall_collision.inst_id.Type == MATERIAL.WOOD){
			wall_sound = snd_BulletWood;	
		}else if(wall_collision.inst_id.Type == MATERIAL.GLASS){
			wall_sound = snd_BulletGlass;	
		}
		#endregion
	
		if(image_index == 0 || image_index == 2 || image_index == 3){
		
			#region Bullet and shrapnel hits wall
		
				
			play_impact_sound(wall_collision.xx, wall_collision.yy, wall_sound, stats.Object, wall_collision.inst_id);
				
			#region Barrel
			if(wall_collision.inst_id.object_index == oBarrel){
				if(penetration_before_impact <= 0 && (!IS_NET || oNetworkManager.is_server)){
					wall_collision.inst_id.stats.Owner_name = stats.Owner_name;
					wall_collision.inst_id.stats.Object_index = stats.Object_index;
					wall_collision.inst_id.stats.Object = stats.Object;
					wall_collision.inst_id.stats.Owner_id = stats.Owner_id;
					wall_collision.inst_id.stats.Health_points -= bullet_damage/10;
				}
			}
			#endregion
				
			#region Glass
			if(wall_collision.inst_id.object_index == oGlass && wall_collision.inst_id.image_index != 1
			&& (!IS_NET || oNetworkManager.is_server)){
				wall_collision.inst_id.stats.Health_points -= bullet_damage / (stats.Penetration_damage + 1);
			}
			#endregion
			
			#region Particles
			if(instance_exists(oParticleSystem)){
				var spark_number = round(global.ItemIndex[#stats.Item_id, ITEMSTATS.Damage]/5);
				if(image_index == 2){
					spark_number = 1;	
				}
				if (instance_exists(tank_target)) spark_number = clamp(spark_number * 3, 8, 32);
				part_particles_create(global.ParticleSystem, wall_collision.xx, wall_collision.yy, oParticleSystem.Spark, spark_number);
				var posX = x;
				var posY = y;
				var partSystem = global.ParticleSystem;
				var partType = oParticleSystem.headshot_particle;

				for (var i = 0; i < spark_number; i++) {
					var randomDirection = random_range(direction - 180 - 90, direction - 180 + 90);
					part_type_direction(partType, randomDirection, randomDirection, 0, 0);
					part_type_orientation(partType, randomDirection, randomDirection, 0, 0, false);
					part_particles_create_colour(partSystem, posX, posY, partType, c_gray, 1);
				}
			}
			create_wall_debris(WallParticles, wall_collision.xx, wall_collision.yy, wall_color, direction - 180, false);
			create_wall_debris(round(WallParticles / 2), wall_collision.xx, wall_collision.yy, wall_color, direction - 180, true);
			particle_create(
				WallParticles, 
				.8, 
				random(360), 
				spr_MovementParticle, 
				WallParticles, 
				random_range(-90, 90),
				random(360),
				1,
				choose(true, false),
				false,
				0,
				[wall_collision.xx, wall_collision.yy]
			);
			#endregion
			
			#endregion
		
		}else if(image_index == 1){
		
			#region Rocket hits wall
			create_wall_debris(WallParticles, wall_collision.xx, wall_collision.yy, wall_color, direction - 180, false);
			create_wall_debris(round(WallParticles / 2), wall_collision.xx, wall_collision.yy, wall_color, direction - 180, true);
			explosion_create(
				10, 
				[x, y],
				global.ItemIndex[#stats.Item_id, ITEMSTATS.Damage], 
				false, 
				stats.Object, 
				stats.Item_id,
				2,
				128
			);	
		
			if(instance_exists(oParticleSystem)){
				var rocket_sparks = round(global.ItemIndex[#stats.Item_id, ITEMSTATS.Damage]/5);
                if (instance_exists(tank_target)) rocket_sparks = clamp(rocket_sparks * 3, 8, 32);
				part_particles_create(global.ParticleSystem, x, y, oParticleSystem.Spark, rocket_sparks);
			}
		
		play_impact_sound(x, y, wall_sound, stats.Object, wall_collision.inst_id);
		
			instance_destroy(self);
			exit;
			#endregion
		
		}
		ds_list_add(HitList, wall_collision.inst_id);
	}
}

if!(instance_exists(impact_wall)){
	exit;	
}

if(impact_wall.object_index == oMachineGun){
	exit;
}

var shot_inside_wall = position_meeting(stats.Shot_x, stats.Shot_y, impact_wall);
if(!place_meeting(x, y, impact_wall) || shot_inside_wall){
    if(impact_flag == true){
		
		if(shot_inside_wall){
		    impact_ex = stats.Shot_x;
		    impact_ey = stats.Shot_y;
		}else{
		    impact_ex = x + lengthdir_x(20, image_angle);
		    impact_ey = y + lengthdir_y(20, image_angle);
		}
		impact_flag = false;

        var base_col = c_black;
        var width = 2;
        var num_s = 5;
        var jitter = 2;

        switch(impact_wall.Type){
            case MATERIAL.WOOD:
                width = random_range(2, 4);
                num_s = 25;
                jitter = 10 * (1 + bullet_damage/25);
            break;

            case MATERIAL.METAL:
                width = random_range(1, 2);
                num_s = 10;
                jitter = 1 * (1 + bullet_damage/25);
            break;
			
            case MATERIAL.GLASS:
                width = random_range(1, 3);
                num_s = 30;
                jitter = 2;
                break;


            case MATERIAL.CONCRETE:
            default:
                width = random_range(1, 3);
                num_s = 20;
                jitter = 3 * (1 + bullet_damage/25);
            break;
        }
		
		var impact_col = get_wall_impact_color(impact_wall, impact_sx, impact_sy);
		var impact_damage = stats.Damage * global.ItemIndex[#stats.Item_id, ITEMSTATS.damage_drop](
			point_distance(stats.Starting_x, stats.Starting_y, impact_sx, impact_sy)) / (stats.Penetration_damage + 1);
		create_impact_line_particles(impact_sx, impact_sy, impact_col,
			impact_damage, direction - 180);


        // ===== GENEROVÁNÍ OFFSETŮ PRO SEGMENTY =====
		width *= min((1 + bullet_damage/100), 1.5);
        var offsets = array_create(num_s + 1);

        offsets[0] = 0;
        offsets[num_s] = 0;

        for(var s = 1; s < num_s; s++){
            offsets[s] = random_range(-jitter, jitter);
        }

        // ===== ULOŽENÍ IMPACT LINE =====
		if(ds_list_size(impact_wall.impact_lines) < impact_wall.max_lines){
	        ds_list_add(
	            impact_wall.impact_lines,
	            [
	                impact_sx,
	                impact_sy,
	                impact_ex,
	                impact_ey,
	                global.clear_particles_timer,
	                impact_col,
	                width,
	                offsets
	            ]
	        );
		}
    }
}
