// Aktivace z Clean Up se dokonci az na konci eventu; ted uz lze casti smazat.
// Begin Step bezi pred dalsi deaktivaci podle kamery v oPlayer Step.
for (var part_index = 0; part_index < array_length(bot_cleanup_parts); part_index++) {
	var bot_part = bot_cleanup_parts[part_index];
	if (instance_exists(bot_part)) instance_destroy(bot_part);
}
bot_cleanup_parts = [];
if (clear_round_corpses) {
	with (oCharDead) instance_destroy();
	clear_round_corpses = false;
}
if (clear_round_items) {
	// Aktivace probehla pri resetu kola, jeste pred timto Begin Stepem.
	with (oItems) {
		if (oNetworkManager.is_server) sync_object_destroy(id);
		else if (network_spawn_sequence < oNetworkManager.round_reset_sequence) instance_destroy();
	}
	clear_round_items = false;
	if (is_server) {
		// Uklidime i pripadne zaznamy pickupu, jejichz instance uz neexistuje.
		var stale_items = ds_map_keys_to_array(item_registry);
		if (!is_array(stale_items)) stale_items = [];
		for (var item_index = 0; item_index < array_length(stale_items); item_index++) {
			var item_id = stale_items[item_index];
			ds_map_destroy(item_registry[? item_id]);
			ds_map_delete(item_registry, item_id);
			ds_stack_push(free_item_ids, item_id);
		}
		ds_list_clear(item_pos_buffer);
		// Novy cil vytvorime az po odstraneni starych pickupu.
		with (oInterestPoint) {
			interest_bomb = noone;
			interest_team = -1;
			update_interest();
		}
		server_send_interest_hostages();
		server_broadcast_match_state();
	}
}
