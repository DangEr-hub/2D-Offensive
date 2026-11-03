/// @description Post create event
ImageIndex = image_index;
if (IS_NET && network_authority) {
	if (network_id < 0) network_id = compute_grenade_network_id();
	if (variable_struct_exists(stats, "Owner_id") && stats.Owner_id >= 0) network_owner_pid = stats.Owner_id;
	ds_map_set(oNetworkManager.grenade_registry, network_id, id);
	server_send_mine_state(id);
}











