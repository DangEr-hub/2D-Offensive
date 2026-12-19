candidate_bots = [];
selected_index = -1;
menu_button = noone;

if(!instance_exists(global.local_player)){
	instance_destroy();
	exit;
}

// Singleplayer drží okolní boty; multiplayer dovoluje sledovat živé spoluhráče na celé mapě.
refresh_candidates = function(){
	var center_actor = instance_exists(oDraw.spectate_target) ? oDraw.spectate_target : id;
	if (IS_NET) candidate_bots = [];
	with (oParentLivingObject) {
		if ((object_index != oBot && (!IS_NET || object_index != oPlayer))
		|| id == global.local_player || stats.Health_points <= 0
		|| stats.Team == TEAM.NONE
		|| (stats.Team != global.local_player.stats.Team && !global.sudo
			&& !(IS_NET && global.local_player.stats.Team == TEAM.NONE))) continue;
		if (!IS_NET && point_distance(x, y, center_actor.x, center_actor.y) > BOT_SELECT_RADIUS) continue;
		if (!array_contains(other.candidate_bots, id)) array_push(other.candidate_bots, id);
	}
};
refresh_candidates();

show_menu = function(){
	oDraw.spectating = false;
	oDraw.spectate_target = noone;
	if(instance_exists(menu_button)){
		with(menu_button) zui_destroy();
		menu_button = noone;
	}
	if (IS_NET && global.local_player.stats.Team == TEAM.NONE) {
		open_choose_team_menu();
		return;
	}
	with(oRoundEndMenu) zui_set_visible(true);
	with(oGameEndMenu) zui_set_visible(true);
	with(objUIBlack) zui_set_visible(true);
	var living_bot_found = false;
	for(var bot_index = 0; bot_index < array_length(candidate_bots); bot_index++){
		var bot = candidate_bots[bot_index];
		if(instance_exists(bot) && bot.stats.Health_points > 0){
			living_bot_found = true;
			break;
		}
	}
	if(!living_bot_found){
		if(instance_exists(oRoundEndMenu) && instance_exists(oRoundEndMenu.spectate_button)){
			with(oRoundEndMenu.spectate_button) zui_set_visible(false);
		}
		if(instance_exists(oGameEndMenu) && instance_exists(oGameEndMenu.spectate_button)){
			with(oGameEndMenu.spectate_button) zui_set_visible(false);
		}
	}
};

select_next_bot = function(){
	refresh_candidates();
	for (var candidate_index = 0; candidate_index < array_length(candidate_bots); candidate_index++) {
		if (candidate_bots[candidate_index] == oDraw.spectate_target) selected_index = candidate_index;
	}
	var bot_count = array_length(candidate_bots);
	for(var offset = 1; offset <= bot_count; offset++){
		var next_index = (selected_index + offset) mod bot_count;
		var bot = candidate_bots[next_index];
		if(instance_exists(bot) && (bot.stats.Team == global.local_player.stats.Team || global.sudo
			|| (IS_NET && global.local_player.stats.Team == TEAM.NONE)) && bot.stats.Health_points > 0){
			selected_index = next_index;
			oDraw.spectate_target = bot;
			return true;
		}
	}
	return false;
};

begin_spectate = function(){
	if (!IS_NET && global.player_stats.Lifes > 0) return;
	if (!IS_NET && instance_exists(oGameController) && oGameController.round_ended && !global.sudo) return;
	refresh_candidates();
	instance_activate_region(x - BOT_SELECT_RADIUS, y - BOT_SELECT_RADIUS,
		BOT_SELECT_RADIUS * 2, BOT_SELECT_RADIUS * 2, true);
	var nearest_distance = 1000000000;
	selected_index = -1;
	for(var bot_index = 0; bot_index < array_length(candidate_bots); bot_index++){
		var bot = candidate_bots[bot_index];
		if(instance_exists(bot) && (bot.stats.Team == global.local_player.stats.Team || global.sudo
			|| (IS_NET && global.local_player.stats.Team == TEAM.NONE)) && bot.stats.Health_points > 0){
			var bot_distance = point_distance(x, y, bot.x, bot.y);
			if(bot_distance < nearest_distance){
				nearest_distance = bot_distance;
				selected_index = bot_index;
			}
		}
	}
	if(selected_index < 0 && !(IS_NET && global.local_player.stats.Team == TEAM.NONE)){
		show_menu();
		return;
	}

	oDraw.spectate_target = selected_index < 0 ? noone : candidate_bots[selected_index];
	oDraw.spectating = true;
	with(oRoundEndMenu) zui_set_visible(false);
	with(oGameEndMenu) zui_set_visible(false);
	with(objUIBlack) zui_set_visible(false);

	with(zui_main()){
		other.menu_button = zui_create(zui_get_width() * .5, zui_get_height() * .82, objUIButton, -999);
	}
	with(menu_button){
		zui_set_anchor(.5, 0);
		zui_set_width(160 * global.gui_scale);
		zui_set_height(28 * global.gui_scale);
		caption = IS_NET && global.local_player.stats.Team == TEAM.NONE ? "Choose team" : "Respawn menu";
		callback = function(){ with(oSpectateControl) show_menu(); };
	}
};
