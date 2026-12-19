// Script assets have changed for v2.3.0 see
// https://help.yoyogames.com/hc/en-us/articles/360005277377 for more information
function struct_merge_data(current_struct, saved_struct) {
    if (saved_struct == undefined) return current_struct;
    
    var keys = variable_struct_get_names(saved_struct);
    for (var i = 0; i < array_length(keys); i++) {
        var key = keys[i];
        if (variable_struct_exists(current_struct, key)) {
            current_struct[$ key] = saved_struct[$ key];
        }
    }
    return current_struct;
}

function save_game(){
	
	#region Save game
	if(file_exists("save_game.ini")){
		file_delete("save_game.ini");
	}
	ini_open("save_game.ini");
	ini_write_real("Vars", "aberration_level", global.aberration_level);
	ini_write_real("Vars", "saturation_level", global.saturation_level);
	ini_write_real("Vars", "time_speed", singleplayer_setting_for_save("TimeSpeed"));
	ini_write_real("Vars", "godmode", singleplayer_setting_for_save("GodMode"));
	ini_write_real("Vars", "map_id", global.MapID);
	ini_write_real("Vars", "player_character_seed", global.player_character_seed);
	ini_write_real("Vars", "player_inaccuracy", singleplayer_setting_for_save("PlayerInaccuracy"));
	ini_write_real("Vars", "enemy_can_move", singleplayer_setting_for_save("EnemyCanMove"));
	ini_write_real("Vars", "draw_bullet_impact", singleplayer_setting_for_save("draw_bullet_impact"));
	ini_write_real("Vars", "draw_damage", singleplayer_setting_for_save("draw_damage"));
	ini_write_real("Vars", "camera_crosshair_shake", singleplayer_setting_for_save("ViewShake"));
	ini_write_real("Vars", "admin_hud", singleplayer_setting_for_save("draw_advanced_hud"));
	ini_write_real("Vars", "draw_particles", global.DrawParticles);
	ini_write_real("Vars", "draw_fog", singleplayer_setting_for_save("draw_fog"));
	ini_write_real("Vars", "draw_other_models", singleplayer_setting_for_save("draw_other_models"));
	ini_write_real("Vars", "sound_gain", global.sound_gain);
	ini_write_real("Vars", "bloom_shader", global.bloom_shader);
	ini_write_real("Vars", "enemy_visibility", singleplayer_setting_for_save("enemy_visibility"));
	ini_write_real("Vars", "gui_scale", global.gui_scale);
	ini_write_real("Vars", "window_width", global.window_width);
	ini_write_real("Vars", "window_height", global.window_height);
	ini_write_real("Vars", "windowed", window_get_fullscreen());
	ini_write_real("Vars", "clear_particles_timer", global.clear_particles_timer);
	ini_write_real("Vars", "anti_aliasing", global.anti_aliasing);
	ini_write_string("Network", "server_ip", global.saved_server_ip);
	ini_write_real("Network", "server_port", global.saved_server_port);
	ini_write_real("Vars", "saturation_shader", global.saturation_shader);
	ini_write_string("Language", "language", global.language);
	
	for (var i = 0; i < array_length(global.map_rounds); i++) {
	    for (var j = 0; j < array_length(global.map_rounds[i]); j++) {
	        var key = "map_rounds_" + string(i) + "_" + string(j);
	        ini_write_real("Map_rounds", key, global.map_rounds[i][j]);
	    }
	}
	ini_write_real("Vars", "Weather", singleplayer_setting_for_save("Weather"));
	ini_write_real("Vars", "healing", singleplayer_setting_for_save("healing"));
	ini_write_real("Vars", "random_spawn", singleplayer_setting_for_save("random_spawn"));
	ini_write_real("Vars", "sudo", singleplayer_setting_for_save("sudo"));
	ini_write_real("Vars", "HitBoxAlpha", singleplayer_setting_for_save("HitBoxAlpha"));
	ini_write_real("Vars", "field_view", singleplayer_setting_for_save("fov"));
	ini_write_real("Vars", "instance_culling", singleplayer_setting_for_save("instance_culling"));
	ini_write_real("Vars", "draw_fov", singleplayer_setting_for_save("draw_fov"));
	ini_write_real("Vars", "draw_head_hb", singleplayer_setting_for_save("draw_head_hb"));
	ini_write_real("Vars", "draw_body_hb", singleplayer_setting_for_save("draw_body_hb"));
	ini_write_real("Vars", "draw_arm_hb", singleplayer_setting_for_save("draw_arm_hb"));
	ini_write_real("Vars", "draw_leg_hb", singleplayer_setting_for_save("draw_leg_hb"));
	ini_close();
	#endregion
	
	#region Save crosshair settings
	if(file_exists("crosshair.json")){
		file_delete("crosshair.json");
	}
	var crosshair_file = file_text_open_write("crosshair.json");
	file_text_write_string(crosshair_file, json_stringify(global.cs_conf));
	file_text_close(crosshair_file);
	#endregion
	#region Save keyboard input
	if(file_exists("save_keyboard_input.ini")){
		file_delete("save_keyboard_input.ini");	
	}
	ini_open("save_keyboard_input.ini");
	ini_write_real("keyboard_inputs", "ds_list_key_binds_size", ds_list_size(global.KeyBinds));
	for (var i = 0; i < ds_list_size(global.KeyBinds); i++){
		ini_write_string("keyboard_inputs", "ds_list_key_bind_" + string(i), string(global.KeyBinds[| i]));
	}	
	ini_close();
	#endregion
	
	#region Save inventory
	if(file_exists("save_inventory.ini")){
		file_delete("save_inventory.ini");
	}
	ini_open("save_inventory.ini");
	ini_write_string("Inventory", "Inventory", ds_grid_write(global.Inventory));
	ini_write_string("Inventory", "Mouse", ds_grid_write(global.MouseSlot));
	ini_write_string("Inventory", "UnlockedItems", ds_list_write(global.unlocked_items));
	ini_close();
	#endregion
	
	#region Save player ep stats
	if(file_exists("game.json")){
		file_delete("game.json");
	}
	var json_string = json_stringify(global.game_struct);
	var file = file_text_open_write("game.json");
	file_text_write_string(file, json_string);
	file_text_close(file);
	#endregion
	
	#region Save upgrades
	if(file_exists("upgrades.json")){
		file_delete("upgrades.json");
	}
	json_string = json_stringify(global.built_upgrades);
	file = file_text_open_write("upgrades.json");
	file_text_write_string(file, json_string);
	file_text_close(file);
	#endregion
	
	#region Save player stats
	if(file_exists("player_stats.json")){
		file_delete("player_stats.json");
	}
	json_string = json_stringify(global.player_stats);
	file = file_text_open_write("player_stats.json");
	file_text_write_string(file, json_string);
	file_text_close(file);
	#endregion
}

function load_game(){
	

	global.draw_damage = false;
	global.aberration_level = 0;
	global.saturation_level = 1.25;
	global.TimeSpeed = 15;
	global.GodMode = false;
	global.MapID = MAP.Desert;
	global.PlayerInaccuracy = 1;
	global.EnemyCanMove = 1;
	global.draw_bullet_impact = 1;
	global.ViewShake = 1;
	global.draw_advanced_hud = 0;
	global.DrawParticles = 1;
	global.draw_fog = true;
	global.draw_other_models = 0;
	global.sound_gain = 100;
	global.bloom_shader = 1;
	global.enemy_visibility = 0;
	global.gui_scale = 2;
	global.window_width = 1920;
	global.window_height = 1080;
	global.anti_aliasing = 0;
	global.draw_hud = true;
	global.sudo = false;
	global.saved_server_ip = "127.0.0.1";
	global.saved_server_port = 50000;
	global.clear_particles_timer = 10 * game_get_speed(gamespeed_fps);
	global.saturation_shader = true;
	global.language = "en";
	
	#region Load game
	if(file_exists("save_game.ini")){
		ini_open("save_game.ini");
		global.aberration_level = ini_read_real("Vars", "aberration_level", global.aberration_level);
		global.saturation_level = ini_read_real("Vars", "saturation_level", global.saturation_level);
		global.TimeSpeed = ini_read_real("Vars", "time_speed", global.TimeSpeed);
		global.GodMode = ini_read_real("Vars", "godmode", global.GodMode);
		global.MapID = ini_read_real("Vars", "map_id", global.MapID);	
		global.player_character_seed = ini_read_real("Vars", "player_character_seed", global.player_character_seed);
		global.PlayerInaccuracy = ini_read_real("Vars", "player_inaccuracy", global.PlayerInaccuracy);
		global.EnemyCanMove = ini_read_real("Vars", "enemy_can_move", global.EnemyCanMove);
		global.draw_bullet_impact = ini_read_real("Vars", "draw_bullet_impact", global.draw_bullet_impact);
		global.draw_damage = ini_read_real("Vars", "draw_damage", global.draw_damage);
		global.ViewShake = ini_read_real("Vars", "camera_crosshair_shake", global.ViewShake);
		global.draw_advanced_hud = ini_read_real("Vars", "admin_hud", global.draw_advanced_hud);
		global.DrawParticles = ini_read_real("Vars", "draw_particles", global.DrawParticles);
		global.draw_fog = ini_read_real("Vars", "draw_fog", global.draw_fog);
		global.draw_other_models = ini_read_real("Vars", "draw_other_models", global.draw_other_models);
		global.sound_gain = ini_read_real("Vars", "sound_gain", global.sound_gain);
		global.bloom_shader = ini_read_real("Vars", "bloom_shader", ini_read_real("Vars", "toggle_bloom_shader", global.bloom_shader));
		global.enemy_visibility = ini_read_real("Vars", "enemy_visibility", global.enemy_visibility);
		global.Weather = ini_read_real("Vars", "Weather", global.Weather);
		global.healing = ini_read_real("Vars", "healing", global.healing);
		global.random_spawn = ini_read_real("Vars", "random_spawn", global.random_spawn);
		global.sudo = ini_read_real("Vars", "sudo", global.sudo);
		global.HitBoxAlpha = ini_read_real("Vars", "HitBoxAlpha", global.HitBoxAlpha);
		global.fov = ini_read_real("Vars", "field_view", global.fov);
		global.instance_culling = ini_read_real("Vars", "instance_culling", global.instance_culling);
		global.draw_fov = ini_read_real("Vars", "draw_fov", global.draw_fov);
		global.draw_head_hb = ini_read_real("Vars", "draw_head_hb", global.draw_head_hb);
		global.draw_body_hb = ini_read_real("Vars", "draw_body_hb", global.draw_body_hb);
		global.draw_arm_hb = ini_read_real("Vars", "draw_arm_hb", global.draw_arm_hb);
		global.draw_leg_hb = ini_read_real("Vars", "draw_leg_hb", global.draw_leg_hb);
		global.gui_scale = ini_read_real("Vars", "gui_scale", global.gui_scale);
		global.window_width = ini_read_real("Vars", "window_width", global.window_width);
		global.window_height = ini_read_real("Vars", "window_height", global.window_height);
		global.clear_particles_timer = ini_read_real("Vars", "clear_particles_timer", global.clear_particles_timer);
		global.anti_aliasing = ini_read_real("Vars", "anti_aliasing", global.anti_aliasing);
		global.saved_server_ip = ini_read_string("Network", "server_ip", global.saved_server_ip);
		global.saved_server_port = ini_read_real("Network", "server_port", global.saved_server_port);
		global.saturation_shader = ini_read_real("Vars", "saturation_shader", global.saturation_shader);
		global.language = ini_read_string("Language", "language", global.language);
		window_set_fullscreen(ini_read_real("Vars", "windowed", true));
		
		global.map_rounds = array_create(MAP.Total);
		for (var i = 0; i < MAP.Total; i++) {
		    global.map_rounds[i] = array_create(3);
		    for (var j = 0; j < 3; j++) {
		        var key = "map_rounds_" + string(i) + "_" + string(j);
		        global.map_rounds[i][j] = ini_read_real("Map_rounds", key, -1);
		    }
		}
		ini_close();
	}
	
	#endregion
	
	#region Load crosshair settings
	if(file_exists("crosshair.json")){
		var crosshair_file = file_text_open_read("crosshair.json");
		var crosshair_json = file_text_read_string(crosshair_file);
		file_text_close(crosshair_file);
		global.cs_conf = json_parse(crosshair_json);
	}
	#endregion
	#region Load keyboard input
	if(file_exists("save_keyboard_input.ini")){
		ini_open("save_keyboard_input.ini");
		ds_list_clear(global.KeyBinds);
		var list_size = ini_read_real("keyboard_inputs", "ds_list_key_binds_size", 0);
		for (var i = 0; i < list_size; i++){
		    var item_value = ini_read_real("keyboard_inputs", "ds_list_key_bind_" + string(i), 0);
		    ds_list_add(global.KeyBinds, item_value);
		}
		while(ds_list_size(global.KeyBinds) < KEY.Total){
			var missing_index = ds_list_size(global.KeyBinds);
			ds_list_add(global.KeyBinds, global.DefaultKeyBinds[| missing_index]);
		}
		ini_close();
	}
	#endregion
	
	#region Load inventory
	if(file_exists("save_inventory.ini")){
	    ini_open("save_inventory.ini");
	    ds_grid_read(global.Inventory, ini_read_string("Inventory", "Inventory", ITEM.None));
	    ds_grid_read(global.MouseSlot, ini_read_string("Inventory", "Mouse", ITEM.None));
		var unlocked = ds_list_create();
		ds_list_read(unlocked, ini_read_string("Inventory", "UnlockedItems", ITEM.None));

		for(var i = 0; i < ds_list_size(unlocked); i++){
			var item_id = unlocked[| i];
			global.ItemIndex[# item_id, ITEMSTATS.is_locked] = false;
			if(ds_list_find_index(global.unlocked_items, item_id) == -1){
				ds_list_add(global.unlocked_items, item_id);
			}
		}

		ds_list_destroy(unlocked);
	    ini_close();	
	}
	#endregion
	
	#region Load player ep stats
	if (file_exists("game.json")) {
	    var file = file_text_open_read("game.json");
	    var json_string = file_text_read_string(file);
	    file_text_close(file);
	    global.game_struct = json_parse(json_string);
		set_current_enemy();
	}
	#endregion
	
	#region Load upgrades
	if (file_exists("upgrades.json")) {
	    var file = file_text_open_read("upgrades.json");
	    var json_string = file_text_read_string(file);
	    file_text_close(file);
	    global.built_upgrades = json_parse(json_string);
		for (var i = 0; i < ITEM.Total; i++) {
		        if (global.ItemIndex[# i, ITEMSTATS.Type] == "Weapon") {
		            var upgs = global.built_upgrades[$ string(i)];
		            if (upgs == undefined) continue;
            
		            // Aplikujeme upgrady pouze pokud jsou ve structu nastaveny na true
		            if (upgs.ammo)        global.ItemIndex[# i, ITEMSTATS.MaxAmmo]          = round(global.ItemIndex[# i, ITEMSTATS.BaseMaxAmmo] * AMMO_UPG);
		            if (upgs.reload)      global.ItemIndex[# i, ITEMSTATS.ReloadSpeed]      = global.ItemIndex[# i, ITEMSTATS.BaseReloadSpeed] * RELOAD_UPG;
		            if (upgs.equip)       global.ItemIndex[# i, ITEMSTATS.EquipTime]        = global.ItemIndex[# i, ITEMSTATS.BaseEquipTime] * EQUIP_UPG;
		            if (upgs.movement)    global.ItemIndex[# i, ITEMSTATS.MovingSpdMul]     = min(global.ItemIndex[# i, ITEMSTATS.BaseMovingSpdMul] * MV_UPG, 1);
		            if (upgs.penetration) global.ItemIndex[# i, ITEMSTATS.PenetrationPower]  = min(global.ItemIndex[# i, ITEMSTATS.BasePenetrationPower] * PEN_UPG, 1);
		            if (upgs.damage)      global.ItemIndex[# i, ITEMSTATS.Damage]           = global.ItemIndex[# i, ITEMSTATS.BaseDamage] * DMG_UPG;
		        }
		    }
	}
	#endregion
	
	#region Load player stats
	if (file_exists("player_stats.json")) {
	    var file = file_text_open_read("player_stats.json");
	    var json_string = file_text_read_string(file);
	    file_text_close(file);
		var loaded_stats = json_parse(json_string);
	    struct_merge_data(global.player_stats, loaded_stats);
		
	    global.player_stats.Get_KD = function(against_player = false) {
		var stat_prefix = against_player ? "Player_" : "Bot_";
		var numerator = global.player_stats[$ stat_prefix + "Kills"];
		var denominator = global.player_stats[$ stat_prefix + "Deaths"];
		return denominator > 0 ? numerator / denominator : 0;
	}
		global.player_stats.Get_headshot_percentage = function(against_player = false) {
		var stat_prefix = against_player ? "Player_" : "Bot_";
		var numerator = global.player_stats[$ stat_prefix + "Headshots"];
		var denominator = global.player_stats[$ stat_prefix + "Kills"];
		return denominator > 0 ? numerator / denominator * 100 : 0;
	}
		global.player_stats.Get_headhit_percentage = function(against_player = false) {
		var stat_prefix = against_player ? "Player_" : "Bot_";
		var numerator = global.player_stats[$ stat_prefix + "Headshot_hits"];
		var denominator = global.player_stats[$ stat_prefix + "Hit_shots"];
		return denominator > 0 ? numerator / denominator * 100 : 0;
	}
		global.player_stats.Get_accuracy = function() {
			return (global.player_stats.All_shots > 0)
				? clamp((global.player_stats.Bot_Hit_shots + global.player_stats.Player_Hit_shots) / global.player_stats.All_shots * 100, 0, 100)
				: 0;
		}
	}
	#endregion
	
}
