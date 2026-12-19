event_inherited();
// MP ignoruje levelove bonusy ulozene v singleplayeru.
var player_max_hp = IS_NET ? 100 : global.player_stats.Max_health;
var player_max_stamina = IS_NET ? 100 : global.player_stats.Max_stamina;
if(laser_respawn_timer > 0) laser_respawn_timer--;

// Zavrene ovladani nesmi ponechat posledni pohyb ani rozbehnutou animaci nohou.
if (is_local && (oDraw.PauseMenu || global.my_console[? "active"])) {
    Moving = false;
    XSpeed = 0; YSpeed = 0;
    InaccuracyXSpeed = 0; InaccuracyYSpeed = 0;
    RelativeSpeedX = 0; RelativeSpeedY = 0;
    FootStepTimer = -1;
    FootSteps = 0;
    if (instance_exists(Legs)) {
        Legs.image_speed = 0;
        Legs.image_index = Legs.first_frame;
        Legs.footstep_progress = 0;
    }
}

if (IS_NET) {
	visible = stats.Team != TEAM.NONE && stats.Health_points > 0 && !death_handled;
	if (stats.Team == TEAM.NONE) {
		Visible = false;
		Weapon.Visible = false;
		Shield.Visible = false;
		Legs.Visible = false;
		HeadHB.Visible = false;
		BodyHB.Visible = false;
		ArmHB.Visible = false;
		LegHB.Visible = false;
		if (FlashLight != noone) FlashLight.visible = false;
	} else if (is_local) {
		Visible = true;
	}
}

if (is_local && stats.Team == TEAM.NONE) {
	player_can_shoot = false;
	exit;
}

// Stav kulometu musi mit skutecne pridelenou obsluhu, i po smrti nebo respawnu.
if (IS_NET && is_local
&& (moving_state == STATES_PLAYER.machine_gun_state || global.Inventory[# OtherSlot.Primary, INDEX.slot_id] == ITEM.basic_machine_gun)
&& !instance_exists(find_machine_gun_by_pid(network_id))) {
	if (global.Inventory[# OtherSlot.Primary, INDEX.slot_id] == ITEM.basic_machine_gun) {
		for (var slot_stat = 0; slot_stat < INDEX.Total; slot_stat++) global.Inventory[# OtherSlot.Primary, slot_stat] = 0;
	}
	if (moving_state == STATES_PLAYER.machine_gun_state) moving_state = STATES_PLAYER.none_state;
	network_moving_state = moving_state;
	player_can_shoot = stats.Health_points > 0;
	CanShoot = ShootTimer <= 0;
}

if (is_local && dilatation_timer > -1) {
	dilatation_timer -= 1;
	if (dilatation_timer <= 0) {
		dilatation_timer = -1;
		global.time_step = 1;
	}
}

var bipod_mod = 1;

#region Car
// První prototyp auta používá lokální ovládání; síťová vozidla zatím neřešíme.
if (is_local && !IS_NET) {
	var car_input_allowed = !oDraw.PauseMenu && !oDraw.RespawnMenu && !global.my_console[? "active"]
		&& !instance_exists(oInventory) && !instance_exists(oBuyMenu) && !instance_exists(oChooseTeam)
		&& !instance_exists(oTerminal) && !instance_exists(oSettingsTab);
	if (stats.Health_points > 0 && car_input_allowed && keyboard_check_pressed(global.KeyBinds[| KEY.Interact])) {
		if (moving_state == STATES_PLAYER.car_state && instance_exists(car_object)) {
			// Rezerva pokryje celou hráčovu masku i při natočení; nepoložíme hráče do karoserie.
			var exit_mask_width = (sprite_get_bbox_right(mask_index) - sprite_get_bbox_left(mask_index) + 1) * abs(image_xscale);
			var exit_mask_height = (sprite_get_bbox_bottom(mask_index) - sprite_get_bbox_top(mask_index) + 1) * abs(image_yscale);
			var exit_margin = point_distance(0, 0, exit_mask_width, exit_mask_height) * 0.5 + 8;
			// Zkusíme obě strany a potom prostor před a za autem podle jeho aktuálního bounding boxu.
			var exit_positions = [
				[car_object.bbox_left - exit_margin, car_object.y],
				[car_object.bbox_right + exit_margin, car_object.y],
				[car_object.x, car_object.bbox_top - exit_margin],
				[car_object.x, car_object.bbox_bottom + exit_margin]
			];
			for (var exit_index = 0; exit_index < array_length(exit_positions); exit_index++) {
				var exit_x = exit_positions[exit_index][0];
				var exit_y = exit_positions[exit_index][1];
				// Testujeme hráčovu masku proti zdem i autům a zabráníme vystoupení mimo místnost.
				if (exit_x < exit_margin || exit_y < exit_margin
				|| exit_x > room_width - exit_margin || exit_y > room_height - exit_margin
				|| place_meeting(exit_x, exit_y, oParentTile)) continue;
				x = exit_x;
				y = exit_y;
				car_object.car_velocity = 0; // Prázdné auto po vystoupení zůstane stát.
				car_object.bounce_timer = 0;
				car_object.bounce_turn = 0;
				car_object = noone;
				moving_state = STATES_PLAYER.none_state;
				player_can_shoot = true;
				XSpeed = 0; YSpeed = 0; RelativeSpeedX = 0; RelativeSpeedY = 0;
				VelocityX = 0; VelocityY = 0; AccelX = 0; AccelY = 0;
				break; // Vystoupíme pouze jednou; pokud není volný bod, zůstaneme v autě.
			}
		} else if (moving_state == STATES_PLAYER.none_state) {
			var nearby_item = instance_nearest(x, y, oItems);
			var item_in_pickup_range = instance_exists(nearby_item) && distance_to_object(nearby_item) <= PickUpDistance;
			var nearby_car = instance_nearest(x, y, oCars);
			// Stejný dosah používá také nápověda v GUI.
			if (!item_in_pickup_range && instance_exists(nearby_car) && point_distance(x, y, nearby_car.x, nearby_car.y) <= 160) {
				car_object = nearby_car;
				moving_state = STATES_PLAYER.car_state;
			}
		}
	}
	if (moving_state == STATES_PLAYER.car_state) {
		if (!instance_exists(car_object) || stats.Health_points <= 0) {
			car_object = noone;
			moving_state = STATES_PLAYER.none_state;
			player_can_shoot = stats.Health_points > 0;
		} else {
			player_can_shoot = false; // Ovládáme auto, nikoliv zbraň ani pěší pohyb.
			if (car_input_allowed) {
				// Rozdíl kláves zajistí, že se protisměrné vstupy vzájemně zruší.
				var car_throttle = keyboard_check(global.KeyBinds[| KEY.Up]) - keyboard_check(global.KeyBinds[| KEY.Down]);
				var car_steering = keyboard_check(global.KeyBinds[| KEY.Left]) - keyboard_check(global.KeyBinds[| KEY.Right]);
				car_object.drive(car_throttle, car_steering); // Pohyb i natočení kontroluje maska samotného auta.
			}
			// Hráč sedí ve středu auta; pěší rychlosti a odstrčení nepřenášíme do jízdy.
			x = car_object.x;
			y = car_object.y;
			RotationAngle = car_object.image_angle;
			XSpeed = 0; YSpeed = 0; RelativeSpeedX = 0; RelativeSpeedY = 0;
			VelocityX = 0; VelocityY = 0; AccelX = 0; AccelY = 0;
			Moving = false;
			if (instance_exists(Legs)) Legs.image_speed = 0;
			// Stín auta aktualizujeme spolu s jeho polohou a natočením.
			if (car_object.occluder != undefined) {
				car_object.occluder.x = car_object.x;
				car_object.occluder.y = car_object.y;
				car_object.occluder.angle = car_object.image_angle;
			}
		}
	}
}
#endregion

var reload_time_scale = (global.time_step == 1) ? 1 : 0.5;
var reload_frame_step = max(0, delta_time * game_get_speed(gamespeed_fps) / 1000000) * reload_time_scale;

var current_character_seed = (IS_NET && network_id >= 0) ? network_id : global.player_character_seed;
if (character_sprite_team != stats.Team || character_sprite_seed != current_character_seed) {
	character_sprite_team = stats.Team;
	character_sprite_seed = current_character_seed;
	sprite_index = get_player_team_sprite(character_sprite_team, character_sprite_seed);
}

if (adrenaline_timer > -1) adrenaline_timer -= 1;
if (steroids_timer > -1) steroids_timer -= 1;
if (stats.Health_points <= 0) {
	adrenaline_timer = -1;
	steroids_timer = -1;
}

if(is_local){
	if(!player_can_shoot || global.my_console[? "active"] || moving_state >= STATES_PLAYER.machine_gun_state){
		InaccuracyXSpeed = 0;
		InaccuracyYSpeed = 0;
	}

	var fov_observer = id;
	if (instance_exists(oDraw) && oDraw.spectating && instance_exists(oDraw.spectate_target)) fov_observer = oDraw.spectate_target;
	var fov_weapon_id = ITEM.None;
	if (fov_observer == id) fov_weapon_id = global.Inventory[# WeaponID, INDEX.slot_id];
	else if (fov_observer.object_index == oBot) fov_weapon_id = fov_observer.WeaponID[fov_observer.WeaponPositionID];
	else if (fov_observer.object_index == oPlayer) fov_weapon_id = fov_observer.network_weapon_id;
	global.fov = (ScopeIn && fov_observer == id) ? BASE_FOV * 2.5 : BASE_FOV;
	
	if(moving_state == STATES_PLAYER.prone_state && global.Inventory[# WeaponID, INDEX.slot_grip] == ITEM.bipod){
		bipod_mod = global.ItemIndex[# global.Inventory[# WeaponID, INDEX.slot_grip], ITEMSTATS.KickBackInaccuracyMultiplier];
	}
	
	#region Running and walking input
	var can_change_move_speed = !oDraw.PauseMenu && !oDraw.RespawnMenu && !oDraw.GameEndMenu
		&& !global.my_console[? "active"]
		&& moving_state == STATES_PLAYER.none_state
		&& !shield_equip;
	var movement_key_down = keyboard_check(global.KeyBinds[| KEY.Up])
		|| keyboard_check(global.KeyBinds[| KEY.Left])
		|| keyboard_check(global.KeyBinds[| KEY.Down])
		|| keyboard_check(global.KeyBinds[| KEY.Right]);
	var run_key = real(global.KeyBinds[| KEY.Run]);
	var run_key_down = run_key == vk_lcontrol
		? keyboard_check_direct(vk_lcontrol)
		: keyboard_check(run_key);
	walking = can_change_move_speed && movement_key_down && keyboard_check(global.KeyBinds[| KEY.Walk]);
	running = can_change_move_speed && movement_key_down && !walking && stats.Stamina_points > 0 && run_key_down;
	#endregion

	if(keyboard_check(global.KeyBinds[| KEY.Scoreboard]) && instance_exists(oDraw)
	&& !oDraw.PauseMenu && !oDraw.RespawnMenu && !oDraw.GameEndMenu
	&& !instance_exists(oChooseTeam) && !instance_exists(oSettingsTab)){
		statistics_table_open();
	}else{
		statistics_table_close();
	}

	var bot_info_allowed = real(global.KeyBinds[| KEY.BotInfo]) != real(global.KeyBinds[| KEY.Walk])
		|| !movement_key_down;
	if(bot_info_allowed && keyboard_check_pressed(global.KeyBinds[| KEY.BotInfo]) && instance_exists(oCrosshair)){
		if(instance_exists(oBotTab)){
			with(oBotTab) zui_destroy();
		}else if(!global.my_console[? "active"] && instance_exists(oDraw) && !oDraw.PauseMenu && !oDraw.RespawnMenu && !oDraw.GameEndMenu){
			var info_bot = collision_point(oCrosshair.x, oCrosshair.y, oBot, true, true);
			if(instance_exists(info_bot) && info_bot.Visible && (info_bot.stats.Team == stats.Team || global.sudo)){
				var bot_tab_x = (oCrosshair.x + oCrosshair.x_offset - oDraw.ViewX) * (global.GuiW / oDraw.ViewW);
				var bot_tab_y = (oCrosshair.y + oCrosshair.y_offset - oDraw.ViewY) * (global.GuiH / oDraw.ViewH);
				with(zui_main()){
					var bot_tab = zui_create(bot_tab_x, bot_tab_y, oBotTab, -2000);
					bot_tab.target_bot = info_bot;
				}
			}
		}
	}
}

wpn_id = global.Inventory[# WeaponID, INDEX.slot_id];
if (is_local) {
	// Režim střelby potřebuje jen ovládaný hráč a až po načtení aktuální zbraně.
	shooting_mode = "Safety";
	if (wpn_id != ITEM.None && global.ItemIndex[# wpn_id, ITEMSTATS.Type] == "Weapon") {
		shooting_mode = ds_list_find_value(global.ItemIndex[# wpn_id, ITEMSTATS.ShootingMode], weapon_shooting_mode);
	}
}

#region Remote player
/* Player Object - Step Event */

if (is_remote) {
	// HP prichazeji ze serveru; dobihani zluteho pruhu je pouze lokalni animace.
    if (HPTimer > 0) HPTimer = max(0, HPTimer - global.time_step);
    if (HPTimer <= 0) {
        stats.Damage_health_points = max(stats.Health_points,
            stats.Damage_health_points - stats.Max_health_points / 100 * global.time_step);
        if (stats.Damage_health_points <= stats.Health_points) HPTimer = -1;
    }
	wpn_id = network_weapon_id;
	moving_state = network_moving_state;
	if (network_item_action_timer > -1) {
		network_item_action_timer -= global.time_step;
		if (network_item_action_timer <= 0) {
			network_item_action_timer = -1;
			network_item_use_id = network_item_use_restore_id;
		}
	}
	
	if(moving_state == STATES_PLAYER.prone_state && global.Inventory[# WeaponID, INDEX.slot_grip] == ITEM.bipod){
		bipod_mod = global.ItemIndex[# global.Inventory[# WeaponID, INDEX.slot_grip], ITEMSTATS.KickBackInaccuracyMultiplier];
	}

	if(network_shoot_timer == 0){
		create_shooting_effects(id, wpn_id);
	}
	
	if (network_shoot_timer > -1) {
	    network_shoot_timer--;
	}
	Moving = (network_bit_state & PLAYER_FLAGS.MOVING) != 0 && !oNetworkManager.round_resolved;
	Reloading = (network_bit_state & PLAYER_FLAGS.RELOADING) != 0;
	Flashed = (network_bit_state & PLAYER_FLAGS.FLASHED) != 0;
	planting = (network_bit_state & PLAYER_FLAGS.PLANTING) != 0;
	defusing = (network_bit_state & PLAYER_FLAGS.DEFUSING) != 0;
	walking = (network_bit_state & PLAYER_FLAGS.WALKING) != 0;
	running = (network_bit_state & PLAYER_FLAGS.RUNNING) != 0;
	var was_healing = Healing;
	Healing = (network_bit_state & PLAYER_FLAGS.HEALING) != 0;
	if (Healing) {
		if (!was_healing) HealingTime = 0;
		HealingItemId = ITEM.HealingKit;
		HealingTime = min(global.ItemIndex[# ITEM.HealingKit, ITEMSTATS.ReloadSpeed], HealingTime + global.time_step);
	} else if (was_healing) {
		HealingTime = -1;
		HealingItemId = ITEM.None;
	}
	if (planting) {
		planting_value = min(planting_max, planting_value + global.time_step);
	} else {
		planting_value = 0;
	}
	var remote_leg_speed = walking ? (WALK_SPD * Legs.spd) : (running ? (RUN_SPD * Legs.spd) : (1.0 * Legs.spd));
	Legs.image_speed = Moving && stats.Health_points > 0 && moving_state == STATES_PLAYER.none_state
		? (remote_leg_speed * global.time_step) : 0;
			
	if(network_shoot_timer > -1){
		Weapon.KickBackEffect = global.ItemIndex[# wpn_id, ITEMSTATS.KickBackPower];
	}
	
	
	
	if(Weapon != noone && (wpn_id != ITEM.None && (global.Inventory[# item_use_position, INDEX.slot_id] == ITEM.None || is_remote))){
		var suppressor_len = 1;
		if(network_suppressor != ITEM.None){
			suppressor_len = 1.1;
		}
		//FlashLightX = Weapon.x + lengthdir_x(WeaponDistance * suppressor_len, RotationAngle); FlashLightY = Weapon.y + lengthdir_y(WeaponDistance * suppressor_len, RotationAngle);
	}//else{
	FlashLightX = headshot_x; FlashLightY = headshot_y;
	
	
	if(FlashLight != undefined){
		FlashLight.angle = RotationAngle - flashlight_offset; FlashLight.x = FlashLightX; FlashLight.y = FlashLightY;
		FlashLight.visible = false;
	}

	var remote_reload_duration = max(1, global.ItemIndex[# wpn_id, ITEMSTATS.ReloadSpeed]);
	if (Reloading) {
		if (!remote_reload_active) {
			remote_reload_active = true;
			ReloadTime = 0;
		}
		var previous_reload_time = ReloadTime;
		ReloadTime = min(remote_reload_duration, ReloadTime + reload_frame_step);
		if (wpn_id != ITEM.None && previous_reload_time < remote_reload_duration * .5 && ReloadTime >= remote_reload_duration * .5) {
			play_sound(x, y, snd_Reload);
		}
		ReloadTimer = max(0, remote_reload_duration - ReloadTime);
		if (wpn_id != ITEM.None && ReloadTimer == 0 && global.ItemIndex[# wpn_id, ITEMSTATS.BaseDurability] == 1) {
			ReloadTime = 0;
		}
	} else {
		remote_reload_active = false;
		ReloadTime = 0;
		ReloadTimer = -1;
	}
	
    x = lerp(x, target_x, INTERPOLATION_SPD);
    y = lerp(y, target_y, INTERPOLATION_SPD);
	var remote_rotation_delta = ((target_direction - RotationAngle + 540) mod 360) - 180;
	RotationAngle = (RotationAngle + remote_rotation_delta * INTERPOLATION_SPD + 360) mod 360;
	crosshair_x = lerp(crosshair_x, x + network_aim_dx, INTERPOLATION_SPD);
	crosshair_y = lerp(crosshair_y, y + network_aim_dy, INTERPOLATION_SPD);
	Weapon.KickBackEffect = max(0, Weapon.KickBackEffect - 1);
	KickBackAngle = random_range(-Weapon.KickBackEffect, Weapon.KickBackEffect);

	// Všechny čtyři hitboxy vznikají jednou v Create; deaktivovaný hitbox není zničený.

	var remote_is_prone = moving_state == STATES_PLAYER.prone_state;
	LegHB.visible = remote_is_prone;
	if (instance_exists(Legs)) {
		Legs.visible = !remote_is_prone;
	}
	WX = remote_is_prone ? 64 : 8;
	WY = remote_is_prone ? 64 : 8;

	Weapon.x = x + lengthdir_x(WX, RotationAngle) - lengthdir_x(Weapon.KickBackEffect, RotationAngle);
	Weapon.y = y + lengthdir_y(WY, RotationAngle) - lengthdir_y(Weapon.KickBackEffect, RotationAngle);
	Weapon.image_angle = RotationAngle + KickBackAngle * .5;
	
}

#endregion

if (instance_exists(oDraw) && stats.Health_points > 0){
	
	#region Bomb region
	can_plant = is_local
		&& stats.Team == TEAM.TERRORIST
		&& position_in_bomb_area(x, y);
	#endregion

	#region Shield
	if(global.ItemIndex[# wpn_id, ITEMSTATS.Type] == "Shield"){
		shield_equip = true;	
		Shield.image_index = 1;
	}else{
		shield_equip = false;
		Shield.image_index = 0;
	}
	#endregion

	var equipped_use_item_id = is_remote ? network_item_use_id : global.Inventory[# item_use_position, INDEX.slot_id];
	if (!is_remote && Healing && HealingItemId != ITEM.None) {
		equipped_use_item_id = HealingItemId;
	}

	#region Weapon texture
	var weapon_index = global.ItemIndex[# wpn_id, ITEMSTATS.AmmoSpriteID] + 1;		
	Weapon.image_index = wpn_id != ITEM.None ? weapon_index : 0;		
	if(equipped_use_item_id != ITEM.None || shield_equip == true){ Weapon.image_index = 0; }
	WeaponDistance = get_weapon_muzzle_distance(Weapon.sprite_index, Weapon.image_index) * Weapon.image_xscale;
	#endregion

	#region Player texture
	
	if(equipped_use_item_id == ITEM.None && stats.Health_points > 0 && shield_equip == false){
		switch(global.ItemIndex[# wpn_id, ITEMSTATS.WeaponTypeClass]){
			
			case WEAPON_CLASS.ASSAULT_RIFLE:
			case WEAPON_CLASS.SUBMACHINE_GUN:
			case WEAPON_CLASS.SNIPER_RIFLE:
			case WEAPON_CLASS.SHOTGUN:
			case WEAPON_CLASS.MISSILE:
				if(moving_state == STATES_PLAYER.prone_state){
					apply_prone_texture();
				}else{
					apply_weapon_texture(TEXTURES.assault_rifle, HITBOX.BodyAR, HITBOX.ArmAR);
				}
			break;
	
			case WEAPON_CLASS.PISTOL:
				if(moving_state == STATES_PLAYER.prone_state){
					apply_prone_texture();
				}else{
					apply_weapon_texture(TEXTURES.pistol, HITBOX.BodyPistol, HITBOX.ArmPistol);
				}
			break;
			
			#region Machine gun texture
			case WEAPON_CLASS.MACHINE_GUN:
				HeadHB.image_index = HITBOX.Head;
				BodyHB.image_index = HITBOX.BodyNoWeapon;
				if(Flashed == false){
					if!(ReloadTime >= global.ItemIndex[#wpn_id, ITEMSTATS.ReloadSpeed]*.95){
						image_index = TEXTURES.no_weapon;
						BodyHB.image_index = HITBOX.BodyAR;
						ArmHB.image_index = HITBOX.ArmNoWeapon;
					}else{
						image_index = TEXTURES.reload;
						ArmHB.image_index = HITBOX.ArmThrowReload;
					}
				}else{
					image_index = TEXTURES.flashed_no_weapon;
					ArmHB.image_index = HITBOX.ArmFlashedNoWeapon;
					HeadHB.image_index = HITBOX.HeadFlashed;
					BodyHB.image_index = HITBOX.BodyFlashedNoWeapon;
				}
				
				WeaponDistance = 150;
			break;
			#endregion
				
			#region Knife texture
			case WEAPON_CLASS.KNIFE:
				if!(moving_state == STATES_PLAYER.prone_state){
					HeadHB.image_index = HITBOX.Head;
					if(Flashed == false){
						if(knife_attack_timer == -1){
							image_index = TEXTURES.no_weapon;
							ArmHB.image_index = HITBOX.ArmNoWeapon;
							BodyHB.image_index = HITBOX.BodyNoWeapon;
						}else{
							image_index = TEXTURES.knife_attack;
							ArmHB.image_index = HITBOX.ArmKnife;
							BodyHB.image_index = HITBOX.BodyThrowReload;
						}
					}else{
						image_index = TEXTURES.flashed_no_weapon;
						ArmHB.image_index = HITBOX.ArmFlashedNoWeapon;
						HeadHB.image_index = HITBOX.HeadFlashed;
						BodyHB.image_index = HITBOX.BodyFlashedNoWeapon;
					}
				}else{
					HeadHB.image_index = HITBOX.HeadProne;
					BodyHB.image_index = HITBOX.BodyProne;
					if(Flashed == false){
						if(knife_attack_timer == -1){
							anim_base = TEXTURES.prone;
							ArmHB.image_index = HITBOX.ArmProne;
						}else{
							anim_base = TEXTURES.knife_prone;
							ArmHB.image_index = HITBOX.ArmProneKnife;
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
					
					#region Leg animation mechanics
					if(Moving){
					    moving_timer -= global.time_step;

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
					#endregion
				}
				
				WeaponDistance = 0;
			break;
			#endregion

			#region Default texture
			default:
				if(moving_state != STATES_PLAYER.prone_state){
					HeadHB.image_index = HITBOX.Head;
					BodyHB.image_index = HITBOX.BodyNoWeapon;
					ArmHB.image_index = HITBOX.ArmNoWeapon;
					image_index = TEXTURES.no_weapon;
					if(Flashed == true){
						image_index = TEXTURES.flashed_no_weapon;
						ArmHB.image_index = HITBOX.ArmFlashedNoWeapon;
						HeadHB.image_index = HITBOX.HeadFlashed;
						BodyHB.image_index = HITBOX.BodyFlashedNoWeapon;
					}
			}else{
				HeadHB.image_index = HITBOX.HeadProne;
				BodyHB.image_index = HITBOX.BodyProne;
				if(Flashed == false){
				    anim_base = TEXTURES.prone;
				    ArmHB.image_index = HITBOX.ArmProne;
				}else{
				    anim_base = TEXTURES.flashed_prone;
				    ArmHB.image_index = HITBOX.ArmProneFlashed;
				}
			
				if(anim_base != prev_anim_base){
				    image_index = anim_base;
				    LegHB.image_index = HITBOX.LegProne;
				    prev_anim_base = anim_base;
				}
					
				#region Leg animation mechanics
				if(Moving){
				    moving_timer -= global.time_step;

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
				#endregion
					
			}
				
			break;
			#endregion
			
		}
	}else{
			
		#region No weapon texture
		if(moving_state != STATES_PLAYER.prone_state){
			HeadHB.image_index = HITBOX.Head;
			BodyHB.image_index = HITBOX.BodyNoWeapon;
			if(Flashed == false){
				if(throwing_grenade()){
					image_index = TEXTURES.grenade_throw;
					BodyHB.image_index = HITBOX.BodyThrowReload;
					ArmHB.image_index = HITBOX.ArmThrowReload;
				}else{
					image_index = TEXTURES.no_weapon;
					ArmHB.image_index = HITBOX.ArmNoWeapon;
				}
			}else{
				image_index = TEXTURES.flashed_no_weapon;
				ArmHB.image_index = HITBOX.ArmFlashedNoWeapon;
				BodyHB.image_index = HITBOX.BodyFlashedNoWeapon;
			}
		}else{
			HeadHB.image_index = HITBOX.HeadProne;
			BodyHB.image_index = HITBOX.BodyProne;
			if(Flashed == false){
			    if(throwing_grenade()){
			        anim_base = TEXTURES.grenade_prone;
			        ArmHB.image_index = HITBOX.ArmProneGrenade;
			    }else{
			        anim_base = TEXTURES.prone;
			        ArmHB.image_index = HITBOX.ArmProne;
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
					
			#region Leg animation mechanics
			if(Moving){
			    moving_timer -= global.time_step;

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
			#endregion
					
		}
		#endregion
			
	}
	#endregion

	#region Defusing
	if (is_local) {
		var was_defusing = defusing;
		var planted_bomb = instance_find(oBomb, 0);
		var common_interaction_allowed = !oDraw.PauseMenu && !oDraw.RespawnMenu && !oDraw.GameEndMenu
			&& !global.my_console[? "active"]
			&& stats.Team == TEAM.POLICE
			&& stats.Health_points > 0
			&& !Healing
			&& !planting
			&& !planting_pending
			&& !Reloading;
		var can_defuse_bomb = common_interaction_allowed
			&& instance_exists(planted_bomb)
			&& global.bomb_planted
			&& point_distance(x, y, planted_bomb.x, planted_bomb.y) <= HOSTAGE_RANGE / 2;

		if (defusing_target != DEFUSE_TARGET.HOSTAGE
		|| !instance_exists(defusing_hostage)
		|| defusing_hostage.rescuing) {
			defusing_hostage = find_nearest_available_hostage(x, y);
		}
		var can_take_hostage = common_interaction_allowed
			&& instance_exists(defusing_hostage)
			&& !defusing_hostage.rescuing
			&& point_distance(x, y, defusing_hostage.x, defusing_hostage.y) <= HOSTAGE_RANGE;

		var requested_target = DEFUSE_TARGET.NONE;
		if (can_defuse_bomb && keyboard_check(global.KeyBinds[| KEY.Defuse])) {
			requested_target = DEFUSE_TARGET.BOMB;
		} else if (can_take_hostage && keyboard_check(global.KeyBinds[| KEY.HostageTake])) {
			requested_target = DEFUSE_TARGET.HOSTAGE;
		}

		if (requested_target != defusing_target) {
			defusing_time = 0;
		}
		defusing_target = requested_target;
		
		defusing = defusing_target != DEFUSE_TARGET.NONE;

		if (defusing) {
			if (defusing_target == DEFUSE_TARGET.BOMB) {
				var has_defuse_kit = find_item(ITEM.defuse_kit) != -1;
				defusing_max = DEFUSE_TIME * (has_defuse_kit ? 1 : 2);
			} else {
				defusing_max = DEFUSE_TIME;
			}
			CanShoot = false;
			player_can_shoot = false;
			Moving = false;
			RelativeSpeedX = 0;
			RelativeSpeedY = 0;
			XSpeed = 0;
			YSpeed = 0;
			Legs.image_speed = 0;

			if (!IS_NET) {
				
				if(defusing_time <= 1){
					play_sound(x, y, snd_Defusing);		
				}
				defusing_time = min(defusing_max, defusing_time + global.time_step);
				if (defusing_time >= defusing_max) {
					defusing = false;
					defusing_time = 0;
					if (defusing_target == DEFUSE_TARGET.HOSTAGE) {
						if (instance_exists(defusing_hostage)) {
							defusing_hostage.rescuing = true;
							defusing_hostage.rescuing_player = id;
						}
						CanShoot = ShootTimer <= 0;
						player_can_shoot = true;
					} else {
						if (instance_exists(oGameController)) {
							oGameController.bomb_defused = true;
						}
						global.bomb_planted = false;
						global.bomb_timer = 0;
						global.bomb_planter_pid = -1;
						with (oBomb) instance_destroy();
						round_end("Win", TEAM.POLICE);
					}
					defusing_target = DEFUSE_TARGET.NONE;
				}
			}
		} else {
			defusing_time = 0;
			defusing_target = DEFUSE_TARGET.NONE;
			if (was_defusing) {
				CanShoot = ShootTimer <= 0;
				player_can_shoot = true;
			}
		}
	}
	#endregion
			
	if(!oDraw.RespawnMenu && (!oDraw.PauseMenu || IS_NET)){
	
		if(is_local == true){
			var gameplay_input_allowed = !oDraw.PauseMenu && !oDraw.GameEndMenu && !global.my_console[? "active"] && (!IS_NET || !oNetworkManager.round_resolved);
			// Konzole blokuje vstupy docasne; nesmi trvale vypnout ovladani po zavreni.
			if (oDraw.PauseMenu || oDraw.GameEndMenu || (IS_NET && oNetworkManager.round_resolved)) player_can_shoot = false;

			
			
			#region Timers and variables
			stats.Health_points = clamp(stats.Health_points, -1, stats.Max_health_points);
			stats.Damage_health_points = clamp(stats.Damage_health_points, 1, stats.Max_health_points);
			stats.Stamina_points = clamp(stats.Stamina_points, 0, player_max_stamina);
			stats.Damage_stamina_points = clamp(stats.Damage_stamina_points, 0, player_max_stamina);
			ShootTimer = max(ShootTimer, -1);
			if(HPTimer > 0){HPTimer = max(0, HPTimer - global.time_step);}
			if(StaminaTimer > 0){StaminaTimer = max(0, StaminaTimer - global.time_step);}
			if(HPHealingTimer > -1){HPHealingTimer = max(-1, HPHealingTimer - global.time_step);}
			if(StaminaHealingTimer > -1){StaminaHealingTimer = max(-1, StaminaHealingTimer - global.time_step);}
			if(knife_attack_timer > -1){knife_attack_timer -= global.time_step;}
			if(player_can_shoot == false){RelativeSpeedX = 0; RelativeSpeedY = 0; XSpeed = 0; YSpeed = 0; Moving = false; Legs.image_speed = 0;}
			if(global.Inventory[# item_use_position, INDEX.slot_id] != ITEM.None && Reloading){Reloading = false; ReloadTime = 0;}
			if(item_equip_timer > -1){
				item_equip_timer -= global.time_step;
				if(input_check(global.KeyBinds[| KEY.UseItem])){
					item_equip_timer = max(item_equip_timer, 0);
				}
			}
			if(ScopeInaccuracyTimer > -1){ScopeInaccuracyTimer -= global.time_step;}
			if(EquippedGrenadeTimer > -1){EquippedGrenadeTimer -= global.time_step;}
			if(near_explosion_timer > -1){near_explosion_timer -= global.time_step;}
			if (shooting_reset_timer > 0) {
				shooting_reset_timer = max(0, shooting_reset_timer - global.time_step);
			} else if (shooting_reset_timer == 0) {
				shooting_reset_timer = -1;
			}
			if(burst_fire_timer > -1){burst_fire_timer -= global.time_step;}
			if(ShootTimer > -1){ShootTimer -= global.time_step;}
			if(ShootTimer <= 0){CanShoot = true;}
			if(kick_back_timer > -1){kick_back_timer = max(-1, kick_back_timer - global.time_step);}
			// Nula čeká na dokončení přepnutí; desetinný timer ji nesmí přeskočit.
			if(equip_timer > 0){
				var equip_step = min(equip_timer, global.time_step == 1 ? 1 : 0.5);
				equip_time += equip_step;
				equip_timer = max(0, equip_timer - equip_step);
			}
			if(ReloadTimer > 0){ReloadTimer = max(0, ReloadTimer - reload_frame_step);}
			ReloadTimer = clamp(ReloadTimer, -1, global.ItemIndex[# wpn_id, ITEMSTATS.ReloadSpeed]); ///Kvůli problémum s bullet time efektem
			
			if (stats.Health_points > 0 && (FlashedAlpha > 0.075 || near_explosion_timer > -1)) {
				muffled_sounds = MUFFLE_VALUE;
				if (!audio_is_playing(snd_EarRing)) audio_play_sound(snd_EarRing, 0, false);
			} else {
				muffled_sounds = 1;
				audio_stop_sound(snd_EarRing);
			}
	
			if(HPTimer == 0){
				var points = stats.Health_points;
			    if(stats.Damage_health_points > points){
			        stats.Damage_health_points -= max(player_max_hp/100, .25);
			    }else{ HPTimer = -1;}
			}
	
			if(StaminaTimer == 0){
				var points = stats.Stamina_points - attack_damage;
			    if(stats.Damage_health_points > points){
			        stats.Damage_health_points -= max(player_max_stamina/100, .25);
			    }else{ StaminaTimer = -1;}
			}
	
			if(!IS_NET && HPHealingTimer == -1){
				if(HPTimer == -1){
					if(stats.Health_points >= 0 && stats.Health_points < stats.Max_health_points){
						if(global.healing == true){
							var HealingPower = BaseHealingPower;
							stats.Health_points += HealingPower;	
							stats.Damage_health_points = stats.Health_points;
							HPHealingTimer = HealingTimer;
						}
					}
				}
			}	
	
			if(StaminaHealingTimer == -1){
				if(stats.Stamina_points >= 0 && stats.Stamina_points < player_max_stamina){
					var stamina_healing_power = round(player_max_stamina/50);
					if(moving_state == STATES_PLAYER.prone_state){
						stamina_healing_power = round(player_max_stamina/10);
					}
					if(stats.Stamina_points <= player_max_stamina - stamina_healing_power){
						stats.Stamina_points += stamina_healing_power;
					}else{
						stats.Stamina_points += (player_max_stamina - stats.Stamina_points);
					}
					stats.Damage_stamina_points = stats.Stamina_points;
					StaminaHealingTimer = HealingTimer;
				}
			}	
	
			if(instance_exists(oBulletTracer)){
				var BulletTracerNearby = instance_nearest(x, y, oBulletTracer);
				if(BulletTracerNearby.stats.Object != noone){
						if(BulletTracerNearby.stats.Object != id && !BulletTracerNearby.near_miss_played && distance_to_object(BulletTracerNearby) <= 64){
							BulletTracerNearby.near_miss_played = true;
						play_sound(BulletTracerNearby.x, BulletTracerNearby.y, choose(snd_BulletTor1, snd_BulletTor2, snd_BulletTor3));	
					}
				}
			}
			#endregion
			
			#region Bot selection and command
			if(array_length(command) < 4){
				command = array_create(4, -1);
			}

			if(gameplay_input_allowed && keyboard_check_pressed(global.KeyBinds[| KEY.SelectBot])){
			    ds_list_clear(bot_select_list);


			    var bot_count = collision_circle_list(
			        x,
			        y,
			        BOT_SELECT_RADIUS,
			        oBot,
			        false,
			        false,
			        bot_select_list,
			        true
			    );

			    // Keep only living bots from the player's stats.Team.
			    for(var i = bot_count - 1; i >= 0; i--){
			        var bot = bot_select_list[| i];
			        if(!instance_exists(bot) || bot.stats.Team != stats.Team || bot.stats.Health_points <= 0){
			            ds_list_delete(bot_select_list, i);
			        }
			    }
				
				bot_count = ds_list_size(bot_select_list);
				
			    if(bot_count > 0){
			        bot_select_index++;
			        if(bot_select_index >= bot_count){ bot_select_index = 0; }

			        selected_bot = bot_select_list[| bot_select_index];
			    }else{
			        selected_bot = noone;
			        bot_select_index = -1;
			    }
			}
			
			if(!instance_exists(selected_bot)){
			    selected_bot = noone;
			    bot_select_index = -1;
			}else if(selected_bot.stats.Team != stats.Team || selected_bot.stats.Health_points <= 0){
			    selected_bot = noone;
			    bot_select_index = -1;
			}
			
			if(gameplay_input_allowed && keyboard_check_pressed(global.KeyBinds[| KEY.CommandBot])){
			    if(selected_bot != noone){
					command[0] = oCrosshair.x;
					command[1] = oCrosshair.y;
					command[2] = 0.1;
					command[3] = 5 * game_get_speed(gamespeed_fps);
					command_network_bot(selected_bot, command[0], command[1]);
			    }
			}
			
			if(command[0] != -1 && command[3] > -1){
				command[3] -= global.time_step;
				if(command[3] <= 0){
					command = array_create(array_length(command), -1);
				}
			}

			if(command[0] != -1 && command[2] > 0){
				command[2] = min(command[2] + .01, 1);	
			}
			#endregion
	
			#region Hidden flag
			var hidden_in_grass = place_meeting(x, y, oGrass);
			hidden = point_in_grenade_smoke(x, y) || hidden_in_grass;
			#endregion
	
	
			#region Legs animation
			var leg_movement_speed = walking ? (WALK_SPD * Legs.spd) : (running ? (RUN_SPD * Legs.spd) : (1.0 * Legs.spd));
			Legs.image_speed = (global.my_console[? "active"] || moving_state == STATES_PLAYER.prone_state || moving_state == STATES_PLAYER.machine_gun_state ||
			moving_state == STATES_PLAYER.mortar_state || instance_exists(oInventory) || Moving == false) ? 0 : (global.time_step == 1 ? leg_movement_speed : leg_movement_speed * 0.5);
			#endregion
	
			#region Scope attachments
			switch(global.Inventory[# WeaponID, INDEX.slot_scope]){
				case ITEM.two_scope:player_has_scope = 0;break;
				case ITEM.red_dot_scope:player_has_scope = 1;break;
				default:player_has_scope = -1;break;
			}
			#endregion
	
			#region Camera shake
			var gun_cs_freq = 0;
			var gun_cs_amp = 0;
			var aimpunch_cs_freq = 0;
			var aimpunch_cs_amp = 0;
			var explosion_cs_freq = 0;
			var explosion_cs_amp = 0;
			var low_hp_cs_freq = 0;
			var low_hp_cs_amp = 0;
			var low_stamina_cs_freq = 0;
			var low_stamina_cs_amp = 0;
			if(oDraw.RespawnMenu == false && oDraw.PauseMenu == false && stats.Health_points > 0 && global.ViewShake == true){
		
				#region Camera shake variables
				var LowStaminaViewAngleFrequency = 0;
				var PlayerVelocity = sqrt(power(XSpeed, 2) + power(YSpeed, 2)) * 1000000 / max(delta_time, 1);
				var rotation_increment = 0;
				var max_rotation = 0;	
				var LowHPViewAngleFrequency = 0;
				var ExplosionViewAngleFrequency = 0;
				var AimPunchStrength = 2;
				var ViewAngleAmplitude = 0;
				var ViewAngleDamping = 0.98;
				var ViewAngleCurrent = 0;
				var GunViewAngleFrequency = 0;
				var AimPunchViewAngleFrequency = 0;
				#endregion
		
				#region Camera shake using camera angle
		
					#region Knife camera shake
					if(knife_attack_timer >= global.ItemIndex[# wpn_id, ITEMSTATS.ReloadSpeed] * .5){
						gun_cs_freq = global.ItemIndex[#wpn_id, ITEMSTATS.CrosshairShake];
						gun_cs_amp = global.ItemIndex[#wpn_id, ITEMSTATS.CrosshairShake];
					    ViewAngleAmplitude += global.ItemIndex[#wpn_id, ITEMSTATS.CameraShake];
					    GunViewAngleFrequency = global.ItemIndex[#wpn_id, ITEMSTATS.CameraShake];
					}
					#endregion
		
					#region Low stamina camera shake
					if(stats.Stamina_points <= player_max_stamina * .75){
						low_stamina_cs_freq = min(10 * (player_max_hp/stats.Health_points), 50);
						low_hp_cs_amp = 1;
						LowStaminaViewAngleFrequency = 5 - ((stats.Stamina_points/player_max_stamina));
						ViewAngleAmplitude += .5 * (stats.Stamina_points/player_max_stamina);
					}
					#endregion
		
					#region Gun camera shake
					if (CanShoot == false && ShootTimer >= global.ItemIndex[#wpn_id, ITEMSTATS.ShootTimer]/2) {
						gun_cs_freq = global.ItemIndex[#wpn_id, ITEMSTATS.CrosshairShake] * bipod_mod;
						gun_cs_amp = global.ItemIndex[#wpn_id, ITEMSTATS.CrosshairShake] * bipod_mod;
					    ViewAngleAmplitude += global.ItemIndex[#wpn_id, ITEMSTATS.CameraShake] * bipod_mod;
					    GunViewAngleFrequency = global.ItemIndex[#wpn_id, ITEMSTATS.CameraShake] * bipod_mod;
					}
					#endregion
		
					#region Aimpunch camera shake
					if(AimPunchTimer > -1){
						aimpunch_cs_freq = AimPunchStrength * 2 * AimPunchMultiplier + AimPunchTimer * .25;
						aimpunch_cs_amp = AimPunchStrength*4 * AimPunchMultiplier + AimPunchTimer * AimPunchMultiplier;
						ViewAngleAmplitude += AimPunchStrength * AimPunchMultiplier;
						AimPunchViewAngleFrequency = AimPunchStrength*.5 * AimPunchMultiplier;
					}
					#endregion
		
					#region Explosion camera shake
					if (stats.Health_points > 0 && !death_handled) {
						var explosion = instance_nearest(x, y, oExplosion);
						if (instance_exists(explosion) && explosion.alarm[1] > explosion.explosion_timer * .75) {
							var max_dist = 512;
							var explosion_dist = distance_to_object(explosion);
							if (explosion_dist <= max_dist) {
								var proximity = 1 - explosion_dist / max_dist;
								if (near_explosion_timer <= -1) {
									var max_time = 4 * game_get_speed(gamespeed_fps);
									var min_time = 0.25 * game_get_speed(gamespeed_fps);
									near_explosion_timer = lerp(min_time, max_time, sqr(proximity));
								}
								var shake = max(10 * proximity, 5);
								explosion_cs_freq = shake;
								explosion_cs_amp = shake;
								ViewAngleAmplitude += shake;
								ExplosionViewAngleFrequency = 1;
							}
						}
					}
					#endregion
		
					#region Low health camera shake
					if(stats.Health_points <= round(player_max_hp/3)){
						low_hp_cs_freq = min(10 * (player_max_hp/stats.Health_points), 50);
						low_hp_cs_amp = min(1 * (player_max_hp/stats.Health_points), 20);
						ViewAngleAmplitude += 0.5;
						LowHPViewAngleFrequency = 75;
					}
					#endregion
			
		
					#region Final calculation
					var ViewAngleFrequency = GunViewAngleFrequency + AimPunchViewAngleFrequency + ExplosionViewAngleFrequency + LowHPViewAngleFrequency + LowStaminaViewAngleFrequency;
					ViewAngleAmplitude *= ViewAngleDamping;
		
					if (ViewAngleAmplitude > 0.01) {
					    ViewAngleCurrent = ViewAngleAmplitude * sin(degtorad(current_time * ViewAngleFrequency));
					}else{
						ViewAngleFrequency = 0;
					    ViewAngleAmplitude = 0;
					    ViewAngleCurrent = 0;
					}
					#endregion
		
				#endregion
		
				#region Camera shake using camera position
				if(CanShoot == false && ShootTimer >= global.ItemIndex[#wpn_id, ITEMSTATS.ShootTimer]/2){
					if(ViewShake == false){
						ViewShakeMagnitude = choose(
													-global.ItemIndex[#wpn_id, ITEMSTATS.CrosshairShake], 
													global.ItemIndex[#wpn_id, ITEMSTATS.CrosshairShake]
											);
						ViewShakeTimer = global.ItemIndex[#wpn_id, ITEMSTATS.ShootTimer];
						ViewShake = true;
					}
				}
		
				if (ViewShake == true){ 
				   ViewShakeTimer -= 1; 
				   ViewShakeValuePower = lerp(ViewShakeValuePower, ViewShakeMagnitude, 0.75); 

				   if (ViewShakeTimer <= 0){ 
				      ViewShakeMagnitude -= 1; 

				      if (ViewShakeMagnitude <= 0){ 
						  ViewShakeMagnitude = 0;
				         ViewShake = false; 
				      } 
				   } 
				}else{
					ViewShakeValuePower = lerp(ViewShakeValuePower, 0, 0.75);
				}
				#endregion
		
				#region Final formula
				if (abs(ViewShakeValuePower) < 1) {
				    ViewShakeValuePower = 0;
				}
				ViewAngle = ViewAngleCurrent;
				camera_set_view_angle(CAM, ViewAngle);
                // Pozicni otres aplikuje oCamera az v End Step, oddelene od mireni.
				#endregion
		
				#region Moving camera shake (different approach)
				if (player_can_shoot == true && !global.my_console[? "active"]) {
					rotation_increment = PlayerVelocity/5000;
					max_rotation = PlayerVelocity/750;
					if(moving_state == STATES_PLAYER.none_state || moving_state == STATES_PLAYER.prone_state){
						if (keyboard_check(ord("A"))) {
							if (rotation_target > -max_rotation && rotation_direction == 1) {
								rotation_target -= rotation_increment;
								if (rotation_target <= -max_rotation) {
									rotation_direction = -1;
								}
							} else {
								rotation_target += rotation_increment;
								if (rotation_target >= max_rotation) {
									rotation_direction = 1;
								}
							}
						} else if (keyboard_check(ord("D"))) {
							if (rotation_target < max_rotation && rotation_direction == 1) {
								rotation_target += rotation_increment;
								if (rotation_target >= max_rotation) {
									rotation_direction = -1;
								}
							} else {
								rotation_target -= rotation_increment;
								if (rotation_target <= -max_rotation) {
									rotation_direction = 1;
								}
							}
						} else if (keyboard_check(ord("W"))) {
							if (rotation_target > -max_rotation && rotation_direction == 1) {
								rotation_target -= rotation_increment;
								if (rotation_target <= -max_rotation) {
									rotation_direction = -1;
								}
							} else {
								rotation_target += rotation_increment;
								if (rotation_target >= max_rotation) {
									rotation_direction = 1;
								}
							}
						} else if (keyboard_check(ord(" s"))) {
							if (rotation_target < max_rotation && rotation_direction == 1) {
								rotation_target += rotation_increment;
								if (rotation_target >= max_rotation) {
									rotation_direction = -1;
								}
							} else {
								rotation_target -= rotation_increment;
								if (rotation_target <= -max_rotation) {
									rotation_direction = 1;
								}
							}
						} 
					}
			
					if(Moving == false){
						rotation_target = 0;
					}

					// Smooth rotation transition
					rotation_angle = lerp(rotation_angle, rotation_target, .5);
					camera_set_view_angle(view_camera[0], camera_get_view_angle(view_camera[0]) + rotation_angle);
				}
				#endregion
		
			}
		
			// Stejne poradi efektu v obou polich: zbran, aim punch, vybuch, nizke HP.
			cs_freq[0] = gun_cs_freq;
			cs_amp[0] = gun_cs_amp;
			cs_freq[1] = aimpunch_cs_freq;
			cs_amp[1] = aimpunch_cs_amp;
			cs_freq[2] = explosion_cs_freq;
			cs_amp[2] = explosion_cs_amp;
			cs_freq[3] = low_hp_cs_freq;
			cs_amp[3] = low_hp_cs_amp;
			#endregion

			#region Flashlight
			if(Weapon != noone && (wpn_id != ITEM.None && global.Inventory[# item_use_position, INDEX.slot_id] == ITEM.None)){
				var suppressor_len = 1;
				if(global.Inventory[# WeaponID, INDEX.slot_suppressor] != ITEM.None){
					suppressor_len = 1.1;
				}
				//FlashLightX = Weapon.x + lengthdir_x(WeaponDistance * suppressor_len, RotationAngle); FlashLightY = Weapon.y + lengthdir_y(WeaponDistance * suppressor_len, RotationAngle);
			}//else{
			FlashLightX = headshot_x; FlashLightY = headshot_y;//FlashLightX = x; FlashLightY = y;
			//}
			if(FlashLight != undefined){
				FlashLight.angle = RotationAngle - flashlight_offset; FlashLight.x = FlashLightX; FlashLight.y = FlashLightY;
			}
			Weapon.FlashLightX = FlashLightX; Weapon.FlashLightY = FlashLightY;

			#endregion
	
			#region Knife texture
			if (WeaponID != OtherSlot.Knife || global.Inventory[# item_use_position, INDEX.slot_id] != ITEM.None) {
				Knife.image_index = 0;
			} else {
				Knife.image_index = (wpn_id == ITEM.steel_knife) ? 1 : 0;
			}
			#endregion
	
			#region Shooting mode
			var Shoot = -1;
	
			if(gameplay_input_allowed && keyboard_check_pressed(global.KeyBinds[| KEY.ChangeMode]) && shooting == false){
				var list_size = ds_list_size(global.ItemIndex[#wpn_id, ITEMSTATS.ShootingMode]);
				if(weapon_shooting_mode < list_size){ weapon_shooting_mode = (weapon_shooting_mode + 1) % list_size; }
			}
	
			if(shooting_mode == "Auto"){	
				if(KickBack > 1){ 
					KickBackTime = round(.08 * game_get_speed(gamespeed_fps) * global.ItemIndex[#wpn_id, ITEMSTATS.KBResetMultiplier]);
				}else{
					KickBackTime = round(.5 * game_get_speed(gamespeed_fps) * global.ItemIndex[#wpn_id, ITEMSTATS.KBResetMultiplier]);
				}
				Shoot = input_check(global.KeyBinds[| KEY.ShootMouse]);
				if(input_check(global.KeyBinds[| KEY.ShootMouse], false, true) || (global.Inventory[# WeaponID, INDEX.slot_ammo] <= 0 && shooting == true)){
					kick_back_timer = KickBackTime; shooting = false; crosshair_position[0] = oCrosshair.x; crosshair_position[1] = oCrosshair.y;
				}
			}else if(shooting_mode == "Semi" || shooting_mode == "Burst"){
				KickBackTime = round(.25 * game_get_speed(gamespeed_fps) * global.ItemIndex[#wpn_id, ITEMSTATS.KBResetMultiplier]);
				Shoot = input_check(global.KeyBinds[| KEY.ShootMouse], true);
				/* Jelikož se při auto modu vždycky resetne "shooting" na false po tom co hráč releasne tlačítko na střílení, musel jsem přidat "shooting_reset_timer" */
				if(input_check(global.KeyBinds[| KEY.ShootMouse], false, false) && shooting_reset_timer == -1){
					shooting_reset_timer = KickBackTime;
				}
				if((input_check(global.KeyBinds[| KEY.ShootMouse], false, true) && global.Inventory[# WeaponID, INDEX.slot_ammo] > 0) || (global.Inventory[# WeaponID, INDEX.slot_ammo] <= 0 && shooting == true && shooting_reset_timer == -1)){
					shooting_reset_timer = KickBackTime; kick_back_timer = KickBackTime; crosshair_position[0] = oCrosshair.x; crosshair_position[1] = oCrosshair.y;
				}
				
				if(shooting_reset_timer == 0){ shooting = false; }
			}
	
			#endregion	
	
			#region Burst fire
			var adaptive = 
			has_attachment(ITEM.adaptive_chambering, INDEX.slot_barrel) 
			? global.ItemIndex[#global.Inventory[# WeaponID, INDEX.slot_barrel], ITEMSTATS.ShootTimer] : 1;								
			if (burst_fire == true) {
				if (burst_fire_timer <= 0) {
					if (burst_shots_fired < burst_shot_limit) {		
						ShootTimer = global.ItemIndex[# wpn_id, ITEMSTATS.ShootTimer] * adaptive;
						player_shooting();		
						Weapon.KickBackEffect = global.ItemIndex[#wpn_id, ITEMSTATS.KickBackPower];
						KickBackAngle = random_range(-Weapon.KickBackEffect, Weapon.KickBackEffect);
						curve_x = curve_peak_x;
						RotationAngle = (RotationAngle + clamp(KickBackAngle, -45, 45) + 360) mod 360;
						KickBack ++;
						global.Inventory[# WeaponID, INDEX.slot_ammo] --;
						CanShoot = false;
						burst_shots_fired++;
						burst_fire_timer = max(ShootTimer/2, 5);
					} else {
						burst_fire = false;
					}
				}
			}
			#endregion

			#region Shooting
			if!(global.ItemIndex[# wpn_id, ITEMSTATS.MaxAmmo] == -1){
				if(wpn_id != ITEM.None && global.Inventory[# item_use_position, INDEX.slot_id] == ITEM.None && moving_state != STATES_PLAYER.mortar_state && item_equip_timer == -1){
					if (player_can_shoot == true && !global.my_console[? "active"]) {
						if(input_check(global.KeyBinds[| KEY.ShootMouse], true, false) && global.Inventory[# WeaponID, INDEX.slot_ammo] <= 0){
							play_sound(x, y, snd_empty_magazine);
						}
					    if(Shoot == 1 && (Reloading == false || (Reloading == true && global.ItemIndex[# wpn_id, ITEMSTATS.BaseDurability] == 1))){
				
							if(global.Inventory[# WeaponID, INDEX.slot_ammo] > 0){
								shooting = true;
				
								#region Fractionating reloading stop
								if(global.ItemIndex[#wpn_id, ITEMSTATS.BaseDurability] == 1){
									ReloadTimer = -1;
									Reloading = false;
									ReloadTime = 0;
								}
								#endregion	
				
						        if(CanShoot == true){

					
									if(shooting_mode == "Burst"){
						
										#region Burstfire
								        if (burst_fire == false) {
								            burst_fire = true;
								            burst_shots_fired = 0;
								            burst_fire_timer = max(global.ItemIndex[#wpn_id, ITEMSTATS.ShootTimer]/2, 5);
								        }
										#endregion
						
									}else{
						
										#region Normal fire
										ShootTimer = global.ItemIndex[#wpn_id, ITEMSTATS.ShootTimer] * adaptive;					
										player_shooting();
										Weapon.KickBackEffect = global.ItemIndex[#wpn_id, ITEMSTATS.KickBackPower];
										KickBackAngle = random_range(-Weapon.KickBackEffect, Weapon.KickBackEffect);
										curve_x = curve_peak_x;
										RotationAngle = (RotationAngle + clamp(KickBackAngle, -45, 45) + 360) mod 360;
										KickBack ++;
										global.Inventory[# WeaponID, INDEX.slot_ammo] --;
										CanShoot = false;
										#endregion
						
									}
					
									#region Scope in logic
									if(global.ItemIndex[#wpn_id, ITEMSTATS.WeaponTypeClass] == WEAPON_CLASS.SNIPER_RIFLE &&
									global.ItemIndex[#wpn_id, ITEMSTATS.Defense] == 0){
										if(ScopeIn == true){
											ScopeIn = false;
										}
									}
									#endregion
					
								}
							}
						}

					}
				}
			}
			if(shooting == false){
				if(kick_back_timer <= -1){
					KickBack = max(0, KickBack - (global.ItemIndex[#wpn_id, ITEMSTATS.KBStabilization] + 1));
					KickBackAngle = 0;
				}
			}

			#endregion

			#region Movement
			if(player_can_shoot == true && !global.my_console[? "active"] && moving_state < STATES_PLAYER.machine_gun_state){
				InaccuracyXSpeed = 0;
				InaccuracyYSpeed = 0;
				var Up = keyboard_check(global.KeyBinds[| KEY.Up]);
				var Right = keyboard_check(global.KeyBinds[| KEY.Right]);
				var Left = keyboard_check(global.KeyBinds[| KEY.Left]);
				var Down = keyboard_check(global.KeyBinds[| KEY.Down]);
				// Zásek nesmí znamenat jediný obrovský pohyb skrz místnost.
				var Delta = min(delta_time / 1000000, 0.05);
				var move_input_x = Right - Left;
				var move_input_y = Down - Up;

				#region Move speed multiplier
				var ShootingSpeedMultiplier = 1;
				var ReloadingSpeedMultiplier = 1;
				var moving_speed_multiplier = 1;
				var WeaponSpeedMultiplier = 1;
				

				if(AimPunchTimer == -1){ aimpunch_speed_multiplier = 1; }
				if(CanShoot == false && ShootTimer >= global.ItemIndex[#wpn_id, ITEMSTATS.ShootTimer]/2){ ShootingSpeedMultiplier = global.ItemIndex[#wpn_id, ITEMSTATS.ShootSpdMul]; }
				if(Reloading == true){ ReloadingSpeedMultiplier = global.ItemIndex[#wpn_id, ITEMSTATS.ReloadSpdMul]; }
				if(moving_state == STATES_PLAYER.prone_state){
					moving_speed_multiplier = PRONE_SPD;
				}else if(walking){
					moving_speed_multiplier = WALK_SPD;
				}else if(running){
					moving_speed_multiplier = RUN_SPD;
				}
	
				if(global.ItemIndex[#wpn_id, ITEMSTATS.MovingSpdMul] != 0 && global.Inventory[# item_use_position, INDEX.slot_id] == ITEM.None){
					WeaponSpeedMultiplier = global.ItemIndex[#wpn_id, ITEMSTATS.MovingSpdMul];
				}
	
				var scope_spd_mod = 1;
				if(ScopeIn){
					scope_spd_mod = min(1 + global.ItemIndex[# wpn_id, ITEMSTATS.ScopeInaccuracyResetTimer] * .05, 1.75);
				}
				
				SpeedMul = ReloadingSpeedMultiplier * ShootingSpeedMultiplier * aimpunch_speed_multiplier * moving_speed_multiplier *
						   WeaponSpeedMultiplier / scope_spd_mod / (Healing + 1) * min(global.time_step * 2, 1);
				if (adrenaline_timer > 0) SpeedMul *= ADRENALINE_MOD;

				#endregion

				var diagonal_movement = (move_input_x != 0 && move_input_y != 0);
				var diagonal_scale = diagonal_movement ? sqrt(2) : 1;
				var target_speed_x = move_input_x * MOVE_SPD / diagonal_scale;
				var target_speed_y = move_input_y * MOVE_SPD / diagonal_scale;
				var acceleration_step = RelativeSpeedValue * Delta * game_get_speed(gamespeed_fps);

				RelativeSpeedX = player_strafe_axis(RelativeSpeedX, target_speed_x, acceleration_step);
				RelativeSpeedY = player_strafe_axis(RelativeSpeedY, target_speed_y, acceleration_step);
				var current_velocity = point_distance(0, 0, RelativeSpeedX, RelativeSpeedY);
				if (current_velocity > MOVE_SPD) {
					var speed_limit = MOVE_SPD / current_velocity; /// omez maximální rychlost
					RelativeSpeedX *= speed_limit;
					RelativeSpeedY *= speed_limit;
				}

				XSpeed = RelativeSpeedX * Delta * SpeedMul;
				YSpeed = RelativeSpeedY * Delta * SpeedMul;
				InaccuracyXSpeed = XSpeed; // Promenne pro nepresnost
				InaccuracyYSpeed = YSpeed; // Promenne pro nepresnost

				if (XSpeed != 0 && place_meeting(x + XSpeed, y, oParentTile)) {
					if (move_input_x == sign(XSpeed)){
						// Nastav nepresnost i pri pohybu do zdi
						InaccuracyXSpeed = target_speed_x * Delta * SpeedMul;
					}
					while (!place_meeting(x + sign(XSpeed), y, oParentTile)) {
						x += sign(XSpeed);
					}
					RelativeSpeedX = 0;
					XSpeed = 0;
				}
				x += XSpeed;

				if (YSpeed != 0 && place_meeting(x, y + YSpeed, oParentTile)) {
					if (move_input_y == sign(YSpeed)){
						// Nastav nepresnost i pri pohybu do zdi
						InaccuracyYSpeed = target_speed_y * Delta * SpeedMul;
					}
					while (!place_meeting(x, y + sign(YSpeed), oParentTile)) {
						y += sign(YSpeed);
					}
					RelativeSpeedY = 0;
					YSpeed = 0;
				}
				y += YSpeed;

				Moving = move_input_x != 0 || move_input_y != 0 || XSpeed != 0 || YSpeed != 0;

				x = clamp(x,0,room_width);
				y = clamp(y,0,room_height);
			}

			#endregion
			
			#region Door logic
			if(!instance_exists(oInventory) && gameplay_input_allowed && keyboard_check_pressed(global.KeyBinds[| KEY.Door])){
				var nearby_door = instance_nearest(x, y, oDoor);
				var has_key = false;
				if(instance_exists(nearby_door)){
					switch(nearby_door.image_index){
						case 0: has_key = find_item(ITEM.gold_card) != -1; break;
						case 1: has_key = find_item(ITEM.magenta_card) != -1; break;
						case 2: has_key = find_item(ITEM.red_card) != -1; break;
						case 3: has_key = find_item(ITEM.aqua_card) != -1; break;
						case 4: has_key = find_item(ITEM.green_card) != -1; break;
						case 5: has_key = find_item(ITEM.black_card) != -1; break;
						case 6: has_key = find_item(ITEM.white_card) != -1; break;
					}
				}

				if(instance_exists(nearby_door) && point_distance(x, y, nearby_door.x, nearby_door.y) <= 128 && has_key == true){
					nearby_door.open_door(id);
				}
			}

			#endregion

			#region Terminal open
			if(!instance_exists(oTerminal)
			&& !global.my_console[? "active"]
			&& player_can_shoot
			&& gameplay_input_allowed && keyboard_check_pressed(global.KeyBinds[| KEY.Interact])){
				var nearby_terminal = instance_nearest(x, y, oTerminalTile);
				if(instance_exists(nearby_terminal) && point_distance(x, y, nearby_terminal.x, nearby_terminal.y) <= 96){
					Moving = false;
					Legs.image_speed = 0;
					RelativeSpeedX = 0;
					RelativeSpeedY = 0;
					player_can_shoot = false;
					with(zui_main()){
						zui_create(zui_get_width() * .5, zui_get_height() * .5, oTerminal, -2000);
					}
				}
			}
			#endregion
	
			#region Knife
	
			if(Knife.image_index != 0){
		
				if(player_can_shoot == true){
			
				#region Light attack
				if(input_check(global.KeyBinds[| KEY.KnifeLight], true, false) && stats.Stamina_points >= STAMINA_KNIFE_LIGHT){
					if(knife_attack_timer == -1){
						knife_attack_timer = global.ItemIndex[# wpn_id, ITEMSTATS.ReloadSpeed];
						Knife.stats.Reward = global.ItemIndex[# wpn_id, ITEMSTATS.reward];
						Knife.stats.Hit_timer = knife_attack_timer*2;
						Knife.stats.Damage = global.ItemIndex[# wpn_id, ITEMSTATS.Damage];	
						Knife.stats.Item_id = wpn_id;
						statistics_hit("Stamina", STAMINA_KNIFE_LIGHT * global.ItemIndex[# wpn_id, ITEMSTATS.ClipAmmo], id);
					}
				}
				#endregion
		
				#region Heavy attack
				if(input_check(global.KeyBinds[| KEY.KnifeHeavy], true, false) && stats.Stamina_points >= STAMINA_KNIFE_HEAVY){
					if(knife_attack_timer == -1){
						knife_attack_timer = global.ItemIndex[# wpn_id, ITEMSTATS.ReloadSpeed];
						Knife.stats.Reward = global.ItemIndex[# wpn_id, ITEMSTATS.reward];
						Knife.stats.Hit_timer = knife_attack_timer*2;
						Knife.stats.Damage = global.ItemIndex[# wpn_id, ITEMSTATS.Damage]*2;	
						Knife.stats.Item_id = wpn_id;
						statistics_hit("Stamina", STAMINA_KNIFE_HEAVY * global.ItemIndex[# wpn_id, ITEMSTATS.ClipAmmo], id);
					}
				}
				#endregion
		
				}
		
			}
		
			#endregion
	
			#region Object push player
			var objects = [oBot, oBird, oHostage];
			
			if(player_can_shoot == true){
				for(var i = 0;i < array_length(objects); i ++){
					if(place_meeting(x, y, objects[i]) && moving_state != STATES_PLAYER.machine_gun_state) {
					    var obj = instance_nearest(x, y, objects[i]);
						var dir = point_direction(obj.x, obj.y, x, y);
					
						if(obj.object_index != oBird){
							if(obj.object_index != oHostage){
								AccelX = 2 * cos(degtorad(dir));
								AccelY = -2 * sin(degtorad(dir));
							}
							AccelX = 0.5 * cos(degtorad(dir));
							AccelY = -0.5 * sin(degtorad(dir));
						}else if(obj.state == 0){
							AccelX = 1 * cos(degtorad(dir));
							AccelY = -1 * sin(degtorad(dir));
						}
					}
				}

				if (IS_NET && moving_state != STATES_PLAYER.machine_gun_state) {
					var remote_player = instance_place(x, y, oPlayer);
					if (instance_exists(remote_player) && remote_player.is_remote) {
						var remote_dir = point_direction(remote_player.x, remote_player.y, x, y);
						AccelX = 2 * cos(degtorad(remote_dir));
						AccelY = -2 * sin(degtorad(remote_dir));
					}
				}
			}
	
			if(place_meeting(x, y, oMachineGunFloor)){
				var machine_gun_floor = instance_nearest(x, y, oMachineGunFloor);
				if(global.Inventory[# OtherSlot.Primary, INDEX.slot_id] != machine_gun_floor.stats.Id){
				var dir = point_direction(machine_gun_floor.x + lengthdir_x(-64, RotationAngle), machine_gun_floor.y + lengthdir_y(-64, RotationAngle), x, y);
				AccelX = 15 * cos(degtorad(dir));
				AccelY = -15 * sin(degtorad(dir));
				}
			}

			// Apply physics
			VelocityX += AccelX;
			VelocityY += AccelY;

			// Wall collision check
			var FutureX = x + VelocityX;
			var FutureY = y + VelocityY;

			if(place_meeting(FutureX, y, oParentTile)) {
				VelocityX = -VelocityX * 0.5; // Reflect x-velocity and reduce to simulate energy loss
			}

			if(place_meeting(x, FutureY, oParentTile)) {
				VelocityY = -VelocityY * 0.5; // Reflect y-velocity and reduce to simulate energy loss
			}

			x += VelocityX;
			y += VelocityY;
			VelocityX *= 0.8;
			VelocityY *= 0.8;
			AccelX = 0;
			AccelY = 0;		
			#endregion

			#region Running, walking, prone and machine gun
			if(gameplay_input_allowed && !global.my_console[? "active"] && shield_equip == false && moving_state != STATES_PLAYER.car_state){
				if(running){
					statistics_hit("Stamina", STAMINA_RUN_VALUE, id);
				}
	
				if(gameplay_input_allowed && keyboard_check_pressed(global.KeyBinds[| KEY.Prone]) && Moving == false){
					if(moving_state == STATES_PLAYER.none_state){
						moving_state = STATES_PLAYER.prone_state;
					}else if(moving_state == STATES_PLAYER.prone_state){
						moving_state = STATES_PLAYER.none_state;
					}
				}
		
				if(instance_exists(oMortar) && !instance_exists(oInventory) && !instance_exists(oWeaponAttachments)){
					var mortar = instance_nearest(x, y, oMortar);		
					if(distance_to_object(mortar) <= PickUpDistance){
						if(gameplay_input_allowed && keyboard_check_pressed(global.KeyBinds[| KEY.PickUp])){
							if(moving_state == STATES_PLAYER.none_state){ /// Pokud neběži ani se neplazí
								player_can_shoot = false;
								with(zui_main()){
									with(zui_create(zui_get_width() * .75, zui_get_height() * .75, oMortarMenu)){
									}
								}
								moving_state = STATES_PLAYER.mortar_state;
							}else if(moving_state == STATES_PLAYER.mortar_state){
								player_can_shoot = true;
								with(oMortarMenu){
									zui_destroy();
								}
								moving_state = STATES_PLAYER.none_state;
							}
						}
					}
				}
	
				if (instance_exists(oMachineGun) && gameplay_input_allowed && keyboard_check_pressed(global.KeyBinds[| KEY.PickUp])) {
					var machine_gun = instance_nearest(x, y, oMachineGun);
					var mounted_machine_gun = IS_NET ? find_machine_gun_by_pid(network_id) : noone;
					if (!IS_NET && is_struct(machine_gun_take_loadout)) {
						mounted_machine_gun = machine_gun_take_loadout.gun;
					}
					if (!IS_NET && moving_state == STATES_PLAYER.machine_gun_state && machine_gun.stats.Object == id) {
						mounted_machine_gun = machine_gun;
					}

					if (instance_exists(mounted_machine_gun)) {
						if (IS_NET) {
							if (oNetworkManager.is_server) {
								server_release_machine_gun(network_id);
							} else {
								send_machine_gun_request_client(MACHINE_GUN_SYNC_ACTION.REQUEST_DISMOUNT, mounted_machine_gun);
							}
						} else {
							dismount_local_player_from_machine_gun(id, mounted_machine_gun);
						}
					} else if (distance_to_object(machine_gun) <= PickUpDistance
					&& moving_state == STATES_PLAYER.none_state
					&& global.Inventory[# OtherSlot.Primary, INDEX.slot_id] == ITEM.None
					&& !instance_exists(machine_gun.stats.Object)) {
						if (IS_NET) {
							if (oNetworkManager.is_server) {
								server_mount_machine_gun(network_id, machine_gun.x, machine_gun.y);
							} else {
								send_machine_gun_request_client(MACHINE_GUN_SYNC_ACTION.REQUEST_MOUNT, machine_gun);
							}
						} else {
							mount_local_player_to_machine_gun(id, machine_gun);
						}
					}
				}
			}
	
			if(moving_state == STATES_PLAYER.prone_state){
				LegHB.visible = true;
				WX = 64;
				WY = 64;
				Legs.visible = false;	
			}else{
				LegHB.visible = false;
				WX = 8;
				WY = 8;
				Legs.visible = true;
			}
			#endregion

			#region Facing
			if(instance_exists(oCrosshair)){
				if(player_can_shoot == true){
					var rotation_spd = moving_state == STATES_PLAYER.prone_state ? ROT_SPD * .5 : ROT_SPD;
					var pointdir = point_direction(x, y, oCrosshair.aim_x, oCrosshair.aim_y);
					Weapon.KickBackEffect = max(0, Weapon.KickBackEffect - 1);
					var curve_y = 0;
					if (curve_x < 1) {
						curve_y = clamp(animcurve_channel_evaluate(curve, curve_x), 0, 1);
						// Návrat od vrcholu křivky trvá při normální rychlosti 500 ms (násobim 2).
						var anim_spd = (1 - curve_peak_x) * 2 * global.time_step / game_get_speed(gamespeed_fps);
						curve_x = min(curve_x + anim_spd, 1);
					} else {
						curve_x = 1;
					}

					var kickback_distance = curve_y * Weapon.KickBackEffect;
					Weapon.x = x + lengthdir_x(WX, RotationAngle) - lengthdir_x(kickback_distance, RotationAngle);
					Weapon.y = y + lengthdir_y(WY, RotationAngle) - lengthdir_y(kickback_distance, RotationAngle);
					RotationAngle += sin(degtorad(pointdir - RotationAngle)) * rotation_spd;
					RotationAngle = (RotationAngle % 360 + 360) % 360;
					Weapon.image_angle = RotationAngle + KickBackAngle * .5;
					KickBackAngle = lerp(KickBackAngle, 0, min(.25 * global.time_step, 1));
					Knife.image_angle = RotationAngle;
					Weapon.RotationAngle = Weapon.image_angle;
	
				}
			}
			#endregion
	
			#region Toggle night vision and infrared vision
			var helmet_item_id = global.Inventory[# OtherSlot.Helmet, INDEX.slot_id];
			if(helmet_item_id == ITEM.None){
				if(ToggleNightVision == true){
					play_sound(x, y, snd_Beep);
					ToggleNightVision = false;	
				}
				if(ToggleInfraVision == true){
					play_sound(x, y, snd_Beep);
					ToggleInfraVision = false;	
				}
			}
	
			if(gameplay_input_allowed && keyboard_check_pressed(global.KeyBinds[| KEY.ToggleNightVision]) && !global.my_console[? "active"]){
				if(global.Inventory[# OtherSlot.Helmet, INDEX.slot_durability] > 0){
					if(helmet_item_id == ITEM.NightVision){
						play_sound(x, y, snd_Beep);
						ToggleNightVision = !ToggleNightVision;	
					}else if(helmet_item_id == ITEM.InfraredVision){
						play_sound(x, y, snd_Beep);
						ToggleInfraVision = !ToggleInfraVision;	
					}
				}
			}
	
			if(global.Inventory[# OtherSlot.Helmet, INDEX.slot_durability] <= 0 && (ToggleNightVision == true || ToggleInfraVision == true)){
				if(helmet_item_id == ITEM.NightVision){
					play_sound(x, y, snd_Beep);
					ToggleNightVision = false;	
				}else if(helmet_item_id == ITEM.InfraredVision){
					play_sound(x, y, snd_Beep);
					ToggleInfraVision = false;
				}
			}
			#endregion
	
			#region Flashed
			if(Flashed == true){
				knife_attack_timer = -1;
				if(Reloading == true){
					ReloadTime = 0;
					Reloading = false;
				}
				FlashedAlpha = lerp(FlashedAlpha, 0, FLASH_LERP);	
			}
			if(FlashedAlpha <= 0.075){
				if(sprite_exists(FlashedBackGround) && FlashedBackGround != -1){sprite_delete(FlashedBackGround);}
				FlashedAlpha = 0;
				Flashed = false;
				FlashedBackGround = -1;
			}
			#endregion
	
			#region Healing kit
			if(Healing == true){
				CanShoot = false;
				if (!healing_pending) {
					HealingTime += global.time_step;
				} else {
					healing_request_timer -= global.time_step;
					if (healing_request_timer <= 0 && IS_NET && !oNetworkManager.is_server && oNetworkManager.is_connected) {
						send_item_action_complete_client(HealingItemId);
						healing_request_timer = 0.25 * game_get_speed(gamespeed_fps);
					}
				}
			}
			if(HealingTime >= global.ItemIndex[#HealingItemId, ITEMSTATS.ReloadSpeed]){
				if (!IS_NET) {
					var healing_amount = min(global.ItemIndex[#HealingItemId, ITEMSTATS.Damage], stats.Max_health_points - stats.Health_points);
					stats.Health_points += healing_amount;
					stats.Damage_health_points = stats.Health_points;
					if(healing_amount > 0) body_blood_stains = [];
					if (Visible) damage_indicator("+" + string(round(healing_amount)), x, y - 30, c_green, spr_Icons, ICON.health);
					CanShoot = true;
				} else if (oNetworkManager.is_server) {
					server_process_item_action(network_id, HealingItemId);
				} else if (oNetworkManager.is_connected) {
					if (!healing_pending) {
						healing_pending = true;
						healing_request_timer = 0;
					}
				}

				if (!healing_pending) {
					Healing = false;
					HealingTime = -1;
					HealingItemId = ITEM.None;
				}
			}
			#endregion

			#region Bomb planting
			if (planting_pending && IS_NET && !oNetworkManager.is_server && !global.bomb_planted) {
				CanShoot = false;
				player_can_shoot = false;
				Moving = false;
				RelativeSpeedX = 0;
				RelativeSpeedY = 0;
				XSpeed = 0;
				YSpeed = 0;
				Legs.image_speed = 0;
				planting_request_timer -= global.time_step;
				if (planting_request_timer <= 0) {
					send_bomb_plant_request(planting_x, planting_y);
					planting_request_timer = 0.25 * game_get_speed(gamespeed_fps);
				}
			}

			if (planting) {
				var planting_item_valid = planting_slot >= 0
					&& global.Inventory[# planting_slot, INDEX.slot_id] == ITEM.Bomb
					&& item_use_position == planting_slot
					&& stats.Team == TEAM.TERRORIST
					&& !global.bomb_planted;

				if (!planting_item_valid) {
					planting = false;
					planting_value = 0;
					planting_slot = -1;
					CanShoot = true;
					player_can_shoot = true;
				} else {
					CanShoot = false;
					player_can_shoot = false;
					Moving = false;
					RelativeSpeedX = 0;
					RelativeSpeedY = 0;
					XSpeed = 0;
					YSpeed = 0;
					Legs.image_speed = 0;
					planting_value = min(planting_max, planting_value + global.time_step);

					if (planting_value >= planting_max) {
						planting = false;
						planting_value = planting_max;
						item_equip_timer = item_equip_time;
						CanShoot = true;
						player_can_shoot = true;

						if (!IS_NET) {
							var bomb = instance_create_layer(x, y, "ItemsO", oBomb);
							bomb.image_angle = random(359);
							spawn_bomb_police(x, y);
							ItemAmountSubstract(planting_slot, 1);
							planting_slot = -1;
						} else if (oNetworkManager.is_server) {
							if (server_process_bomb_plant(0, x, y)) {
								ItemAmountSubstract(planting_slot, 1);
							}
							planting_slot = -1;
						} else {
							planting_pending = true;
							planting_x = x;
							planting_y = y;
							planting_request_timer = 0;
						}
					}
				}

			}
			#endregion

			#region Level
			if(!IS_NET && global.player_stats.Xp >= global.player_stats.Max_xp){
				damage_indicator("Level up!", x - string_width("Level up!")/2, y, MAIN_COLOR, spr_Icons, 0, set_font("Title"));
				global.player_stats.Xp = 0;
				global.player_stats.Lvl ++;
				global.player_stats.Max_stamina *= power(STATS_LVL_UP, ln(global.player_stats.Lvl));
				global.player_stats.Max_health *= power(STATS_LVL_UP, ln(global.player_stats.Lvl));
				global.player_stats.Max_xp *= XP_LVL_UP_MUL;
			}
			#endregion

			if(gameplay_input_allowed && !global.my_console[? "active"] && !instance_exists(oBuyMenu) && moving_state != STATES_PLAYER.mortar_state){
		
				#region Inventory
				if(!defusing && !oDraw.PauseMenu && !oDraw.RespawnMenu && !oDraw.GameEndMenu
				&& !instance_exists(oChooseTeam) && !instance_exists(oSettingsTab)
				&& gameplay_input_allowed && keyboard_check_pressed(global.KeyBinds[| KEY.Inventory])){
					if(player_can_shoot == true){
						instance_create_layer(x, y, "OtherO", oInventory);
						ScopeIn = false;
						player_can_shoot = false;
						Moving = false;
						RelativeSpeedX = 0;
						RelativeSpeedY = 0;
					}else{
						if(oDraw.show_weapon_attachments == false){
							player_can_shoot = true;
						}
						item_description_destroy();
					    instance_destroy(oInventory);
					    instance_destroy(oSlot);
					}
				}
				#endregion

				#region Item pickup
				if(instance_exists(oItems)){
				    var Items = instance_nearest(x, y, oItems);
				    if(distance_to_object(Items) <= PickUpDistance){   
					if(!defusing && gameplay_input_allowed && keyboard_check_pressed(global.KeyBinds[| KEY.PickUp])){
				            with(Items){
				                gain_item(image_index, Amount, Ammo, ClipAmmo, Durability, scope_attachment, barrel_attachment, grip_attachment, suppressor_attachment);
				            }
				        }
				    }
				}
				#endregion
				
				#region Item cycling
				if(!defusing && gameplay_input_allowed && keyboard_check_pressed(global.KeyBinds[| KEY.CycleRight])){
					if (planting) {
						planting = false;
						planting_value = 0;
						planting_slot = -1;
						CanShoot = true;
						player_can_shoot = true;
					}
					if(Healing == true){
						HealingTime = 0;
						Healing = false;
						healing_pending = false;
					}
					item_use_position ++;
					if(item_use_position > HOTBAR_SIZE - 1){
						item_use_position = 0;
					}
					item_use_position = max(item_use_position, 0);
				}			
				if(!defusing && gameplay_input_allowed && keyboard_check_pressed(global.KeyBinds[| KEY.CycleLeft])){
					if (planting) {
						planting = false;
						planting_value = 0;
						planting_slot = -1;
						CanShoot = true;
						player_can_shoot = true;
					}
					if(Healing == true){
						HealingTime = 0;
						Healing = false;
						healing_pending = false;
					}
					if(item_use_position == 0){ 
						item_use_position = HOTBAR_SIZE - 1;
					}else{
						item_use_position --;
					}
					item_use_position = min(item_use_position, HOTBAR_SIZE - 1);
				}
				#endregion

				if(input_check(global.KeyBinds[| KEY.UseItem], true, false) && !instance_exists(oInventory) && moving_state != STATES_PLAYER.machine_gun_state
				 && !instance_exists(oWeaponAttachments) && !defusing){
					item_equip(item_use_position, "item_use_position", WeaponID);
				 }
		
				#region Scope
				var ScopeButton = input_check(global.KeyBinds[| KEY.Scope], true, false);
				if!(instance_exists(oInventory)){
					if(global.Inventory[# WeaponID, INDEX.slot_scope] != ITEM.None && CanShoot == true && global.Inventory[# item_use_position, INDEX.slot_id] == ITEM.None){
						if(ScopeButton){
							if(ScopeIn == false){
								if(global.Inventory[# WeaponID, INDEX.slot_scope] == ITEM.two_scope){
									ScopeInaccuracyTimer = global.ItemIndex[#wpn_id, ITEMSTATS.ScopeInaccuracyResetTimer] * bipod_mod;
								}
								ScopeIn = true;	
							}else{
								ScopeIn = false;
							}
						}
					}
				}
				#endregion
	
			}

			#region Weapon cycling
			if(gameplay_input_allowed && equip_timer == 0 && CanShoot && moving_state != STATES_PLAYER.machine_gun_state){
				switch_weapon_number();
				equip_timer = -1;
			}
	
			// Handle weapon switching logic
			if (equip_timer == -1 && player_can_shoot == true && shooting == false && moving_state != STATES_PLAYER.machine_gun_state) {
			    var changeDetected = false;

			    if (mouse_wheel_down()) {
			        WeaponNumber = (WeaponNumber < WeaponNumberMax) ? WeaponNumber + 1 : 0;
			        changeDetected = true;
			    } else if (mouse_wheel_up()) {
			        WeaponNumber = (WeaponNumber != 0) ? WeaponNumber - 1 : WeaponNumberMax;
			        changeDetected = true;
			    }

			    // If there was a change in the weapon number
			    if (changeDetected) {
					var weaponSlot = OtherSlot.Primary;

					switch (WeaponNumber) {
					    case 0: weaponSlot = OtherSlot.Primary; break;
					    case 1: weaponSlot = OtherSlot.Secondary; break;
					    case 2: weaponSlot = OtherSlot.Knife; break;
					    case 3: weaponSlot = OtherSlot.Shield; break;
					}

					var equipTime = global.ItemIndex[# global.Inventory[# weaponSlot, INDEX.slot_id], ITEMSTATS.EquipTime];
			        if (equipTime > 0) {
						equip_time = 0;
						equip_timer = equipTime;
						equip_time_max = equip_timer;
			        } else {
			            switch_weapon_number();
			        }
			    }
			}

			#endregion

			#region Range 
			if(instance_exists(oCrosshair)){
				Range = point_distance(Weapon.x + lengthdir_x(WeaponDistance, RotationAngle), Weapon.y + lengthdir_y(WeaponDistance, RotationAngle), oCrosshair.aim_x, oCrosshair.aim_y);
			}
			#endregion

			#region Reloading	
			if(global.Inventory[# item_use_position, INDEX.slot_id] != ITEM.None){
				ReloadTimer = -1;
			}
	
			if(ReloadTimer == 0){
				ReloadTimer = -1;
				if(global.ItemIndex[#wpn_id, ITEMSTATS.BaseDurability] != 1){
			
					#region Normal reloading
					if(wpn_id != ITEM.Javelin){
						particle_create(1, 0.75, random(360), spr_AmmoType, random_range(10, 30),
						random_range(-90, 90), point_direction(x, y, x + lengthdir_x(35, RotationAngle - 90), y + lengthdir_y(40, RotationAngle - 90)), 0, true, true, global.ItemIndex[#wpn_id, ITEMSTATS.AmmoSpriteID], [x, y, Visible]);		
					}
					Reloading = false;
					ReloadTime = 0;
					if (global.Inventory[# WeaponID, INDEX.slot_ammo] < global.ItemIndex[# wpn_id, ITEMSTATS.MaxAmmo] && global.Inventory[# WeaponID, INDEX.slot_clip_ammo] > 0) {
					    if (global.Inventory[# WeaponID, INDEX.slot_clip_ammo] >AmmoNeeded) {
							global.Inventory[# WeaponID, INDEX.slot_clip_ammo] -=AmmoNeeded;
							global.Inventory[# WeaponID, INDEX.slot_ammo] +=AmmoNeeded;
					    } else if (global.Inventory[# WeaponID, INDEX.slot_clip_ammo] <AmmoNeeded) {
							global.Inventory[# WeaponID, INDEX.slot_ammo] += global.Inventory[# WeaponID, INDEX.slot_clip_ammo];
							global.Inventory[# WeaponID, INDEX.slot_clip_ammo] -= global.Inventory[# WeaponID, INDEX.slot_clip_ammo];
					    } else if (global.Inventory[# WeaponID, INDEX.slot_ammo] + global.Inventory[# WeaponID, INDEX.slot_clip_ammo] = global.ItemIndex[# wpn_id, ITEMSTATS.MaxAmmo]) {
							global.Inventory[# WeaponID, INDEX.slot_ammo] = global.ItemIndex[# wpn_id, ITEMSTATS.MaxAmmo];
							global.Inventory[# WeaponID, INDEX.slot_clip_ammo] = 0;
					    }
					}
					#endregion
			
				}else{
			
					#region Fractionating reloading
					Reloading = false;
					ReloadTime = 0;
					if (global.Inventory[# WeaponID, INDEX.slot_ammo] < global.ItemIndex[# wpn_id, ITEMSTATS.MaxAmmo] && global.Inventory[# WeaponID, INDEX.slot_clip_ammo] > 0) {
						global.Inventory[# WeaponID, INDEX.slot_clip_ammo] -= 1;
						global.Inventory[# WeaponID, INDEX.slot_ammo] += 1;
					}
					if(global.Inventory[# WeaponID, INDEX.slot_ammo] < global.ItemIndex[# wpn_id, ITEMSTATS.MaxAmmo]
					&& global.Inventory[# WeaponID, INDEX.slot_clip_ammo] > 0){
						Reloading = true;
						ReloadTimer = global.ItemIndex[#wpn_id, ITEMSTATS.ReloadSpeed];
					}
					#endregion
			
				}

				if (IS_NET && oNetworkManager.is_server && wpn_id == ITEM.basic_machine_gun) {
					server_machine_gun_ammo_changed(network_id,
						global.Inventory[# WeaponID, INDEX.slot_ammo],
						global.Inventory[# WeaponID, INDEX.slot_clip_ammo]);
				}
			}
	
			if (global.Inventory[# WeaponID, INDEX.slot_id] != -1) {
			  if (global.Inventory[# WeaponID, INDEX.slot_ammo] > global.ItemIndex[# global.Inventory[# WeaponID, INDEX.slot_id], ITEMSTATS.MaxAmmo]) {
			    global.Inventory[# WeaponID, INDEX.slot_ammo] = global.ItemIndex[# global.Inventory[# WeaponID, INDEX.slot_id], ITEMSTATS.MaxAmmo];
			  }
			 AmmoNeeded = global.ItemIndex[# wpn_id, ITEMSTATS.MaxAmmo] - global.Inventory[# WeaponID, INDEX.slot_ammo];

			  if (global.Inventory[# WeaponID, INDEX.slot_ammo] < global.ItemIndex[# wpn_id, ITEMSTATS.MaxAmmo] && global.Inventory[# WeaponID, INDEX.slot_clip_ammo] > 0 && Reloading == false && !defusing && gameplay_input_allowed && keyboard_check_pressed(global.KeyBinds[| KEY.Reload]) && shooting == false && !global.my_console[? "active"] && global.Inventory[# item_use_position, INDEX.slot_id] == ITEM.None && FlashedAlpha <= 0){
			    Reloading = true;
			    ReloadTimer = global.ItemIndex[#wpn_id, ITEMSTATS.ReloadSpeed];
			  }
			}

			if(Reloading == true){
				var local_reload_duration = max(1, global.ItemIndex[# wpn_id, ITEMSTATS.ReloadSpeed]);
				var previous_reload_time = ReloadTime;
			    ReloadTime = min(local_reload_duration, ReloadTime + reload_frame_step);
				if (previous_reload_time < local_reload_duration * .5 && ReloadTime >= local_reload_duration * .5) {
					play_sound(x, y, snd_Reload);
				}
			}
			#endregion
	
			#region Deactivate out of view
			var activate_left = camera_get_view_x(CAM) - ACTIVATE_MARGIN;
			var activate_top = camera_get_view_y(CAM) - ACTIVATE_MARGIN;
			var activate_right = activate_left + camera_get_view_width(CAM) + 2 * ACTIVATE_MARGIN;
			var activate_bottom = activate_top + camera_get_view_height(CAM) + 2 * ACTIVATE_MARGIN;
			if (!IS_NET) {
				// Pri doskoku kamery po respawnu musi zustat aktivni i okoli hrace.
				activate_left = min(activate_left, x - ACTIVATE_MARGIN);
				activate_top = min(activate_top, y - ACTIVATE_MARGIN);
				activate_right = max(activate_right, x + ACTIVATE_MARGIN);
				activate_bottom = max(activate_bottom, y + ACTIVATE_MARGIN);
			}

			var deactivate_padding = DEACTIVATE_MARGIN - ACTIVATE_MARGIN;
			var deactivateLeft = activate_left - deactivate_padding;
			var deactivateTop = activate_top - deactivate_padding;
			var deactivateRight = activate_right + deactivate_padding;
			var deactivateBottom = activate_bottom + deactivate_padding;

			if (global.instance_culling) {
				// Sitovi boti zustavaji aktivni; jejich Visible urcuje pouze kontrola vyhledu.
				if (!IS_NET) with (oBot) {
					// Vzdaleny bot muze usnout driv, nez probehne jeho post-create alarm.
					// Odkaz na stats zustane v tabulce dostupny i po deaktivaci instance.
					stats.scoreboard_present = true;
					if (!array_contains(global.BotMatchStats, stats)) {
						array_push(global.BotMatchStats, stats);
					}
				    if (x < deactivateLeft || x > deactivateRight || y < deactivateTop || y > deactivateBottom) {
				        Visible = false;
						if (is_struct(FlashLight)) FlashLight.visible = false;
				    }
				}

				instance_deactivate_region(deactivateLeft, deactivateTop, deactivateRight - deactivateLeft, deactivateBottom - deactivateTop, false, true);
	

				// Activate instances within view ACTIVATE_MARGIN
				instance_activate_region(
					activate_left,
					activate_top,
					activate_right - activate_left,
					activate_bottom - activate_top,
					true
				);
			}
			instance_activate_object(oGameController);
			instance_activate_object(oNetworkManager);
			if (IS_NET) instance_activate_object(oBird);
			instance_activate_object(obj_hazeC);
			instance_activate_object(oParentTile);
			instance_activate_object(objUITextInput);
			instance_activate_object(oMortarMenu);
			instance_activate_object(oWeaponAttachments);
			instance_activate_object(oBuyMenuDescription);
			instance_activate_object(oBotTab);
			instance_activate_object(objUIImage);
			instance_activate_object(oBuyMenu);
			instance_activate_object(oWeaponDescription);
			instance_activate_object(oLightRenderer);
			instance_activate_object(oDamageTable);
			instance_activate_object(oStatisticsTable);
			instance_activate_object(oBotTab);
			instance_activate_object(oItemDescription);
			// GUI nesmí záviset na poloze kamery ve světě (pauza, popupy i nastavení).
			instance_activate_object(objUIWindow);
			instance_activate_object(objUISlider);
			instance_activate_object(objUISliderHandle);
			instance_activate_object(objUIWindowCaption);
			instance_activate_object(objZUIMain);
			instance_activate_object(objUIBlack);
			instance_activate_object(oChooseTeam);
			instance_activate_object(objUIButton);
			instance_activate_object(objUILabel);
			instance_activate_object(objUIGrid);
			instance_activate_object(oArmourDescription);
			instance_activate_object(oUsableItemDescription);
			instance_activate_object(oCrosshair);
			instance_activate_object(oDamageIndicator);
			instance_activate_object(oDraw);
			instance_activate_object(oInterestPoint);
			instance_activate_object(oHostage);
			instance_activate_object(oBulletTracer);
			instance_activate_object(oBullet);
			instance_activate_object(oParticleSystem);
			instance_activate_object(oParticle);
			instance_activate_object(oParticleSurface);
			instance_activate_object(oConsole);
			instance_activate_object(oCamera);
			instance_activate_object(oPlayer);
			// Hrac je aktivni i mimo pohled, stejne jako jeho hitboxy a vybava.
			with (oPlayer) activate_player_parts(get_player_parts());
			if (IS_NET) instance_activate_object(oBot);
            // Aktivni telo musi mit aktivni i svoje casti, take v singleplayeru.
            // with(oBot) zde zahrnuje jen aktivni boty; vzdalene SP boty neprobouzime.
            with (oBot) activate_player_parts([HeadHB, BodyHB, ArmHB, LegHB, Weapon, Shield, Legs]);
            with (oHostage) activate_player_parts([Legs, HeadHB, BodyHB, ArmHB]);
			if (IS_NET) {
				instance_activate_object(oTank);
				with (oTank) if (top_part != noone && top_part != -1) instance_activate_object(top_part);
			}
			instance_activate_object(oSpectateControl);
			instance_activate_object(oInventory);
			instance_activate_object(oGrenade);
			instance_activate_object(oExplosion);
			instance_activate_object(oAirPlane);
			instance_activate_object(oMissile);
			instance_activate_object(oBloodSplash);
			instance_activate_object(oBomb);
			instance_activate_object(oInterestArea);
			instance_activate_object(oTerminal);
			instance_activate_object(oDoor);
			instance_activate_object(oCam);
			instance_activate_object(oTerminalTile);
			instance_activate_object(oLaserEmitter);
			instance_activate_object(oCollisionTriangle);
			#endregion
		
		}
	
	}
}

#region Respiratory effect
var br_target_amp = 0.01;
var br_target_spd = 0.15;

if(!Moving){
	br_target_amp = 0.014;
	br_target_spd = 0.11;
}else if(running){
	br_target_amp = 0.08;
	br_target_spd = 0.20;
}

if((is_local && ShootTimer > 0) || (is_remote && (network_shoot_timer > -1 || (instance_exists(Weapon) && Weapon.KickBackEffect > 0)))){
	br_target_amp = max(br_target_amp, 0.08);
	br_target_spd = max(br_target_spd, 0.23);
}

if(stats.Health_points < stats.Max_health_points * 0.35){
	br_target_amp = 0.04;
	br_target_spd = max(br_target_spd, 0.28);
}

var br_dt_ms = min(delta_time / 1000, 50) * global.time_step;
var br_blend = clamp(br_dt_ms / 250, 0, 1);
br_amp = lerp(br_amp, br_target_amp, br_blend);
br_spd = lerp(br_spd, br_target_spd, br_blend);
br_phase = (br_phase + br_spd * br_dt_ms) mod 360;
body_visual_scale = 1 + br_amp * sin(degtorad(br_phase));
image_xscale = 1;
image_yscale = 1;
if(instance_exists(Weapon)){
	Weapon.image_xscale = body_visual_scale;
	Weapon.image_yscale = body_visual_scale;
}
#endregion

// Stejna viditelnost a poloha stitu pro lokalniho i vzdaleneho hrace.
if (instance_exists(Shield)) {
	Shield.Visible = Visible && visible && stats.Health_points > 0 && shield_equip;
	Shield.x = x + lengthdir_x(WX, RotationAngle);
	Shield.y = y + lengthdir_y(WY, RotationAngle);
	Shield.image_angle = RotationAngle;
	Shield.image_alpha = image_alpha;
}

#region Death
var should_handle_death = false;
if (!IS_NET) {
    if (stats.Health_points <= 0 && !death_handled) {
        should_handle_death = true;
    }
} else {
    if (death_from_server && !death_handled) {
        should_handle_death = true;
        death_from_server = false;
    }
}


if (should_handle_death) {
    death_handled = true;
	visible = false;
    if(is_local){
		if (oDraw.PauseMenu) {
			oDraw.PauseMenu = false;
			unpause(oDraw);
		}
		if(!IS_NET) global.player_stats.Lifes = max(0, global.player_stats.Lifes - 1);
		with (oBloodSplash) {
			if (is_gui) instance_destroy();
		}
		if (instance_exists(oParticleSurface) && surface_exists(oParticleSurface.gui_particle_surf)) {
			surface_set_target(oParticleSurface.gui_particle_surf);
			draw_clear_alpha(c_black, 0);
			surface_reset_target();
		}
		var death_machine_gun = IS_NET ? find_machine_gun_by_pid(network_id) : noone;
		if (!IS_NET && is_struct(machine_gun_take_loadout)) death_machine_gun = machine_gun_take_loadout.gun;
		if (instance_exists(death_machine_gun)) dismount_local_player_from_machine_gun(id, death_machine_gun);
		machine_gun_take_loadout = undefined;
		if (moving_state == STATES_PLAYER.machine_gun_state) moving_state = STATES_PLAYER.none_state;
		if(instance_exists(oTerminal)){
			with(oTerminal) zui_destroy();
		}
        with (oInventory) instance_destroy();
        with (oSlot) instance_destroy();
        item_description_destroy();

		if (IS_NET) {
			ds_grid_clear(global.Inventory, 0);
			ds_grid_clear(global.MouseSlot, 0);
			equip_network_propagate();
			weapon_network_propagate();
		}

        audio_stop_sound(snd_EarRing);
        muffled_sounds = 1;
		near_explosion_timer = -1;
		ViewAngle = 0;
		ViewShake = false;
		ViewShakeTimer = -1;
		ViewShakeMagnitude = 0;
		ViewShakeValuePower = 0;
		curve_x = 1;
		cs_freq = array_create(4, 0);
		cs_amp = array_create(4, 0);
		AimPunchTimer = -1;
		AimPunchMultiplier = 1;
		aimpunch_speed_multiplier = 1;
		rotation_angle = 0;
		rotation_target = 0;
		rotation_direction = 1;
		camera_set_view_angle(CAM, 0);

		stats.Deaths++;
		if(!IS_NET){
			global.game_struct.Match_deaths++;
		}
	}

	if (is_local) {
		oDraw.KilledByWeapon = KilledByWeapon;
		oDraw.KilledByName = KilledByName;
	}
	if (instance_exists(Weapon)) Weapon.image_index = 0;
	network_weapon_id = ITEM.None;
	network_item_use_id = ITEM.None;
	network_helmet_id = ITEM.None;
	network_armour_id = ITEM.None;
	network_shield_id = ITEM.None;
    image_index = 3;
	if(instance_exists(Legs)){
		Legs.Visible = false;
		Legs.image_speed = 0;
		Legs.image_index = Legs.first_frame;
		Legs.footstep_progress = 0;
	}
	ScopeIn = false;
	Reloading = false;
	ReloadTimer = -1;
	ReloadTime = 0;
	equip_timer = -1;
	equip_time = 0;
	equip_time_max = -1;
	WeaponNumber = WeaponID == OtherSlot.Shield ? 3 : clamp(WeaponID - OtherSlot.Primary, 0, 2);
	shooting = false;
	shooting_reset_timer = -1;
	burst_fire = false;
	depth += 1;
	player_can_shoot = false;
	Moving = false;
	planting = false;
	planting_pending = false;
	planting_value = 0;
	planting_slot = -1;
	defusing = false;
	defusing_time = 0;
	defusing_target = DEFUSE_TARGET.NONE;
	defusing_hostage = noone;
	Healing = false;
	HealingTime = -1;
	HealingItemId = ITEM.None;
	healing_pending = false;
	healing_request_timer = 0;

	with(oBuyMenuDescription){
		zui_destroy();	
	}

	play_sound(x, y, choose(snd_Death1, snd_Death2));

	if(!IS_NET){
		if(instance_exists(Knife)) Knife.visible = false;
		oDraw.RespawnMenu = true;
		oDraw.GameEndMenu = false;
		oDraw.spectating = false;
		oDraw.spectate_target = noone;
		instance_create_layer(x, y, "OtherO", oSpectateControl);
	}else if(is_local){
		var round_already_resolved = oNetworkManager.round_resolved;

		if (!round_already_resolved) {
			oDraw.RespawnMenu = true;
			oDraw.GameEndMenu = false;
		}

		if (!round_already_resolved) {
			oDraw.spectating = false;
			oDraw.spectate_target = noone;
			if (!instance_exists(oSpectateControl)) instance_create_layer(x, y, "OtherO", oSpectateControl);
		}
	}
	
	var EnemyDead = instance_create_depth(x, y, depth, oCharDead);
	EnemyDead.mask_index = spr_BotDead;
	EnemyDead.sprite_index = sprite_index;
	EnemyDead.image_index = 3;
	EnemyDead.image_angle = RotationAngle % 360;
}
#endregion
