if (IS_NET && network_authority && network_id >= 0) {
	if (!grenade_explosion_broadcasted) server_remove_grenade(id);
	ds_map_delete(oNetworkManager.grenade_registry, network_id);
	if (oNetworkManager.free_grenade_ids != -1) ds_stack_push(oNetworkManager.free_grenade_ids, network_id);
}
if (variable_instance_exists(id, "ImageIndex")) sprite_explode(30, 10, 10, 5, 5, 10, 5, 0, 0, 1, c_white, 0, -1, image_index);
