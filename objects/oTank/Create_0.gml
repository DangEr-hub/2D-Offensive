/// @description Insert description here
// You can write your code in this editor
event_inherited();


player_control = false;
tile_only = false;
shot_x = 0;
shot_y = 0;
Team = TEAM.NONE;
ChasingObject = noone;
next_shot_intel_time = 0;
shot_range = 140;
range = 768;
RotationAngle = 0;
rotation_speed = 0.01;
start_pos = [x, y];
start_angle = image_angle;
network_last_sequence = -1;
network_target_x = x;
network_target_y = y;
network_target_angle = image_angle;
network_target_rotation = RotationAngle;
network_sent_state = undefined;
network_sync_at = 0;
velocity = 0;
rel_velocity = 0.1;
move_length = 512;
max_velocity = 3;
top_part = -1;
dir = 0;
shoot_timer = -1;
canshoot = true;
shoot_time = irandom_range(game_get_speed(gamespeed_fps) * 3, game_get_speed(gamespeed_fps) * 5);
Type = MATERIAL.METAL;
stats = {Damage: global.ItemIndex[# ITEM.Javelin, ITEMSTATS.Damage], Item_id: ITEM.Javelin, Object: noone, Owner_id: -1,
    Owner_name: "Tank", Object_index: oTank, Starting_x: x, Starting_y: y, Penetration_damage: 0};
alarm[0] = 1;
inaccuracy = 64;
main_dir = 135;

dust_distance = 0;
create_movement_dust = function(move_x, move_y) {
    var moved_distance = point_distance(0, 0, move_x, move_y);
    if (!global.DrawParticles || moved_distance < .05 || moved_distance > 32
    || (IS_NET && oNetworkManager.round_resolved)) return;
    if (!instance_exists(oDraw)) return;
    if (x < oDraw.ViewX - sprite_width || x > oDraw.ViewX + oDraw.ViewW + sprite_width
    || y < oDraw.ViewY - sprite_height || y > oDraw.ViewY + oDraw.ViewH + sprite_height) return;
    if (position_meeting(x, y, oWater)) return;

    // Prach davkujeme podle ujete vzdalenosti, stejne na hostu i pri interpolaci klienta.
    dust_distance += moved_distance;
    if (dust_distance < 12) return;
    dust_distance = dust_distance mod 12;

    var move_angle = point_direction(0, 0, move_x, move_y);
    var rear_distance = max(abs(lengthdir_x(sprite_width * .5, move_angle)), abs(lengthdir_y(sprite_height * .5, move_angle)));
    var rear_x = x + lengthdir_x(rear_distance, move_angle + 180);
    var rear_y = y + lengthdir_y(rear_distance, move_angle + 180);
    for (var track_side = -1; track_side <= 1; track_side += 2) {
        var track_offset = min(sprite_width, sprite_height) * .32 * track_side;
        var dust_x = rear_x + lengthdir_x(track_offset, move_angle + 90) + random_range(-5, 5);
        var dust_y = rear_y + lengthdir_y(track_offset, move_angle + 90) + random_range(-5, 5);
        particle_create(irandom_range(1, 2), .9, random(360), spr_MovementParticle,
            random_range(.5, 1.5), random_range(-35, 35), move_angle + 180, 1,
            false, false, 0, [dust_x, dust_y], .65, .6 * game_get_speed(gamespeed_fps), c_white, random_range(.75, 1.3));
    }
    if (random(1) < .15) {
        var fog = create_fog(rear_x, rear_y, random_range(16, 26), move_angle + 180,
            .2, .2, 2, .12, 1, game_get_speed(gamespeed_fps));
        if (instance_exists(fog)) fog.depth = depth + 1;
    }
};













