/// @func   collision_triangle(x1, y1, x2, y2, x3, y3, object)
///
/// @desc   Returns an object instance id that collides with a given triangle.
///         If there is no collision, keyword noone is returned.
///
///         IMPORTANT: Initialize with collision_triangle_init() before first use.
///
/// @param  {real}      x1          x-coordinate of 1st point of triangle
/// @param  {real}      y1          y-coordinate of 1st point of triangle
/// @param  {real}      x2          x-coordinate of 2nd point of triangle
/// @param  {real}      y2          y-coordinate of 2nd point of triangle
/// @param  {real}      x3          x-coordinate of 3rd point of triangle
/// @param  {real}      y3          y-coordinate of 3rd point of triangle
/// @param  {object}    object      object or instance to check, or all
///
/// @return {instance}  object instance id
///
/// GMLscripts.com/license
function collision_triangle(x1, y1, x2, y2, x3, y3, object){
    // Bounding box check (early out)
    var xmin = min(x1, x2, x3);
    var xmax = max(x1, x2, x3);
    var ymin = min(y1, y2, y3);
    var ymax = max(y1, y2, y3);
    var inst = collision_rectangle(xmin, ymin, xmax, ymax, object, false, false);
    if (inst == noone) return noone;

    // Triangle perimeter check (early out)
    inst = collision_line(x1, y1, x2, y2, object, true, false);
    if (inst != noone) return inst;
    inst = collision_line(x1, y1, x3, y3, object, true, false);
    if (inst != noone) return inst;
    inst = collision_line(x2, y2, x3, y3, object, true, false);
    if (inst != noone) return inst;

    // Find long side, make it (x1,y2) to (x2,y2)
    var d12 = point_distance(x1, y1, x2, y2);
    var d13 = point_distance(x1, y1, x3, y3);
    var d23 = point_distance(x2, y2, x3, y3);
    var t;
    switch (max(d12, d13, d23)) {
        case d13:
            t = x2; x2 = x3; x3 = t;
            t = y2; y2 = y3; y3 = t;
            d12 = d13;
            break;
        case d23:
            t = x1; x1 = x3; x3 = t;
            t = y1; y1 = y3; y3 = t;
            d12 = d23;
            break;
    }

    // From (x3,y3), find nearest point on long side (x4,y4).
    var x4, y4;
    if (d12 == 0) {
        x4 = x1;
        y4 = y1;
    }else{
        var dx = x2 - x1;
        var dy = y2 - y1;
        var px = x3 - x1;
        var py = y3 - y1;
        t = (px * dx + py * dy) / (d12 * d12);
        x4 = x1 + t * dx;
        y4 = y1 + t * dy;
    }

    // A line constructed from (x3,y3) to (x4,y4) divides
    // the original triangle into two right triangles.
    // Fit the collision mask into these triangles.
    var d14 = point_distance(x1, y1, x4, y4);
    var d24 = d12 - d14;
    var side = sign((x2 - x1) * (y3 - y1) - (y2 - y1) * (x3 - x1));
    with (oCollisionTriangle) {
        image_angle  = point_direction(x1, y1, x2, y2);
        image_xscale = d14 / size;
        image_yscale = side * point_distance(x3, y3, x4, y4) / size;
        inst = instance_place(x4, y4, object);
        if (inst != noone) return inst;
        image_xscale = -d24 / size;
        inst = instance_place(x4, y4, object);
        if (inst != noone) return inst;
    }
    return noone;
}

/// @func   collision_triangle_init(size)
///
/// @desc   Required to initialize collision_triangle() before first use.
///         Creates an instance of stub object __objCollisionTriangle and
///         prepares it for use including the creation of triangle collision
///         mask of the given size. A larger size can improves accuracy at
///         the expense of memory usage. The default size of 256 pixels is
///         probably sufficient for most purposes.
///
///         This function only needs to be called once and the collision
///         triangle instance persists between rooms. If it is called again,
///         any previous triangle collision instance will be destroyed along
///         with its collision mask sprite, and a new instance and collision
///         mask sprite will be created using the new size.
///
///         IMPORTANT: An object called __objCollisionTriangle must exist
///         in your project before use. It should be a blank stub and does
///         not require any additional settings or inclusion in any room.
///
/// @param  {real}      size        size of mask in pixels (default 256)
///
/// @return {bool}      true on success, false otherwise.
///
/// GMLscripts.com/license

function collision_triangle_init(size=256)
{
    with (oCollisionTriangle) {
        if (sprite_exists(mask_index)) sprite_delete(mask_index);
        instance_destroy();
    }
    var color = draw_get_color();
    var surface = surface_create(size, size);
    if (!surface_exists(surface)) return false;
    surface_set_target(surface);
    draw_clear_alpha(c_black, 0);
    draw_set_color(c_white);
    draw_triangle(size, size, size, -1, -1, -1, false);
    surface_reset_target();
    var sprite = sprite_create_from_surface(surface, 0, 0, size, size, true, false, size, 0);
    surface_free(surface);
    draw_set_color(color);
    if (!sprite_exists(sprite)) return false;
    sprite_collision_mask(sprite, false, 2, 0, 0, size, size, bboxkind_precise, 0);
    with (instance_create_depth(0, 0, 0, oCollisionTriangle)) {
        self.persistent = true;
        self.visible = false;
        self.mask_index = sprite;
        self.size = size;
    }
    return true;
}

/// Vola se v kontextu pozorovaneho objektu. Uhel je polovina celeho FOV.
/// Dosah neni omezen; zdi a kour kontroluje volajici kod samostatne.
function object_in_fov(observer, half_angle = global.fov) {
	if (!instance_exists(observer)) return false;
	var target_angle = point_direction(observer.x, observer.y, x, y);
	return abs(angle_difference(target_angle, observer.RotationAngle)) <= half_angle;
}

// Respektuje strechy odkryte lokalnim hracem, vcetne prekryvajicich se strech.
function position_under_visible_roof(pos_x, pos_y) {
	for (var roof_index = 0; roof_index < instance_number(oRoof); roof_index++) {
		var roof = instance_find(oRoof, roof_index);
		if (roof.visible && roof.image_alpha > 0 && position_meeting(pos_x, pos_y, roof)) return true;
	}
	return false;
}

function get_weapon_muzzle_distance(weapon_sprite, weapon_frame) {
	if(weapon_frame == 0) return 0;
	var uvs = sprite_get_uvs(weapon_sprite, weapon_frame);
	return max(0, uvs[4] + round(uvs[6] * sprite_get_width(weapon_sprite)) - sprite_get_xoffset(weapon_sprite));
}

function get_weapon_price_weight(item_id, equipment_level) {
	// Prvni kolo: pouze pistole a pripadne MAC11, zadna jina primarni zbran.
	if (equipment_level == EQUIPMENT_LEVEL.FIRST
	&& global.ItemIndex[# item_id, ITEMSTATS.WeaponType] == WEAPON_TYPE.PRIMARY
	&& item_id != ITEM.MAC11) return 0;
    var price = global.ItemIndex[# item_id, ITEMSTATS.Cost];
    if (price <= 0) { return 0; }

	/// target_price+-price_range = price for weapon
    var target_price = 0; var price_range = 0;

	if(global.ItemIndex[# item_id, ITEMSTATS.WeaponType] == WEAPON_TYPE.SECONDARY){
		switch(equipment_level){
			case EQUIPMENT_LEVEL.FIRST: target_price = 35; price_range = 40; break;
			case EQUIPMENT_LEVEL.LOW:   target_price = 55; price_range = 40; break;
			case EQUIPMENT_LEVEL.MED:   target_price = 75; price_range = 30; break;
			case EQUIPMENT_LEVEL.HIGH:  target_price = 95; price_range = 25; break;
		}
	}else{
		switch(equipment_level){
			case EQUIPMENT_LEVEL.FIRST: target_price = 50;  price_range = 60;  break;
			case EQUIPMENT_LEVEL.LOW:   target_price = 130; price_range = 70;  break;
			case EQUIPMENT_LEVEL.MED:   target_price = 230; price_range = 80;  break;
			case EQUIPMENT_LEVEL.HIGH:  target_price = 270; price_range = 100; break;
		}
	}

    var price_difference = abs(price - target_price);
    if (price_difference > price_range) { return 0;    }
    return max(1, price_range - price_difference);
}

function choose_weighted_weapon(equipment_level, weapon_type) {
    var weapons = [];
    var weights = [];
    var total_weight = 0;

    for (var item_id = 1; item_id < ITEM.Total; item_id++) {
        if (global.ItemIndex[# item_id, ITEMSTATS.Type] != "Weapon" || global.ItemIndex[# item_id, ITEMSTATS.WeaponType] != weapon_type) {
            continue;
        }
        var weight = get_weapon_price_weight(item_id, equipment_level);

        if (weight > 0) {
            array_push(weapons, item_id);
            array_push(weights, weight);
            total_weight += weight;
        }
    }

    if (total_weight <= 0) {  return ITEM.None;   }

    var roll = random(total_weight);
    for (var i = 0; i < array_length(weapons); i++) {
        roll -= weights[i];
        if (roll <= 0) {
            return weapons[i];
        }
    }
    return ITEM.None;
}


function apply_prone_texture(){
	/* player function */
	HeadHB.image_index = HITBOX.HeadProne;
	BodyHB.image_index = HITBOX.BodyProne;

	if(!Flashed){
		if!(ReloadTime >= global.ItemIndex[#wpn_id, ITEMSTATS.ReloadSpeed] * .75){
			anim_base = TEXTURES.prone;
			ArmHB.image_index = HITBOX.ArmProne;
		}else{
			anim_base = TEXTURES.reload_prone;
			ArmHB.image_index = HITBOX.ArmProneReloading;
		}
	}else{
		anim_base = TEXTURES.flashed_prone;
		ArmHB.image_index = HITBOX.ArmProneFlashed;
	}

	if(anim_base != prev_anim_base){
		image_index = anim_base;
		LegHB.image_index = HITBOX.LegProne;
		prev_anim_base = anim_base;
	}

	if(Moving){
		moving_timer--;
		if(moving_timer <= -1){
			image_index++;
			LegHB.image_index++;
			if(image_index >= anim_base + 2){
				image_index = anim_base;
				LegHB.image_index = HITBOX.LegProne;
			}
			moving_timer = 10;
		}
	}else{
		image_index = anim_base;
		LegHB.image_index = HITBOX.LegProne;
		moving_timer = -1;
	}
}

function apply_weapon_texture(tex_normal, body_hb, arm_hb){
	/* player and enemy function */
	HeadHB.image_index = HITBOX.Head;
	var flashed_check = false;
	var wpn = ITEM.None;
	if(object_index == oPlayer){
		wpn = wpn_id;
		flashed_check = !Flashed;
	}else { flashed_check = (FlashedTimer <= FlashedTime * .25); wpn = WeaponID[WeaponPositionID]; }
	
	if(flashed_check){
		if!(ReloadTime >= global.ItemIndex[# wpn, ITEMSTATS.ReloadSpeed] * .9){
			image_index = tex_normal;
			BodyHB.image_index = body_hb;
			ArmHB.image_index = arm_hb;
		}else{
			image_index = TEXTURES.reload;
			BodyHB.image_index = HITBOX.BodyThrowReload;
			ArmHB.image_index = HITBOX.ArmThrowReload;
		}
	}else{
		image_index = TEXTURES.flashed_weapon;
		ArmHB.image_index = HITBOX.ArmFlashedWeapon;
		HeadHB.image_index = HITBOX.HeadFlashed;
		BodyHB.image_index = HITBOX.BodyFlashedWeapon;
	}
}

function local_to_world(_lx, _ly, _ang = image_angle, obj = id){
    with(obj){
        var ox = (_lx - sprite_xoffset) * image_xscale;
        var oy = (_ly - sprite_yoffset) * image_yscale;

        var c = dcos(_ang);
        var s = dsin(_ang);

        // GML rotace (CW, Y dolů)
        return [
            x + ox * c + oy * s,
            y - ox * s + oy * c
        ];
    }
}

function get_wpn_type(item_id){
	var wpn_type = "Pistol";
	switch(global.ItemIndex[# item_id, ITEMSTATS.WeaponTypeClass]){
		case WEAPON_CLASS.ASSAULT_RIFLE: wpn_type = "Assault rifle"; break;
		case WEAPON_CLASS.SHOTGUN: wpn_type = "Shotgun"; break;
		case WEAPON_CLASS.SNIPER_RIFLE: wpn_type = "Sniper rifle"; break;
		case WEAPON_CLASS.MACHINE_GUN: wpn_type = "Machine gun"; break;
		case WEAPON_CLASS.SUBMACHINE_GUN: wpn_type = "Submachine gun"; break;
		case WEAPON_CLASS.KNIFE: wpn_type = "Knife"; break;
		case WEAPON_CLASS.MISSILE: wpn_type = "Missile"; break;
	}
	return wpn_type;
}


function array_min(arr) {
    var min_value = arr[0];
    for (var i = 1; i < array_length(arr); i++) {
        if (arr[i] < min_value) {
            min_value = arr[i];
        }
    }
    return min_value;
}

function throwing_grenade(){	
	if(object_index == oPlayer){
		if(is_local == true){
			return (EquippedGrenadeTimer > -1);
		}else{
			return network_throw_grenade;	
		}
	}	
	return (EquippedGrenadeTimer > -1);
}

function input_check(keycode, pressed = false, release = false){
    var is_mouse =
        keycode == mb_left ||
        keycode == mb_right ||
        keycode == mb_middle;
	var value = -1;

    if(is_mouse){
		value = mouse_check_button(keycode);
        if(pressed){
            value = instance_exists(oDraw) ? oDraw.mouse_pressed[keycode] : mouse_check_button_pressed(keycode);
        }
        if(release){
            value = mouse_check_button_released(keycode);
        }
    }else{
		value = keyboard_check(keycode);
        if(pressed){
            value = keyboard_check_pressed(keycode);
        }
        if(release){
            value = keyboard_check_released(keycode);
        }
    }
	return value;
}

function array_max(arr) {
    var max_value = arr[0];
    for (var i = 1; i < array_length(arr); i++) {
        if (arr[i] > max_value) {
            max_value = arr[i];
        }
    }
    return max_value;
}

function player_has_machine_gun(){
	return global.Inventory[# OtherSlot.Primary, INDEX.slot_id] == ITEM.basic_machine_gun;
}
	
function create_haze_effect(pos_x, pos_y, haze_timer, haze_follow_object, haze_type = "Circle", update_haze_pos = true, haze_width = 64, haze_height = 64){
	var haze = instance_create_layer(pos_x, pos_y, "OtherO", oHazeObject);	
	haze.stats.haze_type = haze_type;
	haze.stats.update_haze_pos = update_haze_pos;
	haze.stats.haze_width = haze_width;
	haze.stats.haze_height = haze_height;
	haze.stats.timer = haze_timer;
	haze.stats.follow_object = haze_follow_object;
}

function buy_item(ItemID){
	if (item_buy_locked(ItemID)) return;
	if (IS_NET && (oNetworkManager.round_resolved || oDraw.buy_time <= 0 || !instance_exists(global.local_player) || global.local_player.stats.Health_points <= 0)) return;
	if (ItemID == ITEM.Bomb && global.local_player.stats.Team != TEAM.TERRORIST) return;
	if(global.player_stats.Money >= global.ItemIndex[#ItemID, ITEMSTATS.Cost] && !is_inventory_full(ItemID) && (IS_NET || global.ItemIndex[#ItemID, ITEMSTATS.is_locked] == false)){
		if(IS_NET && instance_exists(oNetworkManager) && !oNetworkManager.is_server){
			if(oNetworkManager.pending_buy_item != ITEM.None) return;
			oNetworkManager.pending_buy_item = ItemID;
			oNetworkManager.next_buy_id = (oNetworkManager.next_buy_id + 1) mod 65536;
			oNetworkManager.pending_buy_id = oNetworkManager.next_buy_id;
			send_buy_request_client();
			return;
		}
		global.player_stats.Money -= global.ItemIndex[#ItemID, ITEMSTATS.Cost];
		if(IS_NET && instance_exists(oNetworkManager) && oNetworkManager.is_server){
			server_record_item_purchase(oNetworkManager.my_pid, ItemID);
			var host_stats = ds_map_find_value(oNetworkManager.player_stats, oNetworkManager.my_pid);
			if(!is_undefined(host_stats)) ds_map_set(host_stats, "Money", global.player_stats.Money);
			send_stats_broadcast();
		}
		if (!IS_NET && ItemID == ITEM.Bomb) oGameController.bomb_bought = true;
		grant_bought_item(ItemID);
	}
}

function grant_bought_item(ItemID){
	gain_item(
		ItemID,
		1,
		global.ItemIndex[#ItemID, ITEMSTATS.MaxAmmo],
		global.ItemIndex[#ItemID, ITEMSTATS.ClipAmmo],
		global.ItemIndex[#ItemID, ITEMSTATS.BaseDurability],
		global.ItemIndex[#ItemID, ITEMSTATS.preattached][$ "scope"] ?? ITEM.None,
		global.ItemIndex[#ItemID, ITEMSTATS.preattached][$ "barrel"] ?? ITEM.None,
		global.ItemIndex[#ItemID, ITEMSTATS.preattached][$ "grip"] ?? ITEM.None,
		global.ItemIndex[#ItemID, ITEMSTATS.preattached][$ "suppressor"] ?? ITEM.None,
		false
	);
}

function has_attachment(item_id, slot, object = global.local_player, which_slot = 0){
	if!(instance_exists(object)){
		return;
	}	
	var item = ITEM.None;
	if(object == global.local_player){
		item = global.Inventory[# global.local_player.WeaponID, slot];
	}else{
		if (which_slot < 0 || which_slot >= array_length(object.attachments)) return false;
		item = object.attachments[which_slot][slot];
	}
	
	with(object){
		return (item == item_id);	
	}
}

function create_bullet_tracer(pos, shot_pos, BulletImage, item_dir_spd_dist, BulletObject, BulletDamage, ObjectIndex, name_vis, BNE, BOPosition, remote = true, local_remote = [true, false], proj_own = [-1, -1], explosion = false){
	if (!remote && instance_exists(BulletObject) && BulletObject.object_index == oPlayer && BulletObject.steroids_timer > 0) {
		BulletDamage *= STEROIDS_MOD;
	}
	var bullet_tracer = instance_create_layer(pos[0], pos[1], "ItemsO", oBulletTracer);
	// Strelu odhaluje viditelny strelec; strepiny skutecny zdroj exploze (granat/mina), ne jeho vlastnik.
	var tracer_emitter = explosion ? id : BulletObject;
	bullet_tracer.Visible = instance_exists(tracer_emitter) && variable_instance_exists(tracer_emitter, "Visible") && tracer_emitter.Visible;
	var bullet_x = shot_pos[0];
	var bullet_y = shot_pos[1];
	
	if(remote == false){
		var random_x = 0;
		var random_y = 0;
		if(!explosion && !(instance_exists(BulletObject) && BulletObject.object_index == oTank)
        && point_distance(pos[0], pos[1], shot_pos[0], shot_pos[1]) > item_dir_spd_dist[3]){
			var inaccuracy = inaccuracy_formula(item_dir_spd_dist[0], BulletObject);
			random_x = random_range(
				shot_pos[0] - inaccuracy, 
				shot_pos[0] + inaccuracy
			);
			
			random_y = random_range(
				shot_pos[1] - inaccuracy, 
				shot_pos[1] + inaccuracy
			);
			bullet_x = pos[0] +
			lengthdir_x(item_dir_spd_dist[3], point_direction(pos[0], pos[1], random_x, random_y));
			bullet_y = pos[1] + 
			lengthdir_y(item_dir_spd_dist[3], point_direction(pos[0], pos[1], random_x, random_y));	
		}
	   var proj_id = -1;
	   if (!explosion) {
		proj_id = send_projectile_spawn(
		   [pos[0], pos[1]], 
		   [item_dir_spd_dist[1], item_dir_spd_dist[2], BulletImage, item_dir_spd_dist[3]], 
		   [bullet_x, bullet_y], 
		   BulletDamage, item_dir_spd_dist[0], name_vis[1], name_vis[0], BulletObject, BNE
	   );
	   }
	    if (IS_NET && !explosion && proj_id < 0) {
		    instance_destroy(bullet_tracer);
		    return noone;
	    }
	    bullet_tracer.bullet_network_id = proj_id;
		
		if(IS_NET){
			bullet_tracer.stats.Owner_id = instance_exists(BulletObject) && BulletObject.object_index != oTank ? BulletObject.network_id : -1;
		}
	}else{
	    bullet_tracer.bullet_network_id = proj_own[0];
	    bullet_tracer.stats.Owner_id = proj_own[1];
	}
	bullet_tracer.stats.Speed = item_dir_spd_dist[2];
	bullet_tracer.stats.Shot_x = bullet_x;
	bullet_tracer.stats.Shot_y = bullet_y;
	bullet_tracer.stats.Damage = BulletDamage;
	bullet_tracer.stats.Starting_x = pos[0];
	bullet_tracer.stats.Starting_y = pos[1];
	bullet_tracer.stats.Object = BulletObject;
	bullet_tracer.stats.Item_id = item_dir_spd_dist[0];
	bullet_tracer.stats.Object_index = ObjectIndex;
	if (ObjectIndex == -1 && instance_exists(BulletObject)) bullet_tracer.stats.Object_index = BulletObject.object_index;
	bullet_tracer.stats.Distance = item_dir_spd_dist[3];
	bullet_tracer.stats.Nearest_enemy = BNE;
	bullet_tracer.stats.Object_x = BOPosition[0];
	bullet_tracer.stats.Object_y = BOPosition[1]; 
	bullet_tracer.is_local  = local_remote[0] || (IS_NET && BulletImage == 1);
	bullet_tracer.is_remote = local_remote[1];		   
	bullet_tracer.stats.Owner_name = name_vis[0];
	bullet_tracer.stats.Owner_visible = name_vis[1];
	bullet_tracer.shooter_prone = BulletImage != 2 && target_is_prone(BulletObject);
	
	with(bullet_tracer){
		image_index = BulletImage;
		image_angle = item_dir_spd_dist[1];
		LightObject = new BulbLight(oLightRenderer.lighting, sLightTracer, 0, x, y); 
		LightObject.visible = Visible;
		LightObject.angle = item_dir_spd_dist[1];
		LightObject.castShadows = false;
		move_towards_point(shot_pos[0], shot_pos[1], item_dir_spd_dist[2]);	
	}
	
	var sound_id = -1;
	var instance_emitter = bullet_tracer.stats.Object;
	var has_suppressor = false;
	
	if(global.ItemIndex[# bullet_tracer.stats.Item_id, ITEMSTATS.Type] == "Weapon" && explosion == false){
		sound_id = global.ItemIndex[# bullet_tracer.stats.Item_id, ITEMSTATS.SoundID];
	}

	if(!explosion && instance_exists(instance_emitter)){
		if(instance_emitter.object_index == oPlayer){
			if(IS_NET){
			    instance_emitter = find_instance_by_network_id(oPlayer, bullet_tracer.stats.Owner_id);
			    if(bullet_tracer.stats.Owner_id == oNetworkManager.my_pid){
			        instance_emitter = global.local_player;
			    }
			    if(instance_emitter.is_local){
			        has_suppressor =
			            global.Inventory[# instance_emitter.WeaponID, INDEX.slot_suppressor] == ITEM.suppressor;
			    }else{
			        has_suppressor =
			            instance_emitter.network_suppressor == ITEM.suppressor;
			    }
			}else{
			    if(bullet_tracer.stats.Object_index == oPlayer){
			        has_suppressor =
			            global.Inventory[# instance_emitter.WeaponID, INDEX.slot_suppressor] == ITEM.suppressor;
			    }
			}
		
		}else if(instance_emitter.object_index == oBot){
			has_suppressor = has_attachment(ITEM.suppressor, ATTACHMENTS.suppressor, instance_emitter, instance_emitter.WeaponPositionID);
		}

		if(has_suppressor){
		    sound_id = snd_Silencer;
		}
	
		if(sound_id != -1){
			play_sound(pos[0], pos[1], sound_id, instance_emitter);
		}

		if(!IS_NET || (instance_exists(oNetworkManager) && oNetworkManager.is_server)){
			alert_bots_near_shot(instance_emitter, pos[0], pos[1], bullet_x, bullet_y, has_suppressor);
		}
	}
	
	return bullet_tracer;
	
}

function create_bullet(BulletX, BulletY, BulletDamage, BulletStartingX, BulletStartingY, BulletObject, BulletItemID, BulletPenetrationDamage, TracerImage, ObjectIndex, ObjectName, BulletDirection, owner_id, projectile_id = -1){
	var Bullet = instance_create_layer(BulletX, BulletY, "ItemsO", oBullet);
	var damage = BulletDamage * global.ItemIndex[# BulletItemID, ITEMSTATS.damage_drop](point_distance(BulletX, BulletY, BulletStartingX, BulletStartingY)) / (BulletPenetrationDamage + 1);
	var water_impact = position_meeting(BulletX, BulletY, oWater);
	if(water_impact){
		Bullet.image_blend = c_aqua;
		Bullet.image_alpha = .8;
		if(global.DrawParticles && instance_exists(oParticleSystem)){
			part_particles_create(global.ParticleSystem, BulletX, BulletY, oParticleSystem.rain_particle, 5);
			var splash_alpha = random_range(0.1, 0.25);
			repeat (2) {
				var splash = particle_create(
				1,
				0,
				0,
				spr_RainSplash,
				0,                  
				0,
				0,
				0,                 
				false,
				false, 
				0,
				[BulletX, BulletY],
				splash_alpha,
				-1, c_white, .25 * (1 + damage/100)
				);
				if (instance_exists(splash)) {
					splash.RainPhase = 1;
					splash.z_height = 0;
					splash.image_index = 1;
				}
			}
		}
	}
	
	var particles_number = 1;
	if(TracerImage != 2){
		particles_number = round(damage/5);
		var impact_fog = create_fog(BulletX, BulletY, damage/10, random(360), 0.1, random_range(.1, .5),
			clamp(round(damage/10), 5, 7.5), water_impact ? .8 : clamp(damage/50, .5, .9),
			clamp(damage/50, .1, .75), 2 * game_get_speed(gamespeed_fps)
		);	
		if(water_impact && instance_exists(impact_fog)) impact_fog.image_blend = c_aqua;
	}
	
	particle_create(
		particles_number, 
		.8, 
		random(360), 
		spr_MovementParticle, 
		particles_number, 
		random_range(-90, 90),
		random(360),
		1,
		choose(true, false),
		false,
		0,
		[BulletX, BulletY],
		water_impact ? .8 : 1,
		1,
		water_impact ? c_aqua : c_white
	);
	if(instance_exists(oParticleSystem)){
		if(water_impact){
			part_type_alpha1(oParticleSystem.Spark, .8);
			part_type_alpha1(oParticleSystem.headshot_particle, .8);
			part_particles_create_colour(global.ParticleSystem, BulletX, BulletY, oParticleSystem.Spark, c_aqua, particles_number);
			part_type_alpha1(oParticleSystem.Spark, 1);
		}else{
			part_particles_create(global.ParticleSystem, BulletX, BulletY, oParticleSystem.Spark, particles_number);
		}
		for (var i = 0; i < particles_number; i++) {
			var randomDirection = random_range(BulletDirection - 180 - 90, BulletDirection - 180 + 90);
			part_type_direction(oParticleSystem.headshot_particle, randomDirection, randomDirection, 0, 0);
			part_type_orientation(oParticleSystem.headshot_particle, randomDirection, randomDirection, 0, 0, false);
			part_particles_create_colour(global.ParticleSystem, BulletX, BulletY,
				oParticleSystem.headshot_particle, water_impact ? c_aqua : c_gray, 1);
		}
		if(water_impact) part_type_alpha1(oParticleSystem.headshot_particle, 1);
	}
	Bullet.direction = BulletDirection;
	Bullet.stats.Damage = damage;
	Bullet.stats.Starting_x = BulletStartingX;
	Bullet.stats.Starting_y = BulletStartingY;
	Bullet.stats.Object = BulletObject;
	Bullet.stats.Item_id = BulletItemID;
	Bullet.stats.Penetration_damage = BulletPenetrationDamage;
	Bullet.stats.Tracer_image = TracerImage;
	Bullet.stats.Object_index = ObjectIndex;
	Bullet.stats.Owner_name = ObjectName;
	Bullet.stats.Owner_id = owner_id;
	Bullet.bullet_network_id = projectile_id;
	// Scale instance ponecháme na 1, aby kolizní maska měla stále 1 × 1 pixel.
	Bullet.image_xscale = 1;
	Bullet.image_yscale = 1;
	return Bullet;
}
function get_wall_impact_color(wall_inst, pos_x, pos_y){
	if(wall_inst.sprite_index == spr_TileCollision){
		var tile_color = tilemap_get_pixel(
			layer_tilemap_get_id(layer_get_id("WallTiles")),
			global.MapProperties[# global.MapID, MAP_STAT.Tile],
			32, 32, pos_x, pos_y
		);
		if(is_array(tile_color)){
			return make_color_rgb(tile_color[0], tile_color[1], tile_color[2]);
		}
		return c_gray;
	}

	var hit_dx = pos_x - wall_inst.x;
	var hit_dy = pos_y - wall_inst.y;
    var hit_angle = wall_inst.image_angle;
    if (wall_inst.object_index == oTank || wall_inst.object_index == oTankTop) hit_angle = wall_inst.RotationAngle;
	var hit_cos = dcos(hit_angle);
	var hit_sin = dsin(hit_angle);
	var sprite_x = (hit_dx * hit_cos - hit_dy * hit_sin) / wall_inst.image_xscale + sprite_get_xoffset(wall_inst.sprite_index);
	var sprite_y = (hit_dx * hit_sin + hit_dy * hit_cos) / wall_inst.image_yscale + sprite_get_yoffset(wall_inst.sprite_index);
	var pixel_color = sprite_getpixel(wall_inst.sprite_index, wall_inst.image_index,
		clamp(floor(sprite_x), 0, sprite_get_width(wall_inst.sprite_index) - 1),
		clamp(floor(sprite_y), 0, sprite_get_height(wall_inst.sprite_index) - 1));
	return make_color_rgb(pixel_color[0], pixel_color[1], pixel_color[2]);
}

function create_impact_line_particles(pos_x, pos_y, impact_color, damage, impact_dir, impact_alpha = 1){
	if(!instance_exists(oParticleSystem)) return;
	var size_scale = clamp(.7 + damage / 80, .8, 1.5);
	part_type_size_x(oParticleSystem.blood_line, .5 * size_scale, 1.4 * size_scale, 0, 0);
	part_type_size_y(oParticleSystem.blood_line, .7 * size_scale, 1.8 * size_scale, 0, 0);
	part_type_direction(oParticleSystem.blood_line, impact_dir - 90, impact_dir + 90, 0, 0);
	if(impact_alpha != 1) part_type_alpha3(oParticleSystem.blood_line, impact_alpha, impact_alpha * .95, 0);
	part_particles_create_colour(global.ParticleSystem, pos_x, pos_y, oParticleSystem.blood_line,
		impact_color, clamp(round(damage / 8), 5, 25));
	if(impact_alpha != 1) part_type_alpha3(oParticleSystem.blood_line, 1, .95, 0);
}

function process_bullet_collision(starting_x, starting_y, current_x, current_y, target_x, target_y, object_type, single_hit, ignored_instances = []) {
    var collision_info = find_collision_point(starting_x, starting_y, target_x, target_y, object_type, ignored_instances);
    if (array_length(collision_info) > 0) {
        var collision_details = {
            "xx": collision_info[0],
            "yy": collision_info[1],
            "inst_id": collision_info[2]
        };
        
        var bullet_distance = point_distance(starting_x, starting_y, current_x, current_y);
        var collision_distance = point_distance(starting_x, starting_y, collision_details.xx, collision_details.yy);
        
        // Check collision based on single_hit flag
        if ((single_hit && point_distance(current_x, current_y, collision_details.xx, collision_details.yy) <= speed) ||
            (!single_hit && bullet_distance >= collision_distance)) {
            return collision_details;
        }
    }
    
    return noone;
}

function shot_hits_machine_gun_operator(machine_gun_floor, start_x, start_y, target_x, target_y){
	if(!instance_exists(machine_gun_floor)
	|| machine_gun_floor.object_index != oMachineGunFloor
	|| !is_struct(machine_gun_floor.stats)
	|| !variable_struct_exists(machine_gun_floor.stats, "Object")){
		return false;
	}

	var machine_gun_operator = machine_gun_floor.stats.Object;
	if(!instance_exists(machine_gun_operator) || machine_gun_operator.stats.Health_points <= 0){
		return false;
	}

	var operator_is_mounted = (machine_gun_operator.object_index == oPlayer
		&& machine_gun_operator.moving_state == STATES_PLAYER.machine_gun_state)
		|| (machine_gun_operator.object_index == oBot
		&& machine_gun_operator.State == STATES.MACHINE_GUN);
	if(!operator_is_mounted){
		return false;
	}

	return (instance_exists(machine_gun_operator.HeadHB)
		&& collision_line(start_x, start_y, target_x, target_y, machine_gun_operator.HeadHB, true, false) != noone)
		|| (instance_exists(machine_gun_operator.BodyHB)
		&& collision_line(start_x, start_y, target_x, target_y, machine_gun_operator.BodyHB, true, false) != noone)
		|| (instance_exists(machine_gun_operator.ArmHB)
		&& collision_line(start_x, start_y, target_x, target_y, machine_gun_operator.ArmHB, true, false) != noone)
		|| (instance_exists(machine_gun_operator.LegHB)
		&& collision_line(start_x, start_y, target_x, target_y, machine_gun_operator.LegHB, true, false) != noone);
}


function find_collision_point(x1, y1, x2, y2, object, ignored_instances = []) {
    // Vlastni casti vozidla vynechame pred vyberem nejblizsi skutecne prekazky.
    if (array_length(ignored_instances) > 0) {
        var candidates = ds_list_create();
        var candidate_count = collision_line_list(x1, y1, x2, y2, object, true, false, candidates, false);
        var nearest_hit = [];
        var nearest_distance = point_distance(x1, y1, x2, y2) + 1;
        for (var candidate_index = 0; candidate_index < candidate_count; candidate_index++) {
            var candidate = candidates[| candidate_index];
            if (!instance_exists(candidate) || array_contains(ignored_instances, candidate)) continue;
            var candidate_hit = find_collision_point(x1, y1, x2, y2, candidate);
            if (array_length(candidate_hit) == 0) continue;
            var hit_distance = point_distance(x1, y1, candidate_hit[0], candidate_hit[1]);
            if (hit_distance < nearest_distance) {
                nearest_distance = hit_distance;
                nearest_hit = candidate_hit;
            }
        }
        ds_list_destroy(candidates);
        return nearest_hit;
    }
    var tolerance = 1;
    var startX = x1;
    var startY = y1;
    var endX = x2;
    var endY = y2;
    var collidedInstance = noone;

    collidedInstance = collision_line(startX, startY, endX, endY, object, true, false);
    if (collidedInstance == noone) {
        return [];
    }

    // Binary search for the precise collision point
	while (point_distance(startX, startY, endX, endY) > tolerance) {
	    var midX = (startX + endX) / 2;
	    var midY = (startY + endY) / 2;
	    var midCollision = collision_line(startX, startY, midX, midY, object, true, false);

	    if (midCollision != noone) {
	        endX = midX;
	        endY = midY;
	        collidedInstance = midCollision;
	    } else {
	        startX = midX;
	        startY = midY;
	    }
	}

    // Check if the collided instance still exists
    if (instance_exists(collidedInstance)) {
        return [endX, endY, collidedInstance];
    } else {
        return [];
    }
}

function should_explode(ObjectType, Placer) {
    var instance_to_check = instance_nearest(x, y, ObjectType);

    if (instance_exists(instance_to_check)) {
        var isWithinExplosionDistance = distance_to_object(instance_to_check) <= explosion_distance;
        var isNotPlacer = (Placer == noone || !instance_exists(Placer) || instance_to_check != Placer);

        // Use the landmine's stats.Object_index to determine behavior
        var landminePlacerType = stats.Object_index;

        // Additional check: if the landmine is placed by an enemy, do not trigger for other enemies
        if (landminePlacerType == oBot && instance_to_check.object_index == oBot) {
            isNotPlacer = false;
        }

        // Check for grenade specific conditions
        if (ObjectType == oGrenade) {
            if (landminePlacerType == oBot && instance_to_check.stats.Object_index != oPlayer) {
                return false;
            }
            if (landminePlacerType == oPlayer && instance_to_check.stats.Object_index != oBot) {
                return false;
            }
        }

        return isWithinExplosionDistance && isNotPlacer;
    }

    return false;
}

function ds_list_to_array(list) {
    var array = [];
    for (var i = 0; i < ds_list_size(list); i++) {
        array_push(array, ds_list_find_value(list, i));
    }
    return array;
}

function approach(value, target, spd) {
	if (value < target){
	    return min(value + spd,target); 
	}else{
	    return max(value - spd,target);
	}
}

function player_strafe_axis(axis_speed, target_speed, acceleration_step) {
	var braking_step = acceleration_step;
	// Při změně znaménka osa nejdřív dobrzdí na nulu.
	if (target_speed == 0 || axis_speed * target_speed < 0) { /// začni brzdit pokud se má hráč přestat hýbat
		return approach(axis_speed, 0, braking_step);
	}
	if (abs(axis_speed) > abs(target_speed)) { /// nepřekročuj maximálni povolenou rychlot
		return approach(axis_speed, target_speed, braking_step);
	}

	var speed_ratio = abs(axis_speed / target_speed);
	var acceleration_scale = .1 + .9 * power(1 - speed_ratio, 2);
	var axis_step = acceleration_step * acceleration_scale * abs(target_speed) / MOVE_SPD;
	return approach(axis_speed, target_speed, axis_step);
}

function get_player_parts() {
	return [HeadHB, BodyHB, ArmHB, LegHB, Weapon, Shield, Legs, Knife];
}

function activate_player_parts(parts) {
	for (var i = 0; i < array_length(parts); i++) {
		var part = parts[i];
		if (part != -1 && part != noone) instance_activate_object(part);
	}
}

function camera_set_xy(argument0, argument1, argument2, argument3, argument4) {
	Dist = point_distance(argument0,argument1,argument2,argument3) * argument4;
	Dir = point_direction(argument0,argument1,argument2,argument3);
	x = argument0 + lengthdir_x(Dist,Dir);
	y = argument1 + lengthdir_y(Dist,Dir);
}

function get_angle(desiredDirection, maxTurn) {
    var currentDirection = direction;
    // Normalize angles to range [0, 360)
    var normDesiredDirection = (desiredDirection + 360) % 360;
    var normCurrentDirection = (currentDirection + 360) % 360;
    // Calculate the shortest direction to turn (clockwise or counter-clockwise)
    var diff = normDesiredDirection - normCurrentDirection;
    if (diff > 180) {
        diff -= 360;
    } else if (diff < -180) {
        diff += 360;
    }
    // Clamp the direction change to the maximum turn rate
    // This ensures the projectile turns by at most maxTurn degrees
    if (diff > maxTurn) {
        diff = maxTurn;
    } else if (diff < -maxTurn) {
        diff = -maxTurn;
    }
    return diff;
}

function percent_chance(argument0) {
	return (random(100) <= argument0);
}
	
function statistics_hit(Type, Damage, ObjectType){
	switch(Type){
		case "Health":
			if(ObjectType.stats.Health_points >= round(Damage)){
				ObjectType.attack_damage = round(Damage);
				ObjectType.stats.Health_points -= round(Damage);
			}else{
				ObjectType.attack_damage = ObjectType.stats.Health_points;
				ObjectType.stats.Health_points = 0;
			}
			if(ObjectType.HPTimer == -1){
				ObjectType.HPTimer = game_get_speed(gamespeed_fps)*.5;
			}
		break;
		
		case "Stamina":
			if(ObjectType.stats.Stamina_points >= Damage){
				ObjectType.StaminaDamage = Damage;
				ObjectType.stats.Stamina_points -= Damage;
			}else{
				ObjectType.StaminaDamage = ObjectType.stats.Stamina_points;
				ObjectType.stats.Stamina_points = 0;
			}
			if(ObjectType.StaminaTimer == -1){
				ObjectType.StaminaTimer = game_get_speed(gamespeed_fps)*.5;	
			}
		break;
	}
}

function average(array, count_zero = true, weighted = false, weights = []) {
    var array_sum = 0;
    var weight_sum = 0;
    var count = 0;

    for (var i = 0; i < array_length(array); i++) {
        var val = array[i];
        if (count_zero == true || val != 0) {
            if (weighted && array_length(weights) == array_length(array)) {
                array_sum += val * weights[i];
                weight_sum += weights[i];
            } else {
                array_sum += val;
                count += 1;
            }
        }
    }

    if (weighted && weight_sum > 0) {
        return array_sum / weight_sum;
    } else if (!weighted && count > 0) {
        return array_sum / count;
    } else {
        return 0;
    }
}



function sum(array){	
	var array_sum = 0;
	for(var i = 0;i<array_length(array);i++){
		array_sum += array[i];	
	}
	
	return array_sum;
}

function create_shooting_effects(shooter, weapon_id){
	if (weapon_id == ITEM.None) return;
	with(shooter){
		
		#region Create smoke effect
		// Visible zahrnuje i dobihajici visibility timer; rozhoduje pohled tohoto klienta.
		if (Visible) {
			create_fog(muzzle_flash_x, muzzle_flash_y, 20, RotationAngle - 180, 5, 5, 10, .1, .75,
				clamp(global.ItemIndex[# weapon_id, ITEMSTATS.ShootTimer], 10, 30),
				[lengthdir_x(5, RotationAngle - 180), lengthdir_y(5, RotationAngle - 180), true]
			);
		}
		#endregion
		
						
		#region Create bullet casing
		if(global.ItemIndex[#weapon_id, ITEMSTATS.BulletCasingID] != -1){
			particle_create(global.ItemIndex[#weapon_id, ITEMSTATS.Bullets], 0.75, random(360), spr_BulletCasing, random_range(10, 30),
			0, RotationAngle - 180, 0, true, true, global.ItemIndex[#weapon_id, ITEMSTATS.BulletCasingID], [x, y, Visible], 1, 60);
		}
		#endregion
				
		#region Create flash effect
		if(Visible && stats.Health_points > 0 && instance_exists(oLightRenderer)){
			if(flash_effect_timer == -1){
				flash_effect_timer = round(global.ItemIndex[#weapon_id, ITEMSTATS.ShootTimer] * 2);
				MuzzleFlashLight = new BulbLight(oLightRenderer.lighting, sLightTorch, 0, muzzle_flash_x, muzzle_flash_y);
				MuzzleFlashLight.visible = Visible;
				MuzzleFlashLight.angle = RotationAngle;
				MuzzleFlashLight.alpha = FLASHLIGHT_ALPHA * 2;
				MuzzleFlashLight.blend = c_red;
			}
		}
		#endregion	
		
		if(Visible && instance_exists(oParticleSystem)){
			part_type_size(oParticleSystem.Spark, .05, .1,0,.1);
			part_particles_create(global.ParticleSystem, muzzle_flash_x, muzzle_flash_y, oParticleSystem.Spark, global.ItemIndex[# weapon_id, ITEMSTATS.Damage]/5);
			part_type_size(oParticleSystem.Spark, .1,.25,0,.1)
		}
		
	}
}

function player_shooting(){
	oCrosshair.recoil_pending = true;
	
	if(global.ItemIndex[#wpn_id, ITEMSTATS.WeaponTypeClass] != WEAPON_CLASS.MISSILE
	&& global.ItemIndex[#wpn_id, ITEMSTATS.WeaponTypeClass] != WEAPON_CLASS.KNIFE){
		var projectiles_fired = max(1, global.ItemIndex[#wpn_id, ITEMSTATS.Bullets]);
		global.player_stats.All_shots += projectiles_fired;
		oGameController.all_shots += projectiles_fired;
	}
	
	create_shooting_effects(id, wpn_id);
								
	for(i=0;i<global.ItemIndex[#wpn_id, ITEMSTATS.Bullets];i++){
						
		#region Determine shot position
							
		var prone_kickback = 1;
		if(moving_state == STATES_PLAYER.prone_state){
			prone_kickback = .5;
		}
		var suppressor_multiplier = 1;
		if(global.Inventory[# WeaponID, INDEX.slot_suppressor] != ITEM.None){
			suppressor_multiplier = global.ItemIndex[#global.Inventory[# WeaponID, INDEX.slot_suppressor], ITEMSTATS.Defense];	
		}
		var current_weapon_id = wpn_id;
		var kb_phase_1 = round(global.ItemIndex[# current_weapon_id, ITEMSTATS.KBPhase1] * prone_kickback);
		var kb_phase_2 = round(global.ItemIndex[# current_weapon_id, ITEMSTATS.KBPhase2] * prone_kickback);
		var recoil_offset_x = global.ItemIndex[# current_weapon_id, ITEMSTATS.RecoilOffsetX];
		var recoil_offset_y = global.ItemIndex[# current_weapon_id, ITEMSTATS.RecoilOffsetY];
		var horizontal_recoil_multiplier = global.ItemIndex[# global.Inventory[# WeaponID, INDEX.slot_grip], ITEMSTATS.KickBackInaccuracyMultiplier];
		var vertical_recoil_multiplier = global.ItemIndex[# global.Inventory[# WeaponID, INDEX.slot_grip], ITEMSTATS.KickBackPower];
		var crosshair_aim_x = oCrosshair.aim_x;
		var crosshair_aim_y = oCrosshair.aim_y;
		var inaccuracy = inaccuracy_formula(current_weapon_id, id);

		
		if(moving_state == STATES_PLAYER.prone_state){
			if(global.Inventory[# WeaponID, INDEX.slot_grip] == ITEM.bipod){
				horizontal_recoil_multiplier = global.ItemIndex[# global.Inventory[# WeaponID, INDEX.slot_grip], ITEMSTATS.KickBackInaccuracyMultiplier];
				vertical_recoil_multiplier = global.ItemIndex[# global.Inventory[# WeaponID, INDEX.slot_grip], ITEMSTATS.KickBackInaccuracyMultiplier];
			}	
		}

		if (global.ItemIndex[#wpn_id, ITEMSTATS.random_bullet_spread] == true) {
			ShotX = random_range(
				crosshair_aim_x - inaccuracy,
				crosshair_aim_x + inaccuracy
			);
			ShotY = random_range(
				crosshair_aim_y - inaccuracy,
				crosshair_aim_y + inaccuracy
			);
		} else {
			if (KickBack <= kb_phase_1) {
				ShotX = random_range(crosshair_aim_x - inaccuracy, crosshair_aim_x + inaccuracy) - KickBack * recoil_offset_x * vertical_recoil_multiplier;
				ShotY = random_range(crosshair_aim_y - inaccuracy, crosshair_aim_y + inaccuracy) - KickBack * recoil_offset_y * horizontal_recoil_multiplier;

				if (KickBack == kb_phase_1) {
					DeltaX = random_range(crosshair_aim_x - inaccuracy, crosshair_aim_x + inaccuracy) - ShotX;
					DeltaY = random_range(crosshair_aim_y - inaccuracy, crosshair_aim_y + inaccuracy) - ShotY;
				}
			} else {
				ShotX = random_range(crosshair_aim_x - inaccuracy * 0.25, crosshair_aim_x + inaccuracy * 0.25) - DeltaX;
				ShotY = random_range(crosshair_aim_y - inaccuracy * 0.25, crosshair_aim_y + inaccuracy * 0.25) - DeltaY;

				if (KickBack == kb_phase_2) {
					DeltaX = random_range(crosshair_aim_x - inaccuracy * 0.25, crosshair_aim_x + inaccuracy * 0.25) - ShotX;
					DeltaY = random_range(crosshair_aim_y - inaccuracy * 0.25, crosshair_aim_y + inaccuracy * 0.25) - ShotY;
				}
			}
		}
		#endregion
			
		if(global.ItemIndex[#wpn_id, ITEMSTATS.WeaponTypeClass] == WEAPON_CLASS.MISSILE){
			create_bullet_tracer(
				[Weapon.x + lengthdir_x(WeaponDistance, RotationAngle),Weapon.y + lengthdir_y(WeaponDistance, RotationAngle)],
				[ShotX,ShotY],
				1,
				[
					wpn_id, 
					point_direction(Weapon.x + lengthdir_x(WeaponDistance, RotationAngle), Weapon.y + lengthdir_y(WeaponDistance, RotationAngle), ShotX, ShotY),
					25,
					global.ItemIndex[#wpn_id, ITEMSTATS.Range]
				],
				id,
				global.ItemIndex[#wpn_id, ITEMSTATS.Damage] * suppressor_multiplier,
				object_index,
				[stats.Name, Visible],
				instance_nearest(crosshair_aim_x, crosshair_aim_y, oBot),
				[id.x, id.y],
				false
			);
		}else{
			create_bullet_tracer(
				[Weapon.x + lengthdir_x(WeaponDistance, RotationAngle),Weapon.y + lengthdir_y(WeaponDistance, RotationAngle)],
				[ShotX,ShotY],
				wpn_id == ITEM.blue_laser ? 3 : 0,
				[
					wpn_id, 
					point_direction(Weapon.x + lengthdir_x(WeaponDistance, RotationAngle), Weapon.y + lengthdir_y(WeaponDistance, RotationAngle), ShotX, ShotY),
					BULLET_SPEED * (wpn_id == ITEM.blue_laser ? 0.5 : 1) * global.time_step,
					global.ItemIndex[#wpn_id, ITEMSTATS.Range]
				],
				id,
				global.ItemIndex[#wpn_id, ITEMSTATS.Damage] * suppressor_multiplier,
				object_index,
				[stats.Name, Visible],
				noone,
				[id.x, id.y],
				false
			);
		}
					
	}	
	
}
	
function inaccuracy_formula(WID, ObjectType){
	if(instance_exists(ObjectType)){
		if(ObjectType.object_index == oPlayer){
			if(instance_exists(oPlayer)){
				var MovingIn = 1;
				var KickBackIn = 1 + (ObjectType.KickBack * global.ItemIndex[#WID, ITEMSTATS.KickBackInaccuracyMultiplier]);
				var run_modifier = ObjectType.running ? 2 : 1;
				var walk_modifier = ObjectType.walking ? .75 : 1;
				
				var laser_mod = 1;
				var barrel_item = ObjectType.is_remote
					? ObjectType.network_barrel
					: global.Inventory[# ObjectType.WeaponID, INDEX.slot_barrel];
				var suppressor_item = ObjectType.is_remote
					? ObjectType.network_suppressor
					: global.Inventory[# ObjectType.WeaponID, INDEX.slot_suppressor];
				
				if(barrel_item == ITEM.laser){
					laser_mod = global.ItemIndex[# barrel_item, ITEMSTATS.KickBackPower];
				}
				
				var range_inaccuracy = 1;
				var accuracy_func = global.ItemIndex[#WID, ITEMSTATS.accuracy_drop];
				if(is_callable(accuracy_func) && !is_real(accuracy_func) && is_method(accuracy_func)){
					range_inaccuracy = max(1 + (1 - accuracy_func(ObjectType.Range)), 1);
				}
				var moving_state_inaccuracy = 1;
	
				if(ObjectType.moving_state == STATES_PLAYER.prone_state){
					moving_state_inaccuracy = .5;	
				}
	
				var aim_speed_x = ObjectType.is_remote ? ObjectType.XSpeed : ObjectType.InaccuracyXSpeed;
				var aim_speed_y = ObjectType.is_remote ? ObjectType.YSpeed : ObjectType.InaccuracyYSpeed;
				var velocity = sqrt(power(aim_speed_x, 2) + power(aim_speed_y, 2)) * 1000000 / delta_time;
				var max_velocity = MOVE_SPD * ObjectType.SpeedMul;
				var threshold = 0.35;
				if(max_velocity > 0){
					var move_factor = max((velocity/max_velocity - threshold)/(1 - threshold), 0);
					MovingIn = 1 + (global.ItemIndex[# WID, ITEMSTATS.MovingInaccuracyMultiplier] - 1) * sqrt(move_factor);
				}
			
				var ScopeTimerInaccuracy = 1;
				var ScopeInaccuracy = 1;

				if(global.ItemIndex[# WID, ITEMSTATS.WeaponTypeClass] == WEAPON_CLASS.SNIPER_RIFLE){
					if(ObjectType.ScopeIn == false){
						if(global.ItemIndex[# WID, ITEMSTATS.Defense] == 0){ ///Klasické sniperky
							ScopeTimerInaccuracy = 50;
						}else{ ///Semi-automatické sniperky
							ScopeTimerInaccuracy = 10;	
						}
					}else{
						ScopeTimerInaccuracy = ObjectType.ScopeInaccuracyTimer;
					}
				}else if(ObjectType.player_has_scope != -1){
					if(ObjectType.ScopeIn == true){
						ScopeInaccuracy = .5;
					}
				}
				var total_inaccuracy = 	min(global.ItemIndex[#WID, ITEMSTATS.Inaccuracy] *
				(laser_mod * KickBackIn * MovingIn * range_inaccuracy * ScopeInaccuracy * ObjectType.inaccuracy_modifier * 
				moving_state_inaccuracy * run_modifier * walk_modifier * global.ItemIndex[# suppressor_item, ITEMSTATS.KickBackPower] * 
				max(ScopeTimerInaccuracy, 1)), 175);
				
				return total_inaccuracy;
			}
		}else if(ObjectType.object_index == oBot){
			if(instance_exists(oBot)){
				var behind_smoke_inaccuracy = 1;
				var bot_modifier = 1.5;
				var FlashedInaccuracy = 1;
				var InSmokeInaccuracy = 1;
				var EnemyMovingInaccuracy = 1;
				var EnemyRangeInaccuracy = 1;
				var bot_walk_modifier = ObjectType.walking ? .75 : 1;
				var accuracy_func = global.ItemIndex[#WID, ITEMSTATS.accuracy_drop];
				if(is_callable(accuracy_func) && !is_real(accuracy_func) && is_method(accuracy_func)){
				 EnemyRangeInaccuracy = 1 + (1 -  accuracy_func(point_distance(ObjectType.x, ObjectType.y, ObjectType.crosshair_x, ObjectType.crosshair_y)));
				}
			
				var smoke_list = ds_list_create();
				var smoke_number = collision_line_list(ObjectType.x, ObjectType.y, ObjectType.crosshair_x, ObjectType.crosshair_y, oSmokeTile, true, false, smoke_list, false);
				behind_smoke_inaccuracy = 5 * smoke_number + 1;
				ds_list_destroy(smoke_list);

				var chasing_target = ObjectType.ChasingObject;
				if (instance_exists(chasing_target)) {
					if (point_in_grenade_smoke(chasing_target.x, chasing_target.y)) {
						InSmokeInaccuracy = 8;
					} else if (variable_instance_exists(chasing_target, "hidden") && chasing_target.hidden) {
						// Tank muze byt take cilem, ale nema promennou hidden.
						InSmokeInaccuracy = 5;
					}
				}
			
				if(ObjectType.Flashed == true){
					FlashedInaccuracy = 10;
				}
			
				var bot_velocity = sqrt(power(ObjectType.InaccuracyYSpeed, 2) + power(ObjectType.InaccuracyYSpeed, 2));
				var bot_max_velocity = ObjectType.MaxSpeed * (ObjectType.walking ? WALK_SPD : 1);
				if(bot_max_velocity > 0){
					var bot_move_factor = clamp((bot_velocity / bot_max_velocity - 0.35), 0, 1);
					EnemyMovingInaccuracy = 1 + global.ItemIndex[#WID, ITEMSTATS.MovingInaccuracyMultiplier] * power(bot_move_factor, 0.5);
				}
				
				var inaccuracy_value = min(global.ItemIndex[#WID, ITEMSTATS.Inaccuracy] *
				EnemyMovingInaccuracy * bot_modifier * EnemyRangeInaccuracy * bot_walk_modifier * (global.ItemIndex[#WID, ITEMSTATS.EnemyInaccuracyCompensation] + 1) * (1 + (ObjectType.AimPunchTimer > -1 ? ObjectType.AimPunchMultiplier : 0)) * InSmokeInaccuracy * FlashedInaccuracy * behind_smoke_inaccuracy, 350);
				return inaccuracy_value;

			}
		}
	}	
	return 0;
}

function get_audio_listener_target() {
	var listener_target = global.local_player;
	if (instance_exists(oDraw) && oDraw.spectating && instance_exists(oDraw.spectate_target)) {
		listener_target = oDraw.spectate_target;
	}
	return listener_target;
}

function get_spatial_audio_x(_source_x, _listener) {
	return _listener.x - (_source_x - _listener.x);
}

function play_sound(PositionX, PositionY, Sound, inst_id = id, falloff_ref_dist = 50, falloff_max_dist = 1000, falloff_factor = 1, Priority = 0, reverb = false) {
	var listener_instance = get_audio_listener_target();
	if (!instance_exists(global.local_player) || !instance_exists(listener_instance)) {
		return -1;
	}

	var player_instance = global.local_player;
	// Neslyšitelný zvuk vůbec nezabere audio kanál ani další výpočty.
	if (point_distance(PositionX, PositionY, listener_instance.x, listener_instance.y) >= falloff_max_dist) return -1;
	var sound_gain = clamp(player_instance.muffled_sounds, 0, 1);
	var sound_pitch = max(1 / 256, player_instance.muffled_sounds * global.time_step);
	var sound_x = get_spatial_audio_x(PositionX, listener_instance);
	
	var dist = point_distance(PositionX, PositionY, player_instance.x, player_instance.y);
	
	var sound_instance = audio_play_sound_at(
		Sound,
		sound_x,
		PositionY,
		0,
		falloff_ref_dist,
		falloff_max_dist,
		falloff_factor,
		false,
		Priority
	);

	if (sound_instance != -1) {
		audio_sound_gain(sound_instance, sound_gain / (1 + dist/500), 0);
		audio_sound_pitch(sound_instance, sound_pitch);
	}

	return sound_instance;
}

function play_impact_sound(PositionX, PositionY, Sound, inst_id = id, impact_group = noone, cooldown_ms = 75, merge_radius = 128) {
	static history_size = 16;
	static history_sound = array_create(16, -1);
	static history_group = array_create(16, noone);
	static history_x = array_create(16, 0);
	static history_y = array_create(16, 0);
	static history_time = array_create(16, -1000);
	static history_position = 0;

	for (var history_index = 0; history_index < history_size; history_index++) {
		if (history_sound[history_index] != Sound
		|| current_time - history_time[history_index] >= cooldown_ms) {
			continue;
		}

		var same_group = impact_group != noone && history_group[history_index] == impact_group;
		var same_area = point_distance(PositionX, PositionY, history_x[history_index], history_y[history_index]) <= merge_radius;
		if (same_group || same_area) return -1;
	}

	var sound_instance = play_sound(PositionX, PositionY, Sound, inst_id);
	if (sound_instance != -1) {
		history_sound[history_position] = Sound;
		history_group[history_position] = impact_group;
		history_x[history_position] = PositionX;
		history_y[history_position] = PositionY;
		history_time[history_position] = current_time;
		history_position = (history_position + 1) mod history_size;
	}

	return sound_instance;
}
	
function smoke_setup(Radius, MoveDirection, MoveSpeed, RotateSpeed, Num, Alpha, Fade, Time, move = false){
	if(Radius >= 96){
		smoke_tile = instance_create_layer(x, y, "OtherO", oSmokeTile);
		smoke_tile.image_xscale = Radius/smoke_tile.sprite_width*2;
		smoke_tile.image_yscale = Radius/smoke_tile.sprite_height*2;
	}
	radius = Radius;  //size of cloud
	move_dir = MoveDirection;  //movement of particles
	move_speed = MoveSpeed;  //movement of particles
	rotate_speed = RotateSpeed;
	num_cloud_particles = Num;
	image_alpha = Alpha; //cloud alpha
	cloud_fade = Fade;  //governs how quickly clouds particles fade in and out (should be near 1.0
	alarm[0] = Time;
	moving = move;
	cloud_particles = [];
    if (global.draw_fog) fog_create_cloud_particles();
}

// Stejne vytvoreni mraku pri vzniku mlhy i po opetovnem zapnuti efektu.
function fog_create_cloud_particles() {
    if (num_cloud_particles <= 0) return;
    cloud_particles[num_cloud_particles,9] = 0;
	for (var i = 0; i < num_cloud_particles; i++)
	{
	    cloud_particles[i,0] = ((i / num_cloud_particles)*2-1)*radius;  //x position
	    cloud_particles[i,1] = random_range(-radius,radius)*0.8;  //y position
	    cloud_particles[i,2] = move_speed; //speed
	    cloud_particles[i,3] = image_alpha * power(1.0 - abs(cloud_particles[i,0] / radius),cloud_fade);
	    cloud_particles[i,4] = random(360); //image angle
	    cloud_particles[i,5] = random_range(-rotate_speed,rotate_speed); //rotation rate
	    cloud_particles[i,6] = random_range(5,7)*radius/300;
	    cloud_particles[i,7] = cloud_particles[i,6] * choose(-1,1);
	    cloud_particles[i,8] = irandom(4);
	    cloud_particles[i,9] = c_white;
	}
}
	
function array_shift_left(array, new_value) {
	///Shift all elements in an array to the left
    for (var i = 1; i < array_length(array); i++) {
        array[i - 1] = array[i];
    }
    
    array[array_length(array) - 1] = new_value;
    return array;
}
	
function drop_experience(number, value, xx, yy, position_range){
	if (IS_NET) return;
	for(var i=0;i<number;i++){
		var random_x = random_range(xx - position_range, xx + position_range);
		var random_y = random_range(yy - position_range, yy + position_range);
		var xp_object = instance_create_layer(random_x, random_y, "ItemsO", oExp);
		xp_object.value = value;
	}
}

	
function create_enemy(EnemyBaseHP, EnemyPhysical, EnemyAge, EnemyName, EnemyBaseStamina){
    var height = EnemyPhysical[0];
    var weight = EnemyPhysical[1];
    var age = EnemyAge;

    var peak_age = 35;
    var edge_age = age < peak_age ? 25 : 50;
    var sigma = age < peak_age ? 4.66 : 6.99;

    var gaussian = exp(-0.5 * sqr((age - peak_age) / sigma));
    var edge_gaussian = exp(-0.5 * sqr((edge_age - peak_age) / sigma));

    var t = (gaussian - edge_gaussian) / (1 - edge_gaussian);
    t = clamp(t, 0, 1);

    var age_multiplier = clamp(1 + 0.1 * t, 1, 1.1);

    var Stamina = round((EnemyBaseStamina + height * 0.025 + weight * 0.04) * age_multiplier);
    var Health = round((EnemyBaseHP + height * 0.025 + weight * 0.04) * age_multiplier);

    if (IS_NET) { Health = 100; Stamina = 100; }
    var enemy_struct = {
        Health_points: Health,
        Height: height,
        Weight: weight,
        Age: age,
        Name: EnemyName,
        Damage_health_points: Health,
        Stamina_points: Stamina,
        Damage_stamina_points: Stamina,
    };

    return enemy_struct;
}

function create_player(PlayerHP, PlayerStamina, PlayerName, PlayerTeam){
	if (IS_NET) { PlayerHP = 100; PlayerStamina = 100; }
    var player_struct = {
		Name: PlayerName,
        Health_points: PlayerHP,
		Max_health_points: PlayerHP,
		Damage_health_points: PlayerHP,
		Stamina_points: PlayerStamina,
		Max_stamina_points: PlayerStamina,
		Damage_stamina_points: PlayerStamina,
		Team: PlayerTeam,
		Kills: 0,
		Assists: 0,
		Deaths: 0
    };
	
	return player_struct;
}

function get_player_team_sprite(_team, _variant_seed = -1) {
	var team_sprites = _team == TEAM.TERRORIST
		? [spr_TerroristChar, spr_TerroristChar2, spr_TerroristChar3, spr_TerroristChar4]
		: [spr_PoliceChar, spr_PoliceChar2, spr_PoliceChar3, spr_PoliceChar4];
	var sprite_count = array_length(team_sprites);
	var sprite_position = _variant_seed < 0
		? irandom(sprite_count - 1)
		: abs(floor(_variant_seed)) mod sprite_count;
	return team_sprites[sprite_position];
}
