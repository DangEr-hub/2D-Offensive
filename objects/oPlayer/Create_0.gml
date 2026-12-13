if(!instance_exists(obj_hazeC)){
	haze_start(true, false);
}
event_inherited();
shooting_mode = -1;
br_phase = 0;
br_amp = 0.01;
br_spd = 0.15;
mask_index = spr_BotMask;
dilatation_timer = -1;
adrenaline_timer = -1;
steroids_timer = -1;
current_building_id = -1;
roof_at_position = function(pos_x, pos_y){
	for(var roof_index = 0; roof_index < instance_number(oRoof); roof_index++){
		var roof = instance_find(oRoof, roof_index);
		if(position_meeting(pos_x, pos_y, roof)){
			return roof;
		}
	}
	return noone;
};
command = array_create(4, -1);
anim_base = TEXTURES.prone;
equip_time_max = -1;
prev_anim_base = anim_base;
near_explosion_timer = -1;
WeaponDistance = 0;
selected_bot = noone;
bot_select_index = -1;
bot_select_list = ds_list_create();
alarm[0] = 1;
wpn_id = ITEM.None;
Knife = -1;
AmmoNeeded = 0;
respawn_x = x;
respawn_y = y;
muffled_sounds = 1; ///Pro efekt muffled soundu
rotation_direction = 1; ///Pro view bobbing
rotation_angle = 0; ///Pro view bobbing
rotation_target = 0; ///Pro view bobbing
knife_attack_timer = -1;
item_equip_timer = -1;
item_equip_time = 10; //Offset kvůli tomu, aby hráč nevystřelil při použití itemu
mortar_coordinates = [x, y];
ViewShakeMagnitude = 0;
ax = 0;
ay = 0;
bx = 0;
by = 0;
cx = 0;
cy = 0;
Visible = true;
AccelX = 0;
AccelY = 0;
VelocityX = 0;
VelocityY = 0;
game_set_speed(60, gamespeed_fps);
shooting = false;
item_use_position = 0;
PickUpDistance = 4;
WeaponNumber = 0;
WeaponNumberMax = 3;
CanShoot = true;
ShootTimer = -1;
WeaponID = OtherSlot.Primary;
Weapon = noone;
machine_gun_take_loadout = undefined;
XSpeed = 0;
YSpeed = 0;
InaccuracyXSpeed = 0;
InaccuracyYSpeed = 0;
ScopeIn = false;
ScopeInaccuracyTimer = -1;
EquippedGrenadeTimer = -1;
EquippedGrenadeTime = game_get_speed(gamespeed_fps) * .25;
ReloadTimer = -1;
FlashedAlpha = 0;
FlashedBackGround = -1;
ToggleNightVision = false;
BaseHealingPower = round(global.player_stats.Max_health/10);
HealingTime = -1;
HealingItemId = ITEM.None;
Healing = false;
healing_pending = false;
healing_request_timer = 0;
defusing = false;
defusing_time = 0;
defusing_max = DEFUSE_TIME;
defusing_target = DEFUSE_TARGET.NONE;
defusing_hostage = noone;
planting = false;
planting_value = 0;
planting_max = 3 * game_get_speed(gamespeed_fps);
planting_slot = -1;
planting_pending = false;
planting_request_timer = -1;
planting_x = x;
planting_y = y;
ToggleInfraVision = false;
AimPunchDir = 0;
KickBack = 0;
KickBackAngle = 0;
curve = animcurve_get_channel(kickback, "curve1");
var points = curve.points;
curve_peak_x = points[1].posx;
curve_x = 1;
DeltaKickBack = 0;
DeltaX = 0;
DeltaY = 0;
kick_back_timer = -1;
KickBackTime = round(.08 * game_get_speed(gamespeed_fps));
Range = 0;
Reloading = false;
ReloadTime = 0;
remote_reload_active = false;
image_speed = 0;
moving_timer = -1;
equip_time = 0;
equip_timer = -1;
player_has_scope = -1;
player_can_shoot = true;
shooting_reset_timer = -1;
weapon_shooting_mode = 0;
grenade_angle = random(360);
triangle_point_distance = 1024;
Name = "DangEr";
WX = 8;
WY = 8;
can_plant = false;
stats = create_player(global.player_stats.Max_health, global.player_stats.Max_stamina, global.player_stats.Name, global.player_stats.Player_team);
character_sprite_team = stats.Team;
character_sprite_seed = global.player_character_seed;
sprite_index = get_player_team_sprite(character_sprite_team, character_sprite_seed);


#region Burstfire
burst_fire = false;
burst_shots_fired = 0;
burst_shot_limit = 3;
burst_fire_timer = 0; 
#endregion

#region Statistics
HealingTimer = 2 * game_get_speed(gamespeed_fps);
HPHealingTimer = -1;
HPTimer = -1;
StaminaHealingTimer = -1;
#endregion

#region Crosshair vars
cs_freq = array_create(4, 0);
cs_amp = array_create(4, 0);
crosshair_position = [mouse_x, mouse_y];
crosshair_x = x + lengthdir_x(384, RotationAngle);
crosshair_y = y + lengthdir_y(384, RotationAngle);
network_aim_dx = crosshair_x - x;
network_aim_dy = crosshair_y - y;
#endregion

#region Camera
ViewAngle = 0;
ViewShake = false; 
ViewShakeTimer = -1;
ViewShakeValuePower = 0;
#endregion

#region Movement vars
SpeedMul = 1;
RelativeSpeedValue = MOVE_SPD * 0.125;
RelativeSpeedX = 0;
RelativeSpeedY = 0;
running = false;
walking = false;
shield_equip = false;

#endregion

#region Legs
FootStepTimer = -1;
FootSteps = 0;
Legs = instance_create_depth(x,y,depth + 2,oObjectLegs);
Legs.Object = id;
#endregion

#region Hitbox
HeadHB = instance_create_depth(x, y, depth - 1, oHitBox);
HeadHB.image_index = HITBOX.Head;
HeadHB.MainObject = id;
BodyHB = instance_create_depth(x, y, depth - 1, oHitBox);
BodyHB.image_index = HITBOX.BodyNoWeapon;
BodyHB.MainObject = id;
ArmHB = instance_create_depth(x, y, depth - 1, oHitBox);
ArmHB.image_index = HITBOX.ArmNoWeapon;
ArmHB.MainObject = id;
LegHB = instance_create_depth(x, y, depth - 1, oHitBox);
LegHB.image_index = HITBOX.LegProne;
LegHB.MainObject = id;
#endregion

#region Networking
/// Player Object - Create Event (Network additions)

// Network properties
if (!variable_instance_exists(id, "network_id")) network_id = -1;
if (!variable_instance_exists(id, "is_local")) is_local = true;
if (!variable_instance_exists(id, "is_remote")) is_remote = false;
if (IS_NET && !is_local) stats.Team = TEAM.NONE;
if (!IS_NET && is_local) {
	global.player_stats.Lifes = MAX_LIFES;
	global.player_stats.Respawn_point = [x, y];
}
inaccuracy_modifier = is_local ? global.PlayerInaccuracy : 1;
// Interpolation for remote players
target_x = x;
target_y = y;
target_direction = 0;

death_from_server = false;
death_attacker_pid = -1;
death_handled = false;
laser_respawn_timer = 0;

// Network state
network_bit_state = 0;
network_moving_state = STATES_PLAYER.none_state;
network_armour_id = ITEM.None;
network_helmet_id = ITEM.None;
network_shield_id = ITEM.None;
network_armour_dur = 0;
network_helmet_dur = 0;
network_shield_dur = 0;
network_weapon_id = ITEM.None;
network_shoot_timer = -1;
network_suppressor = ITEM.None;
network_barrel = ITEM.None;
network_scope = ITEM.None;
network_grip = ITEM.None;
moving_state = STATES_PLAYER.none_state;
car_object = noone; // Auto, ve kterém lokální hráč právě sedí.
network_throw_grenade = false;
network_item_use_id = ITEM.None;
network_item_use_restore_id = ITEM.None;
network_item_action_timer = -1;
Moving = false;
Flashed = false;

#endregion

if(global.ranked_game == true && is_local && !instance_exists(oGameController)){
	instance_create_layer(x, y, "OtherO", oGameController);
}

Weapon = instance_create_depth(x + WX, y + WY, depth - 1, oWeapon);
Weapon.Owner = id;
Shield = instance_create_depth(x + WX, y + WY, depth - 1, oShield);
if (IS_NET && stats.Team == TEAM.NONE) {
	visible = false;
	Visible = false;
	Weapon.Visible = false;
	Shield.Visible = false;
	Legs.Visible = false;
	HeadHB.Visible = false;
	BodyHB.Visible = false;
	ArmHB.Visible = false;
	LegHB.Visible = false;
	if (FlashLight != noone) FlashLight.visible = false;
}

if (is_local && !instance_exists(oInterestArea)) {
	instance_create_depth(x, y, 200, oInterestArea);
}

global.local_player = get_local_player();

if(global.Inventory[# OtherSlot.Primary, INDEX.slot_id] == ITEM.basic_machine_gun){
	for(var i=0;i<INDEX.Total;i++){
		global.Inventory[# OtherSlot.Primary, i] = 0;
	}
}
