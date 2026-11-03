interest_team = -1;
interest_bomb = noone;
interest_hostage = noone;

update_interest = function() {
	// Both objectives coexist online; only singleplayer follows the local team.
	if (!IS_NET && !instance_exists(global.local_player)) return;
	var selected_team = IS_NET ? TEAM.NONE : global.local_player.stats.Team;
	if (interest_team == selected_team) return;
	interest_team = selected_team;

	// A distant objective may have been deactivated by the camera.
	if (interest_bomb != noone) instance_activate_object(interest_bomb);
	if (interest_hostage != noone) instance_activate_object(interest_hostage);
	if (instance_exists(interest_bomb)) {
		if (IS_NET && oNetworkManager.is_server) sync_object_destroy(interest_bomb);
		else instance_destroy(interest_bomb);
	}
	if (instance_exists(interest_hostage)) instance_destroy(interest_hostage);
	interest_bomb = noone;
	interest_hostage = noone;

	if (IS_NET || selected_team == TEAM.TERRORIST) {
		if (!IS_NET || oNetworkManager.is_server) interest_bomb = ItemDrop(ITEM.Bomb, x, y);
	}
	if (IS_NET || selected_team == TEAM.POLICE) {
		// Hostages use the existing room-local copies and HOSTAGE_SYNC interactions.
		interest_hostage = instance_create_layer(x, y, "LivingO", oHostage);
		interest_hostage.interest_point = id;
	}
};
