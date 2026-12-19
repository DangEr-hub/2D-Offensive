// Deaktivace Cleanup nevola; smrt, prevzeti i konec roomky ano.
if (!IS_NET && is_struct(stats)) stats.scoreboard_present = false;
// Při odstranění klientské kopie se nevytvářejí žádné dropy ani další herní akce.
if (!variable_instance_exists(id, "HitMap")) exit;
var children = [Weapon, Shield, Legs, HeadHB, BodyHB, ArmHB, LegHB];
// Neaktivni casti by instance_exists nevidelo a po odstraneni bota by zustaly v roomce.
activate_player_parts(children);
for (var child_index = 0; child_index < array_length(children); child_index++) {
	var child = children[child_index];
	if (instance_exists(child)) instance_destroy(child);
	else if (IS_NET && child != noone && child != -1) array_push(oNetworkManager.bot_cleanup_parts, child);
}
if (instance_exists(machine_gun_object) && machine_gun_object.stats.Object == id) machine_gun_object.stats.Object = noone;
if (IS_NET && network_visual_only && ds_exists(oNetworkManager.bot_registry, ds_type_map)) {
	var registered_bot = ds_map_find_value(oNetworkManager.bot_registry, network_id);
	if (!is_struct(registered_bot) && registered_bot == id) ds_map_delete(oNetworkManager.bot_registry, network_id);
}
event_inherited();
