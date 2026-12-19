/* Room start - oNetworkManager */
if (room != rm_ServerTest || !layer_exists("LivingO") || !layer_exists("ItemsO") || !layer_exists("OtherO")) exit;

global.MapID = MAP.DesertMP;
last_item_use_id = -1;
item_use_resync_timer = 0;

if (is_server) {
	rating_match_started = current_time;
	if (match_number > 0) {
		// The old room has finished cleanup. Items in the new room register in their alarm.
		var item_keys = ds_map_keys_to_array(item_registry);
		if (!is_array(item_keys)) item_keys = [];
		for (var i = 0; i < array_length(item_keys); i++) ds_map_destroy(item_registry[? item_keys[i]]);
		ds_map_clear(item_registry);
		ds_map_clear(bird_registry);
		ds_map_clear(grenade_registry);
		ds_map_clear(airplane_registry);
		ds_map_clear(bot_registry);
		ds_map_clear(destructible_states);
		ds_list_clear(item_pos_buffer);
		match_start_sequence = send_sequence;
		match_state_sync_timer = 5;
	}
	create_local_player(my_pid);
	send_weather_broadcast();
	if (free_item_ids == -1) free_item_ids = ds_stack_create();
	else ds_stack_clear(free_item_ids);
	for (var i = 511; i >= 0; i--) {
		ds_stack_push(free_item_ids, i);
	}
	if (free_bird_ids == -1) free_bird_ids = ds_stack_create();
	else ds_stack_clear(free_bird_ids);
	for (var i = 63; i >= 0; i--) {
		ds_stack_push(free_bird_ids, i);
	}
	if (free_grenade_ids == -1) free_grenade_ids = ds_stack_create();
	else ds_stack_clear(free_grenade_ids);
	for (var i = 511; i >= 0; i--) {
		ds_stack_push(free_grenade_ids, i);
	}
	if (free_airplane_ids == -1) free_airplane_ids = ds_stack_create();
	else ds_stack_clear(free_airplane_ids);
	for (var i = 255; i >= 0; i--) {
		ds_stack_push(free_airplane_ids, i);
	}
	server_fill_bot_teams();
} else if (is_connected == true) {
	ds_map_clear(bot_registry);
	create_local_player(my_pid, join_spawn);
	if (!match_init_pending) {
		with (global.local_player) {
			equip_network_propagate();
			weapon_network_propagate();
		}
	}
	with (oItems) { instance_destroy(); } ///Smaz vsechny itemy, resi se pres server
	send_request_init(); // Pozadej server o dulezite veci (itemy, hraci a jejich zbrane, armoury...)
}
