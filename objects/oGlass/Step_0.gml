if (IS_NET) {
	if (!oNetworkManager.is_server) exit;
	if (network_last_hp != stats.Health_points) {
		network_last_hp = stats.Health_points;
		server_update_destructible(id);
	}
}
if(stats.Health_points <= 0){
	instance_destroy(id);	
}