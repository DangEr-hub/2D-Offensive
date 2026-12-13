if (IS_NET) {
	if (!oNetworkManager.is_server) exit;
	if (network_last_hp != stats.Health_points) {
		network_last_hp = stats.Health_points;
		server_update_destructible(id);
	}
}
if(stats.Health_points <= 0){
	occluder.Destroy();
	explosion_create(
		30,
		[x, y],
		stats.Damage,
		true,
		stats.Object,
		stats.Item_id,
	);
}

