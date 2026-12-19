/* oNetworkManager - Step */
if (!is_server && is_connected && is_struct(pending_pickup) && current_time >= pending_pickup.retry_at) send_item_pickup_request();
// Historie projektilů žije 5 sekund; stačí ji uklízet 2× za sekundu na obou stranách.
if (is_connected) {
	// Ptáci mají společný síťový životní cyklus i mimo kameru; jinak se zastaví i jejich úklid.
	instance_activate_object(oBird);
	instance_activate_object(oBot);
	projectile_cleanup_timer += delta_time / 1000000;
	if (projectile_cleanup_timer >= 0.5) {
		cleanup_network_projectiles();
		if (is_server) server_send_interest_hostages("", true);
		projectile_cleanup_timer = 0;
	}
}
// Inventar posilame pri zmene, ne kazdy tick. Pravidelny resync nahradi ztracene UDP.
if (is_connected && !is_server && instance_exists(global.local_player) && global.local_player.stats.Health_points > 0) {
	var inventory_snapshot = ds_grid_write(global.Inventory) + ds_grid_write(global.MouseSlot);
	if (inventory_snapshot != last_inventory_snapshot) {
		last_inventory_snapshot = inventory_snapshot;
		weapon_sync = true;
	}
}
if (room == rm_ServerTest && instance_exists(global.local_player) && global.local_player.object_index == oPlayer) {
	item_use_resync_timer += delta_time / 1000000;
	var current_item_use_id = global.Inventory[# global.local_player.item_use_position, INDEX.slot_id];
	if (global.local_player.Healing && global.local_player.HealingItemId != ITEM.None) {
		current_item_use_id = global.local_player.HealingItemId;
	}
	var item_use_changed = current_item_use_id != last_item_use_id;
	if (item_use_changed || item_use_resync_timer >= item_use_resync_interval) {
		if (!is_server && global.local_player.stats.Health_points > 0) weapon_sync = true;
		last_item_use_id = current_item_use_id;
		item_use_resync_timer = 0;

		if (is_server) {
			var local_data = ds_map_find_value(player_states, global.local_player.network_id);
			if (is_undefined(local_data)) {
				local_data = ds_map_create();
				ds_map_add(player_states, global.local_player.network_id, local_data);
			}
			ds_map_set(local_data, "item_use_id", current_item_use_id);
			server_item_use_broadcast(global.local_player.network_id, current_item_use_id);
		} else if (is_connected) {
			send_item_use_update_client(current_item_use_id);
		}
	}
}

if (is_server) {
	if (round_resolved && next_round_at >= 0 && current_time >= next_round_at) server_try_unlock_round(true);
	server_update_health_regeneration();
	server_update_defusing();
	match_state_sync_timer += delta_time / 1000000;
	if (match_state_sync_timer >= (round_resolved ? 1 : 5) && instance_exists(oDraw)) {
		server_broadcast_match_state();
		server_send_destructible_snapshots();
		server_send_grenade_snapshots();
		server_send_interest_hostages();
		match_state_sync_timer = 0;
	}

	stats_sync_timer += delta_time / 1000000;
	if(stats_sync_timer >= stats_sync_interval){
		send_stats_broadcast();
		stats_sync_timer = 0;
	}

	molotov_sync_timer += delta_time / 1000000;
	if(molotov_sync_timer >= molotov_sync_interval){
		server_molotov_state_broadcast();
		molotov_sync_timer = 0;
	}

    // ~20 Hz broadcast
    accum_server += delta_time / 1000000;
    if (accum_server >= 1/20) {
        var srv = find_instance_by_network_id(oPlayer, 0);
        if (instance_exists(srv)) {
            var data = ds_map_find_value(player_states, 0);
            if (is_undefined(data)) {
                data = ds_map_create();
                ds_map_add(player_states, 0, data);
            }
			with (srv) {
                ds_map_set(data, "x", x);
                ds_map_set(data, "y", y);
                ds_map_set(data, "dir", RotationAngle);
				ds_map_set(data, "aim_dx", crosshair_x - x);
				ds_map_set(data, "aim_dy", crosshair_y - y);
				ds_map_set(data, "hp", stats.Health_points);
				
				var bit_states = 0;
				if (global.GodMode) { bit_states |= PLAYER_FLAGS.GODMODE; }
				if(Moving){ bit_states |= PLAYER_FLAGS.MOVING; }
				if(Reloading){ bit_states |= PLAYER_FLAGS.RELOADING; }
				if(Flashed){ bit_states |= PLAYER_FLAGS.FLASHED; }
				if(moving_state == STATES_PLAYER.prone_state){ bit_states |= PLAYER_FLAGS.PRONE; }
				if(EquippedGrenadeTimer > -1){ bit_states |= PLAYER_FLAGS.THROWING_GRENADE; }
				if(planting){ bit_states |= PLAYER_FLAGS.PLANTING; }
				if(defusing){ bit_states |= PLAYER_FLAGS.DEFUSING; }
				if(Healing){ bit_states |= PLAYER_FLAGS.HEALING; }
				if(walking){ bit_states |= PLAYER_FLAGS.WALKING; }
				if(running){ bit_states |= PLAYER_FLAGS.RUNNING; }
				ds_map_set(data, "state",  bit_states);
				ds_map_set(data, "defuse_has_kit", find_item(ITEM.defuse_kit) != -1);
				var previous_defusing_target = ds_map_find_value(data, "defusing_target");
				if (!is_undefined(previous_defusing_target) && previous_defusing_target != defusing_target) {
					ds_map_set(data, "defusing_time", 0);
				}
				ds_map_set(data, "defusing_target", defusing_target);
				ds_map_set(data, "moving_state", moving_state);
				ds_map_set(data, "Team", stats.Team);
				ds_map_set(data, "weapon_id", global.Inventory[# WeaponID, INDEX.slot_id]);
				ds_map_set(data, "weapon_scope", global.Inventory[# WeaponID, INDEX.slot_scope]);
				ds_map_set(data, "weapon_barrel", global.Inventory[# WeaponID, INDEX.slot_barrel]);
				ds_map_set(data, "weapon_grip", global.Inventory[# WeaponID, INDEX.slot_grip]);
				ds_map_set(data, "weapon_suppressor", global.Inventory[# WeaponID, INDEX.slot_suppressor]);
				ds_map_set(data, "weapon_ammo", global.Inventory[# WeaponID, INDEX.slot_ammo]);
				ds_map_set(data, "weapon_clip_ammo", global.Inventory[# WeaponID, INDEX.slot_clip_ammo]);
				server_update_reload_state(0, bit_states);
            }
            ds_map_set(data, "timestamp", current_time);
        }
		server_sync_bots();
		server_sync_tanks();
        send_tick_broadcast();
		
		/// Player equipments update
		if(equipment_sync){
			send_equipment_broadcast();	
			equipment_sync = false;
		}
		
		/// Player weapons update
		if(weapon_sync){
			send_weapon_broadcast();
			weapon_sync = false;
		}
		
		///// Item position update
        ds_list_clear(item_pos_buffer);

        with (oItems) {
            if (needs_sync) {
                ds_list_add(other.item_pos_buffer, id);
                needs_sync = false;
            }
        }

        if (ds_list_size(item_pos_buffer) > 0) {
            send_object_pos_sync_broadcast();
        }
		
        accum_server = 0;
    }

    check_client_timeouts();
	if (new_match_requested) server_try_start_new_match();
}

if (!is_server && is_connected) {
	if (pending_buy_item != ITEM.None) {
		pending_buy_timer += delta_time / 1000000;
		if (pending_buy_timer >= .5) send_buy_request_client();
	}
	if (current_time - last_server_packet_time > server_timeout_threshold) {
		handle_server_disconnect();
		exit;
	}

	if (match_init_pending) {
		if (current_time >= match_init_retry_at) send_request_init();
		exit;
	}

    // player update ~30 Hz
    send_timer += delta_time / 1000000;
    if (send_timer >= send_rate) {
        send_tick_update_client();
        send_timer = 0;
    }

    // heartbeat ~2 Hz
    hb_client += delta_time / 1000000;
    if (hb_client >= 0.5) {
        send_heartbeat();
        hb_client = 0;
    }
	
    // latency checks ~1 Hz (configurable)
    ping_timer += delta_time / 1000000;
    if (ping_timer >= ping_interval) {
        send_ping_request();
        ping_timer = 0;
    }
	
	if(equipment_sync){
	    send_equipment_update_client();
	    equipment_sync = false; // Reset flag after sending
	}
	
	if(weapon_sync){
	    send_weapon_update_client();
	    weapon_sync = false; // Reset flag after sending
	}
}



// Odpocet je jen zobrazeni casu potvrzeneho serverem, klient kolo nespousti.
if (IS_NET) with (oRoundEndMenu) {
	if (instance_exists(next_round_label)) {
		with (next_round_label) zui_set_visible(oNetworkManager.round_resolved && oNetworkManager.next_round_at >= 0);
		next_round_label.caption = tr("Next_round") + ": " + string(max(0, ceil((oNetworkManager.next_round_at - current_time) / 1000))) + " s";
	}
}
