/// @description console_preset(console)
function console_preset(argument0) {
	var c = argument0;
	if(ds_map_exists(c, "terminal_mode") && c[? "terminal_mode"]){
		var terminal_instance = instance_find(oTerminal, 0);
		if(instance_exists(terminal_instance)){
			terminal_instance.terminal_add_suggestions(c);
		}
		c[? "preset"] = true;
		return;
	}

	var r = (global.cs_conf.color >> 16) & 0xFF;
	var g = (global.cs_conf.color >> 8) & 0xFF;
	var b = global.cs_conf.color & 0xFF;
	var fullscreen = window_get_fullscreen();
	var sudo_text = " (sudo)";

	console_add(c, "sudo su (singleplayer/host)");
	console_add(c, "sudo <player id> (host)");
	console_add(c, "kick player <player id> (multiplayer)" + sudo_text);
	console_add(c, "get id");
	console_add(c, "game restart" + sudo_text);
	console_add(c, "game exit");
	console_add(c, "reset game (main menu)" + sudo_text);
	console_add(c, "room restart" + sudo_text);
	console_add(c, "godmode {0,1} " + string(global.GodMode) + sudo_text);
	console_add(c, "healing {0,1} " + string(global.healing) + sudo_text);
	console_add(c, "random spawn {0,1} " + string(global.random_spawn) + " (multiplayer)" + sudo_text);
	console_add(c, "give item <item id>" + sudo_text);
	console_add(c, "change team {0=police,1=terrorist} " + string(global.player_stats.Player_team - 1) + sudo_text);
	console_add(c, "set money <amount> [player id]" + sudo_text);
	console_add(c, "set lifes <amount> (singleplayer)" + sudo_text);
	console_add(c, "set dynamic crosshair {0,1} " + string(global.cs_conf.dynamic));
	console_add(c, "set crosshair alpha <0;1> " + string(global.cs_conf.alpha));
	console_add(c, "draw bullet impact {0,1} " + string(global.draw_bullet_impact) + sudo_text);
	console_add(c, "draw advanced hud {0,1} " + string(global.draw_advanced_hud));
	console_add(c, "set hitbox alpha <0;1> " + string(global.HitBoxAlpha) + sudo_text);
	console_add(c, "draw head hb " + string(real(global.draw_head_hb == -1 ? global.draw_other_models : global.draw_head_hb)));
	console_add(c, "draw body hb " + string(real(global.draw_body_hb == -1 ? global.draw_other_models : global.draw_body_hb)));
	console_add(c, "draw leg hb " + string(real(global.draw_leg_hb == -1 ? global.draw_other_models : global.draw_leg_hb)));
	console_add(c, "draw arm hb " + string(real(global.draw_arm_hb == -1 ? global.draw_other_models : global.draw_arm_hb)));
	console_add(c, "set fullscreen {0,1} " + string(fullscreen));
	console_add(c, "set enemy movement {0,1} " + string(global.EnemyCanMove) + sudo_text);
	console_add(c, "set console height " + string(global.ConsoleHeight));
	console_add(c, "set console width " + string(global.ConsoleWidth));
	console_add(c, "set gui scale <1;2> " + string(global.gui_scale));
	console_add(c, "draw fov {0,1} " + string(global.draw_fov));
	console_add(c, "set fov angle <0;360> " + string(global.fov) + sudo_text);
	console_add(c, "toggle bloom {0,1} " + string(global.bloom_shader));
	console_add(c, "set time speed " + string(global.TimeSpeed) + sudo_text);
	console_add(c, "set time <minutes>" + sudo_text);
	console_add(c, "set buy time <seconds>" + sudo_text);
	console_add(c, "toggle camera shake {0,1} " + string(global.ViewShake) + sudo_text);
	console_add(c, "set inaccuracy modifier <value> [player id] " + string(global.PlayerInaccuracy) + sudo_text);
	console_add(c, "clear particles {0,1}");
	console_add(c, "draw particles {0,1} " + string(global.DrawParticles));
	console_add(c, "draw fog {0,1} " + string(global.draw_fog) + sudo_text);
	console_add(c, "toggle culling {0,1} " + string(global.instance_culling) + sudo_text);
	console_add(c, "set weather {0,1,2}" + sudo_text);
	console_add(c, "set crosshair color " + string(r) + string(g) + string(b));
	console_add(c, "draw other models {0,1} " + string(global.draw_other_models) + sudo_text);
	console_add(c, "draw damage {0,1} " + string(global.draw_damage) + sudo_text);
	console_add(c, "set window size " + string(global.window_width) + " " + string(global.window_height));
	console_add(c, "set player rating (ES) " + string(IS_NET ? global.game_struct.Multi_ep : global.game_struct.Single_ep) + sudo_text);
	console_add(c, "set enemy visibility {0,1} " + string(global.enemy_visibility) + sudo_text);
	console_add(c, "set enemy rating " + string(convert_back(global.game_struct.Enemy_ep[global.game_struct.Current_game])) + sudo_text);
	console_add(c, "set played games " + string(IS_NET ? global.game_struct.Multi_history.Played_games : global.game_struct.Played_games) + sudo_text);
	console_add(c, "set saturation " + string(global.saturation_level));
	console_add(c, "set aberration " + string(global.aberration_level));
	console_add(c, "set clear timer " + string(global.clear_particles_timer));
	console_add(c, "get latency");
	console_add(c, "unlock all items {0,1} (singleplayer)" + sudo_text);
	console_add(c, "set crosshair scale " + string(global.cs_conf.scale));
	console_add(c, "draw hud {0,1} " + string(global.draw_hud));
	c[? "preset"] = true;
}
