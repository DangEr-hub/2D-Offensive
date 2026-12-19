if (!variable_instance_exists(id, "network_replica")) network_replica = false;
if (!variable_instance_exists(id, "network_id")) network_id = -1;
network_visual_only = IS_NET && !oNetworkManager.is_server;
network_authority = !network_visual_only;
grenade_explosion_broadcasted = false;
network_owner_pid = 65535;
if (network_visual_only && !network_replica) { instance_destroy(); exit; }
Visible = false;
min_alpha = .1;
alpha_color = [c_red, c_aqua, c_yellow];
image_speed = 0;
alpha_timer = 1 * game_get_speed(gamespeed_fps);
explosion_distance = 48;
image_timer = -1;
explosion_timer = 1.5 * game_get_speed(gamespeed_fps);
image_angle = random(359);
explode = false;
image_index = choose(0, 4, 8);
ImageIndex = image_index;
alarm[0] = 1;


stats = {
	Owner_name: "No one",
	Object: noone,
	Item_id: ITEM.None,
	Object_index: -1
};

switch(image_index){
	case 0: stats.Item_id = ITEM.HELandMine; stats.Owner_name = global.ItemIndex[# ITEM.HELandMine, ITEMSTATS.Name]; break;
	case 4: stats.Item_id = ITEM.CELandMine;stats.Owner_name = global.ItemIndex[# ITEM.CELandMine, ITEMSTATS.Name];  break;
	case 8: stats.Item_id = ITEM.LELandMine;stats.Owner_name = global.ItemIndex[# ITEM.LELandMine, ITEMSTATS.Name]; break;
}
