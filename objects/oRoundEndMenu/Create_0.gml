event_inherited();
if (IS_NET && instance_exists(global.local_player)
&& global.local_player.stats.Health_points <= 0 && !instance_exists(oSpectateControl)) {
	instance_create_layer(global.local_player.x, global.local_player.y, "OtherO", oSpectateControl);
}
draw_set_font(set_font("GUI_small"));
round_end_width_tab = 512 * global.gui_scale;
round_end_height_tab = max(512 * global.gui_scale, 704);

zui_set_size(round_end_width_tab, round_end_height_tab);

with (zui_create(0, 0, objUIWindowCaption, depth - 1)) {
	caption = "Round end";
	draggable = 1;
}

title_color = MAIN_COLOR;
title_string = "Round won";
title_position_x = zui_get_width() * .5;
title_position_y = zui_get_height() * .1 + 24/global.gui_scale;
base_position_y = zui_get_height() * .2 + 24/global.gui_scale;
gap = 128;
spectate_respawn = !IS_NET && instance_exists(oSpectateControl)
	&& instance_exists(global.local_player)
	&& global.local_player.stats.Health_points <= 0;
can_respawn = spectate_respawn && global.player_stats.Lifes > 0
	&& instance_exists(oGameController) && !oGameController.round_ended;
test_respawn = spectate_respawn || (IS_NET
	&& instance_exists(global.local_player)
	&& global.local_player.stats.Health_points <= 0
	&& !oNetworkManager.round_resolved);

if(test_respawn){
	title_color = c_gray;
	title_string = "Spectating";
}else if(instance_exists(oGameController) && oGameController.player_win == false){
	title_color = c_red;
	title_string = "Round lost";	
}

#region Rank callbacks
rank_callbacks = [    
    function(){ ui_show_popup(global.RankIndex[# RankType.Unranked, RankStat.Name], "Min R: " + string(global.RankIndex[# RankType.Unranked, RankStat.Ep]), "OK", -1, 288 * global.gui_scale, 64 * global.gui_scale, -1, -1); },
    function(){ ui_show_popup(global.RankIndex[# RankType.SilverI, RankStat.Name], "Min R: " + string(global.RankIndex[# RankType.SilverI, RankStat.Ep]), "OK", -1, 288 * global.gui_scale, 64 * global.gui_scale, -1, -1); },
    function(){ ui_show_popup(global.RankIndex[# RankType.SilverII, RankStat.Name], "Min R: " + string(global.RankIndex[# RankType.SilverII, RankStat.Ep]), "OK", -1, 288 * global.gui_scale, 64 * global.gui_scale, -1, -1); },
    function(){ ui_show_popup(global.RankIndex[# RankType.SilverIII, RankStat.Name], "Min R: " + string(global.RankIndex[# RankType.SilverIII, RankStat.Ep]), "OK", -1, 288 * global.gui_scale, 64 * global.gui_scale, -1, -1); },
    function(){ ui_show_popup(global.RankIndex[# RankType.SilverIV, RankStat.Name], "Min R: " + string(global.RankIndex[# RankType.SilverIV, RankStat.Ep]), "OK", -1, 288 * global.gui_scale, 64 * global.gui_scale, -1, -1); },
    function(){ ui_show_popup(global.RankIndex[# RankType.SilverV, RankStat.Name], "Min R: " + string(global.RankIndex[# RankType.SilverV, RankStat.Ep]), "OK", -1, 288 * global.gui_scale, 64 * global.gui_scale, -1, -1); },
    function(){ ui_show_popup(global.RankIndex[# RankType.SilverMaster, RankStat.Name], "Min R: " + string(global.RankIndex[# RankType.SilverMaster, RankStat.Ep]), "OK", -1, 288 * global.gui_scale, 64 * global.gui_scale, -1, -1); },
    function(){ ui_show_popup(global.RankIndex[# RankType.GoldI, RankStat.Name], "Min R: " + string(global.RankIndex[# RankType.GoldI, RankStat.Ep]), "OK", -1, 288 * global.gui_scale, 64 * global.gui_scale, -1, -1); },
    function(){ ui_show_popup(global.RankIndex[# RankType.GoldII, RankStat.Name], "Min R: " + string(global.RankIndex[# RankType.GoldII, RankStat.Ep]), "OK", -1, 288 * global.gui_scale, 64 * global.gui_scale, -1, -1); },
    function(){ ui_show_popup(global.RankIndex[# RankType.GoldIII, RankStat.Name], "Min R: " + string(global.RankIndex[# RankType.GoldIII, RankStat.Ep]), "OK", -1, 288 * global.gui_scale, 64 * global.gui_scale, -1, -1); },
    function(){ ui_show_popup(global.RankIndex[# RankType.GoldIV, RankStat.Name], "Min R: " + string(global.RankIndex[# RankType.GoldIV, RankStat.Ep]), "OK", -1, 288 * global.gui_scale, 64 * global.gui_scale, -1, -1); },
    function(){ ui_show_popup(global.RankIndex[# RankType.GoldMaster, RankStat.Name], "Min R: " + string(global.RankIndex[# RankType.GoldMaster, RankStat.Ep]), "OK", -1, 288 * global.gui_scale, 64 * global.gui_scale, -1, -1); },
    function(){ ui_show_popup(global.RankIndex[# RankType.DiamondI, RankStat.Name], "Min R: " + string(global.RankIndex[# RankType.DiamondI, RankStat.Ep]), "OK", -1, 288 * global.gui_scale, 64 * global.gui_scale, -1, -1); },
    function(){ ui_show_popup(global.RankIndex[# RankType.DiamondII, RankStat.Name], "Min R: " + string(global.RankIndex[# RankType.DiamondII, RankStat.Ep]), "OK", -1, 288 * global.gui_scale, 64 * global.gui_scale, -1, -1); },
    function(){ ui_show_popup(global.RankIndex[# RankType.DiamondIII, RankStat.Name], "Min R: " + string(global.RankIndex[# RankType.DiamondIII, RankStat.Ep]), "OK", -1, 288 * global.gui_scale, 64 * global.gui_scale, -1, -1); },
    function(){ ui_show_popup(global.RankIndex[# RankType.DiamondMaster, RankStat.Name], "Min R: " + string(global.RankIndex[# RankType.DiamondMaster, RankStat.Ep]), "OK", -1, 288 * global.gui_scale, 64 * global.gui_scale, -1, -1); },
    function(){ ui_show_popup(global.RankIndex[# RankType.AssaultEliteI, RankStat.Name], "Min R: " + string(global.RankIndex[# RankType.AssaultEliteI, RankStat.Ep]), "OK", -1, 288 * global.gui_scale, 64 * global.gui_scale, -1, -1); },
    function(){ ui_show_popup(global.RankIndex[# RankType.AssaultEliteII, RankStat.Name], "Min R: " + string(global.RankIndex[# RankType.AssaultEliteII, RankStat.Ep]), "OK", -1, 288 * global.gui_scale, 64 * global.gui_scale, -1, -1); },
    function(){ ui_show_popup(global.RankIndex[# RankType.AssaultMaster, RankStat.Name], "Min R: " + string(global.RankIndex[# RankType.AssaultMaster, RankStat.Ep]), "OK", -1, 288 * global.gui_scale, 64 * global.gui_scale, -1, -1); },
    function(){ ui_show_popup(global.RankIndex[# RankType.VersatileMaster, RankStat.Name], "Min R: " + string(global.RankIndex[# RankType.VersatileMaster, RankStat.Ep]), "OK", -1, 288 * global.gui_scale, 64 * global.gui_scale, -1, -1); },
    function(){ ui_show_popup(global.RankIndex[# RankType.ExperiencedVersatileMaster, RankStat.Name], "Min R: " + string(global.RankIndex[# RankType.ExperiencedVersatileMaster, RankStat.Ep]), "OK", -1, 288 * global.gui_scale, 64 * global.gui_scale, -1, -1); },
    function(){ ui_show_popup(global.RankIndex[# RankType.SupremeMaster, RankStat.Name], "Min R: " + string(global.RankIndex[# RankType.SupremeMaster, RankStat.Ep]), "OK", -1, 288 * global.gui_scale, 64 * global.gui_scale, -1, -1); },
    function(){ ui_show_popup(global.RankIndex[# RankType.GlobalMaster, RankStat.Name], "Min R: " + string(global.RankIndex[# RankType.GlobalMaster, RankStat.Ep]), "OK", -1, 288 * global.gui_scale, 64 * global.gui_scale, -1, -1); }
];

#endregion

#region Callbacks

popup_respawn_callback_positive = function(){
	if (IS_NET && !oNetworkManager.round_resolved && global.local_player.stats.Health_points <= 0) return;
	if(!instance_exists(oNetworkManager)){
		if(instance_exists(oGameController) && (!oGameController.round_ended || instance_exists(oSpectateControl))){
			oGameController.next_round_requested = true;
			if(!oGameController.round_ended) round_end("Loss");
			return;
		}
		instance_activate_all();
		with(objZUIMain){
			zui_destroy();	
		}
		room_restart();	
	}else{
		with(objZUIMain){zui_destroy();}
		if(oNetworkManager.is_server){
			process_server_respawn();
		}else{
			send_player_respawn_request();
		}
	}
};

respawn_callback = function(){
	if (IS_NET && !oNetworkManager.round_resolved && global.local_player.stats.Health_points <= 0) {
		with(oSpectateControl) begin_spectate();
		return;
	}
	if(can_respawn && instance_exists(oGameController) && !oGameController.round_ended){
		if(!instance_exists(global.local_player)) return;
		with(global.local_player){
			x = global.player_stats.Respawn_point[0];
			y = global.player_stats.Respawn_point[1];
			current_building_id = -1;
			var respawn_roof = roof_at_position(x, y);
			if(respawn_roof != noone){
				current_building_id = respawn_roof.building_id;
				with(oRoof){
					if(building_id == other.current_building_id){
						target_alpha = 0;
						image_alpha = 0;
					}
				}
			}
			stats.Health_points = stats.Max_health_points;
			stats.Damage_health_points = stats.Max_health_points;
			stats.Stamina_points = global.player_stats.Max_stamina;
			stats.Damage_stamina_points = global.player_stats.Max_stamina;
			HPTimer = -1;
			HPHealingTimer = -1;
			StaminaTimer = -1;
			StaminaHealingTimer = -1;
			death_handled = false;
			laser_respawn_timer = round(game_get_speed(gamespeed_fps) * 1.5);
			visible = true;
			Visible = true;
			depth -= 1;
			moving_state = STATES_PLAYER.none_state;
			shield_equip = false;
			Flashed = false;
			FlashedAlpha = 0;
			FlashedBackGround = -1;
			image_index = TEXTURES.no_weapon;
			anim_base = TEXTURES.no_weapon;
			LegHB.visible = false;
			Legs.visible = true;
			Legs.Visible = true;
			HeadHB.image_index = HITBOX.Head;
			BodyHB.image_index = HITBOX.BodyNoWeapon;
			ArmHB.image_index = HITBOX.ArmNoWeapon;
			WX = 8;
			WY = 8;
			if(instance_exists(Knife)) Knife.visible = true;
			Reloading = false;
			ReloadTime = 0;
			ReloadTimer = -1;
			equip_timer = -1;
			shooting = false;
			ShootTimer = -1;
			CanShoot = true;
			player_can_shoot = true;
			RelativeSpeedX = 0;
			RelativeSpeedY = 0;
			XSpeed = 0;
			YSpeed = 0;
		}
		with(oSpectateControl) instance_destroy();
		oDraw.spectating = false;
		oDraw.spectate_target = noone;
		oDraw.RespawnMenu = false;
		if (oDraw.BackGround >= 0 && surface_exists(oDraw.BackGround)) surface_free(oDraw.BackGround);
		oDraw.BackGround = -1;
		oDraw.alarm[0] = -1;
		with(objZUIMain) zui_destroy();
		return;
	}
	if(spectate_respawn && instance_exists(oGameController) && !oGameController.round_ended){
		ui_show_popup("Surrender round?", "This round will count as a loss.", "Yes", "No", 288 * global.gui_scale, 128 * global.gui_scale, popup_respawn_callback_positive, -1);
	}else{
		ui_show_popup("Continue?", "Continue", "Yes", "No", 288 * global.gui_scale, 128 * global.gui_scale, popup_respawn_callback_positive, -1);
	}
};

popup_exit_callback_positive = function(){
	// Ukonceni probehne az po navratu z callbacku tlacitka.
	oDraw.alarm[11] = 1;
};

exit_callback = function(){
	ui_show_popup("Exit the game?", "Exit", "Yes", "No", 288 * global.gui_scale, 128 * global.gui_scale, popup_exit_callback_positive, -1);		
};

popup_main_menu_callback_positive = function(){
	// Pred prechodem probudime i objekty uspane pauzou nebo vzdalenosti.
	instance_activate_all();
	with(objZUIMain){
		zui_destroy();
	}
	save_game();
	audio_stop_all();
	with (oNetworkManager) instance_destroy();
	room_goto(rm_main_menu);
};

main_menu_callback = function(){
	ui_show_popup("Leave to the main menu?", "Leave", "Yes", "No", 288 * global.gui_scale, 128 * global.gui_scale, popup_main_menu_callback_positive, -1);	
};
#endregion

draw_set_font(set_font("Title"));
with (zui_create(title_position_x - string_width(tr(string_replace_all(title_string, " ", "_")))/2, title_position_y, objUILabel)) {
	font = set_font("Title");
	color = other.title_color;
	caption = other.title_string;
}
draw_set_font(set_font("GUI_small"));

#region Current player rank
text_gap = sprite_get_height(spr_Icons) * global.gui_scale;
rank_position = ers_player_rank();

rank_image_size_width = sprite_get_width(spr_ranks) * global.gui_scale;
rank_image_size_height = sprite_get_height(spr_ranks) * global.gui_scale;
current_rank_x = zui_get_width() * .5;

with (zui_create(current_rank_x - rank_image_size_width/2, base_position_y, objUIImage)) {
	zui_set_anchor(0, 0);
	zui_set_size(other.rank_image_size_width, other.rank_image_size_height);
	sprite = spr_ranks;
	sprite_image_index = other.rank_position;
	sprite_width_size = other.rank_image_size_width;
	sprite_height_size = other.rank_image_size_height;
    callback = other.rank_callbacks[other.rank_position];
}

with (zui_create(current_rank_x - string_width("VS")/2, base_position_y + rank_image_size_height*1.5, objUILabel)) {
	font = set_font("Console");
	color = MAIN_COLOR;
	caption = "VS";
}

if (IS_NET) {
	var ratings = [];
	var deviations = [];
	var opponents_ranked = true;
	with (oPlayer) {
		if (!is_remote || stats.Team == TEAM.NONE || stats.Team == global.local_player.stats.Team) continue;
		var rating = server_player_state_value(network_id, "rating_ep", undefined);
		if (server_player_state_value(network_id, "rating_games", 0) < TRACKING_PERIOD / 2 || is_undefined(rating)) {
			opponents_ranked = false;
			continue;
		}
		array_push(ratings, rating);
		array_push(deviations, server_player_state_value(network_id, "rating_rd", convert_to_eggy_scale(RD_START, true)));
	}
	rank_position = opponents_ranked && array_length(ratings) > 0 ? get_rank(calculate_team_ep(ratings, deviations)) : RankType.Unranked;
} else {
	rank_position = get_rank(global.game_struct.Enemy_ep[global.game_struct.Current_game]);
}
rank_image_size_width = sprite_get_width(spr_ranks) * global.gui_scale;
rank_image_size_height = sprite_get_height(spr_ranks) * global.gui_scale;
current_rank_x = zui_get_width() * .5;

with (zui_create(current_rank_x - rank_image_size_width/2, base_position_y + rank_image_size_height*1.5 + string_height("a"), objUIImage)) {
	zui_set_anchor(0, 0);
	zui_set_size(other.rank_image_size_width, other.rank_image_size_height);
	sprite = spr_ranks;
	sprite_image_index = other.rank_position;
	sprite_width_size = other.rank_image_size_width;
	sprite_height_size = other.rank_image_size_height;
    callback = other.rank_callbacks[other.rank_position];
}
#endregion

#region Buttons
offset_y = clamp(128 * global.gui_scale, 144, 224);
button_width = 128 * global.gui_scale;
button_height = 32 * global.gui_scale;
button_spacing = round(button_height * 1.2);
button_start_y = min(round(zui_get_height() * .7 - offset_y),
	zui_get_height() - button_height - button_spacing * 6 - 24 * global.gui_scale);
with(zui_create(zui_get_width() * .5, button_start_y + button_spacing, objUIButton)){
	zui_set_anchor(0.5, 0);
	zui_set_width(other.button_width);
	zui_set_height(other.button_height);
	caption = "Damage table";
	callback = function(){
		with(zui_main()){
			var _black = zui_create(0, 0, objUIBlack, -1000);
			with (zui_create(zui_get_width() * 0.5, zui_get_height() * 0.5, oDamageTable, -1000)) {
				black = _black;
				alpha = global.gui_alpha * 2.25; alpha_value = 0;
				window_id = id;
			}
		}
	};
}

with(zui_create(zui_get_width() * .5, button_start_y + button_spacing*2, objUIButton)){
	zui_set_anchor(0.5, 0);
	zui_set_width(other.button_width);
	zui_set_height(other.button_height);
	caption = "Settings";
	callback = function(){
		open_ingame_settings();
	};
}

spectate_button = noone;
if (instance_exists(oSpectateControl)) oSpectateControl.refresh_candidates();
if((spectate_respawn || (IS_NET && oNetworkManager.round_resolved && instance_exists(oSpectateControl)))
&& array_length(oSpectateControl.candidate_bots) > 0){
	spectate_button = zui_create(zui_get_width() * .5, button_start_y, objUIButton, -999);
	with(spectate_button){
		zui_set_anchor(0.5, 0);
		zui_set_width(other.button_width);
		zui_set_height(other.button_height);
		caption = "Spectate";
		callback = function(){ with(oSpectateControl) begin_spectate(); };
	}
}

with(zui_create(zui_get_width() * .5, button_start_y + button_spacing*3, objUIButton, -999)){
	zui_set_anchor(0.5, 0);
	zui_set_width(other.button_width);
	zui_set_height(other.button_height);
	caption = "Choose team";
	callback = function(){
		open_choose_team_menu();
		with(oRoundEndMenu) zui_destroy();
	};
}

with(zui_create(zui_get_width() * .5, button_start_y + button_spacing*4, objUIButton, -999)){
	zui_set_anchor(0.5, 0);
	zui_set_width(other.button_width);
	zui_set_height(other.button_height);
	var player_dead = instance_exists(global.local_player) && global.local_player.stats.Health_points <= 0;
	if (IS_NET && player_dead) {
		caption = oNetworkManager.round_resolved ? "Respawn" : "Spectate";
	} else {
		caption = other.can_respawn ? "Respawn" : "Next round";
	}
	callback = other.respawn_callback;
}

with(zui_create(zui_get_width() * .5, button_start_y + button_spacing*5, objUIButton, -999)){
	zui_set_anchor(0.5, 0);
	zui_set_width(other.button_width);
	zui_set_height(other.button_height);
	caption = "Main menu";
	callback = other.main_menu_callback;
}

with(zui_create(zui_get_width() * .5, button_start_y + button_spacing*6, objUIButton, -999)){
	zui_set_anchor(0.5, 0);
	zui_set_width(other.button_width);
	zui_set_height(other.button_height);
	caption = "Exit";
	callback = other.exit_callback;
}
#endregion
