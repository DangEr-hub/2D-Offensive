event_inherited();
draw_set_font(set_font("GUI_small"));
pause_width_tab = 384 * global.gui_scale;
pause_height_tab = max(512 * global.gui_scale, 768);
//pause_width_tab = 768 * global.gui_scale;
//pause_height_tab = 896;

zui_set_size(pause_width_tab, pause_height_tab);

with (zui_create(0, 0, objUIWindowCaption, depth - 1)) {
	caption = "Game end";
	draggable = 1;
}

title_position_x = zui_get_width() * .5;
title_position_y = zui_get_height() * .2 + 24/global.gui_scale;
gap = 128;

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

popup_exit_callback_positive = function(){
    instance_activate_all();
	clear_player_statistics(global.game_struct.Rounds_win + global.game_struct.Rounds_lost);
	save_game();
	// Ukonceni probehne az po navratu z callbacku tlacitka.
	oDraw.alarm[11] = 1;
};

exit_callback = function(){
	ui_show_popup("Exit the game?", "Exit", "Yes", "No", 256 * global.gui_scale, 128 * global.gui_scale, popup_exit_callback_positive, -1);		
};

popup_main_menu_callback_positive = function(){
	// Pred prechodem probudime i objekty uspane pauzou nebo vzdalenosti.
	instance_activate_all();
	with(objZUIMain){
		zui_destroy();
	}
	clear_player_statistics(global.game_struct.Rounds_win + global.game_struct.Rounds_lost);
	save_game();
	audio_stop_all();
	with (oNetworkManager) instance_destroy();
	room_goto(rm_main_menu);
};

main_menu_callback = function(){
	ui_show_popup("Leave to the main menu?", "Leave", "Yes", "No", 256 * global.gui_scale, 128 * global.gui_scale, popup_main_menu_callback_positive, -1);	
};
#endregion

#region Rank up title
var rating_history = IS_NET ? global.game_struct.Multi_history : global.game_struct;
var player_rank = ers_player_rank();
var previous_rank = rating_history.Played_games - 1 >= TRACKING_PERIOD / 2
	? get_rank(rating_history.Previous_ep) : RankType.Unranked;
if (previous_rank < player_rank) {
	rank_string_color = MAIN_COLOR;
	var px = random_range(camera_get_view_x(CAM) + camera_get_view_width(CAM)/2, camera_get_view_x(CAM) + camera_get_view_width(CAM)/2);
	var py = zui_get_height() * .2;
	if (global.DrawParticles && instance_exists(oParticleSystem)) {
		part_type_direction(oParticleSystem.level_up_particle, 180, 360, 0, 30);
		part_type_life(oParticleSystem.level_up_particle, 5 * game_get_speed(gamespeed_fps), 15 * game_get_speed(gamespeed_fps));
		part_type_speed(oParticleSystem.level_up_particle, 1, 2, 0, .5);
		part_particles_create(global.ParticleSystem, px, py, oParticleSystem.level_up_particle, 50);
		part_type_direction(oParticleSystem.level_up_particle, 0, 360, 0, 0);
		part_type_life(oParticleSystem.level_up_particle, oParticleSystem.level_up_life_min, oParticleSystem.level_up_life_max);
		part_type_speed(oParticleSystem.level_up_particle, oParticleSystem.level_up_speed_min, oParticleSystem.level_up_speed_max, 0, 0);
	}
}
#endregion

#region Title
draw_set_font(set_font("Title"));
player_score = string(global.game_struct.Rounds_win);
enemy_score = string(global.game_struct.Rounds_lost);
separator = "/";
score_string_width = string_width(player_score + enemy_score + separator);
player_score_string_width = string_width(player_score);
title_color = MAIN_COLOR;
title_string = tr("Win");
if(global.game_struct.Rounds_lost > global.game_struct.Rounds_win){
	title_color = c_red;
	title_string = tr("Loss");	
}else if(global.game_struct.Rounds_lost == global.game_struct.Rounds_win){
	title_color = c_ltgray;
	title_string = tr("Draw");
}
with (zui_create(title_position_x - string_width(title_string)/2, title_position_y, objUILabel)) {
	font = set_font("Title");
	color = MAIN_COLOR;
	caption = other.title_string;
}

with (zui_create(title_position_x - score_string_width/2, title_position_y + string_height("a"), objUILabel)) {
	font = set_font("Title");
	color = MAIN_COLOR;
	caption = other.player_score;
}
with (zui_create(title_position_x - score_string_width/2 + player_score_string_width, title_position_y + string_height("a"), objUILabel)) {
	font = set_font("Title");
	color = c_dkgray;
	caption = other.separator;
}
with (zui_create(title_position_x - score_string_width/2 + player_score_string_width + string_width(separator), title_position_y + string_height("a"), objUILabel)) {
	font = set_font("Title");
	color = c_dkgray;
	caption = other.enemy_score;
}
draw_set_font(set_font("GUI_small"));
#endregion


// Stejny rank jako v tabulce, vcetne neukonceneho tracking period.
var rank_height = min(sprite_get_height(spr_ranks) * global.gui_scale, zui_get_height() * .075);
var rank_width = rank_height * sprite_get_width(spr_ranks) / sprite_get_height(spr_ranks);
with (zui_create(zui_get_width() * .5 - rank_width * .5, zui_get_height() * .42, objUIImage)) {
	zui_set_anchor(0, 0);
	zui_set_size(rank_width, rank_height);
	sprite = spr_ranks;
	sprite_image_index = player_rank;
	sprite_width_size = rank_width;
	sprite_height_size = rank_height;
	callback = other.rank_callbacks[player_rank];
}

#region Main menu and exit button
offset_y = min(96 * global.gui_scale, 192);
button_width = 128 * global.gui_scale;
button_height = 32 * global.gui_scale;
button_spacing = round(button_height * 1.25);
button_start_y = round(zui_get_height() * .8 - offset_y);
if (IS_NET && oNetworkManager.is_server) {
	with (zui_create(zui_get_width() * .5, button_start_y - button_spacing, objUIButton, -999)) {
		zui_set_anchor(0.5, 0);
		zui_set_width(other.button_width);
		zui_set_height(other.button_height);
		caption = "New match";
		callback = function() { server_request_new_match(); };
	}
}

with(zui_create(zui_get_width() * .5, button_start_y, objUIButton)){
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

with(zui_create(zui_get_width() * .5, button_start_y + button_spacing, objUIButton)){
	zui_set_anchor(0.5, 0);
	zui_set_width(other.button_width);
	zui_set_height(other.button_height);
	caption = "Settings";
	callback = function(){
		open_ingame_settings();
	};
}

with(zui_create(zui_get_width() * .5, button_start_y + button_spacing*2, objUIButton, -999)){
	zui_set_anchor(0.5, 0);
	zui_set_width(other.button_width);
	zui_set_height(other.button_height);
	caption = "Main menu";
	callback = other.main_menu_callback;
}

with(zui_create(zui_get_width() * .5, button_start_y + button_spacing*3, objUIButton, -999)){
	zui_set_anchor(0.5, 0);
	zui_set_width(other.button_width);
	zui_set_height(other.button_height);
	caption = "Exit";
	callback = other.exit_callback;
}

spectate_button = noone;
if(!IS_NET && global.sudo && instance_exists(oSpectateControl)
&& array_length(oSpectateControl.candidate_bots) > 0){
	spectate_button = zui_create(zui_get_width() * .5, button_start_y - button_spacing, objUIButton, -999);
	with(spectate_button){
		zui_set_anchor(0.5, 0);
		zui_set_width(other.button_width);
		zui_set_height(other.button_height);
		caption = "Spectate";
		callback = function(){ with(oSpectateControl) begin_spectate(); };
	}
}

#endregion
