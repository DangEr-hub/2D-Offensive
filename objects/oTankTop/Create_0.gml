/// @description Insert description here
// You can write your code in this editor
event_inherited();
HitMap = ds_map_create();
hp = 250 * (global.hard_mode + 1);
stats = {
	Health_points: hp,
	Max_health_points: hp,
	Damage_health_points: hp,
	Damage: global.ItemIndex[# ITEM.Javelin, ITEMSTATS.Damage],
    Object_index: oTankTop,
    Owner_name: "Tank",
    Owner_id: -1,
};
image_speed = 0;
image_index = 0;
HPTimer = -1;
RotationAngle = 0;
Type = MATERIAL.METAL;
















