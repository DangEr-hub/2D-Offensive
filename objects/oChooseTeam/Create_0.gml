event_inherited();
var can_spectate = IS_NET && instance_exists(global.local_player) && global.local_player.stats.Team == TEAM.NONE;
draw_set_font(set_font("GUI_small"));
var team_info_height = IS_NET ? max(80 * global.gui_scale, string_height("A") * 3 + 16 * global.gui_scale) : 0;
var team_note_height = IS_NET ? max(32 * global.gui_scale, string_height("A") + 8 * global.gui_scale) : 0;
zui_set_size((IS_NET ? 512 : 400) * global.gui_scale,
	(can_spectate ? 250 : 210) * global.gui_scale + team_info_height + team_note_height);
chosen_team = TEAM.NONE;
request_timer = 0;
team_buttons = array_create(TEAM.TERRORIST + 1, noone);
team_labels = array_create(TEAM.TERRORIST + 1, noone);
return_to_respawn = instance_exists(oDraw) && oDraw.RespawnMenu;

close_team_menu = function() {
	if (chosen_team != TEAM.NONE) return;
	if (instance_exists(oDraw)) {
		oDraw.team_menu_dismissed = true;
		if (return_to_respawn && instance_exists(global.local_player)
		&& global.local_player.stats.Team != TEAM.NONE) oDraw.team_menu_return_respawn = true;
		if (instance_exists(global.local_player) && global.local_player.stats.Team == TEAM.NONE) {
			oDraw.RespawnMenu = false;
			oDraw.GameEndMenu = false;
			global.local_player.visible = false;
			oDraw.spectating = true;
			oDraw.spectate_target = noone;
			if (IS_NET) {
				if (!instance_exists(oSpectateControl)) instance_create_depth(global.local_player.x, global.local_player.y, 0, oSpectateControl);
				with (oSpectateControl) begin_spectate();
			} else {
				with (oBot) {
					if (oDraw.spectate_target == noone && stats.Team != TEAM.NONE && stats.Health_points > 0) oDraw.spectate_target = id;
				}
				if (!instance_exists(oDraw.spectate_target)) {
					with (oPlayer) {
						if (!is_local && oDraw.spectate_target == noone && stats.Health_points > 0) oDraw.spectate_target = id;
					}
				}
				with (zui_main()) {
					oDraw.team_menu_button = zui_create(zui_get_width() * .5, zui_get_height() * .82, objUIButton, -999);
				}
				with (oDraw.team_menu_button) {
					zui_set_anchor(.5, 0);
					zui_set_size(160 * global.gui_scale, 28 * global.gui_scale);
					caption = "Choose team";
					callback = function() {
						open_choose_team_menu();
						var menu_button_id = oDraw.team_menu_button;
						oDraw.team_menu_button = noone;
						with (menu_button_id) zui_destroy();
					};
				}
			}
		}
	}
	with (objUIBlack) zui_destroy();
	zui_destroy();
};

select_team = function(selected_team) {
	if (chosen_team != TEAM.NONE || !instance_exists(global.local_player)) return;
	chosen_team = selected_team;
	if (!change_player_team(selected_team)) chosen_team = TEAM.NONE;
};

with (zui_create(0, 0, objUIWindowCaption, depth - 1)) {
	caption = "Choose team";
	draggable = 1;
}

if (can_spectate) {
	with (zui_create(zui_get_width() * .5, 48 * global.gui_scale, objUIButton)) {
		zui_set_anchor(.5, 0);
		zui_set_size(160 * global.gui_scale, 32 * global.gui_scale);
		caption = "Spectate";
		callback = function() { with (oChooseTeam) close_team_menu(); };
	}
}

button_width = IS_NET ? zui_get_width() * .375 : 136 * global.gui_scale;
button_height = 32 * global.gui_scale;
var button_gap = 16 * global.gui_scale;
var button_left = (zui_get_width() - button_width - button_gap) * .5;
var button_y = (can_spectate ? 112 : 80) * global.gui_scale;

team_buttons[TEAM.POLICE] = zui_create(button_left, button_y, objUIButton);
with (team_buttons[TEAM.POLICE]) {
	zui_set_size(oChooseTeam.button_width, oChooseTeam.button_height);
	caption = "Police";
	callback = function() { with (oChooseTeam) select_team(TEAM.POLICE); };
}
team_buttons[TEAM.TERRORIST] = zui_create(button_left + button_width + button_gap, button_y, objUIButton);
with (team_buttons[TEAM.TERRORIST]) {
	zui_set_size(oChooseTeam.button_width, oChooseTeam.button_height);
	caption = "Terrorists";
	callback = function() { with (oChooseTeam) select_team(TEAM.TERRORIST); };
}

if (IS_NET) {
	for (var team_id = TEAM.POLICE; team_id <= TEAM.TERRORIST; team_id++) {
		var column_x = button_left + (team_id - TEAM.POLICE) * (button_width + button_gap) - button_width * .5;
		team_labels[team_id] = zui_create(column_x, button_y + button_height * .5 + max(24 * global.gui_scale, 35), objUILabel);
		with (team_labels[team_id]) {
			zui_set_anchor(0, 0);
			zui_set_size(oChooseTeam.button_width, team_info_height);
		}
	}
	with (zui_create(zui_get_width() * .5 - string_width(tr("Players_can_replace_bots"))/2, button_y + 16 * global.gui_scale + team_info_height, objUILabel)) {
		zui_set_anchor(0, 0);
		zui_set_size(oChooseTeam.button_width * 2 + button_gap, team_note_height);
		caption = "Players can replace bots";
		color = c_white;
	}
}

with (zui_create(zui_get_width() * .5, button_y + button_height + 30 * global.gui_scale + team_info_height + team_note_height, objUIButton)) {
	zui_set_anchor(.5, 0);
	zui_set_size(oChooseTeam.button_width, oChooseTeam.button_height);
	caption = "Exit";
	callback = function() { with (oChooseTeam) close_team_menu(); };
}
