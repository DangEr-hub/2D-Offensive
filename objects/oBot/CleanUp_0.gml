// Při odstranění klientské kopie se nevytvářejí žádné dropy ani další herní akce.
if (!variable_instance_exists(id, "HitMap")) exit;
var children = [Weapon, Shield, Legs, HeadHB, BodyHB, ArmHB, LegHB];
for (var child_index = 0; child_index < array_length(children); child_index++) {
	if (instance_exists(children[child_index])) instance_destroy(children[child_index]);
}
if (IS_NET && network_visual_only && ds_exists(oNetworkManager.bot_registry, ds_type_map)) {
	var registered_bot = ds_map_find_value(oNetworkManager.bot_registry, network_id);
	if (!is_struct(registered_bot) && registered_bot == id) ds_map_delete(oNetworkManager.bot_registry, network_id);
}
event_inherited();
