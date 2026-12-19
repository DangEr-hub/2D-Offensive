event_inherited();
tab_width = max(768 * global.gui_scale, 896);
tab_height = max(512 * global.gui_scale, 768);

draw_set_font(set_font("GUI_small"));
zui_set_size(tab_width, tab_height);

rating_graph = noone;
rating_graph_callback = function(_button) {
	var same_plot = false;
	if (instance_exists(rating_graph)) {
		same_plot = rating_graph.plot_button == _button;
		with (rating_graph) zui_destroy();
		rating_graph = noone;
	}
	if (same_plot) return;

	var plot_kind = _button.plot_kind;
	var multiplayer = _button.rating_multiplayer;
	var values_x = [];
	var values_y = [];
	var game = global.game_struct;
	var history = plot_kind == 1
		? (multiplayer ? game.Enemy_player_ep : game.Enemy_ep)
		: (multiplayer ? game.Enemy_player_rd : game.Enemy_rd);
	for (var game_offset = 0; game_offset < array_length(history); game_offset++) {
		if (history[game_offset] < 0) continue;
		array_push(values_x, game_offset + 1);
		array_push(values_y, convert_back(history[game_offset], plot_kind == 2));
	}

	if (array_length(values_x) == 0) {
		ui_show_popup("No_opponent_rating_history", "Eggy Rating System", "OK", -1, 320 * global.gui_scale, 128, -1, -1);
		return;
	}

	var graph_x = _button.__x + rating_graph_margin;
	var graph = zui_create(graph_x, rating_graph_top, objUIGraph);
	rating_graph = graph;
	graph.plot_button = _button;
	graph.values_x = values_x;
	graph.values_y = values_y;
	graph.g_width = rating_graph_width;
	graph.g_height = tab_height - rating_graph_top - rating_graph_margin * 2;
	graph.background_margin = 0;
	graph.x_axis_name = "Game";
	graph.y_axis_name = plot_kind == 2 ? "RD" : "Rating";
	graph.x_label_decimals = 0;
	graph.y_label_decimals = plot_kind == 2 ? 1 : 0;
	graph.grid_x_steps =  max(1, array_length(values_x) - 1);
	var line_colors = [c_lime, c_yellow, c_aqua];
	var point_colors = [c_green, c_orange, c_blue];
	graph.line_color = line_colors[plot_kind];
	graph.point_color = point_colors[plot_kind];
	with (graph) {
		zui_set_anchor(0, 0);
		zui_set_size(g_width, g_height);
		zui_set_enabled(false);
	}
};

var column_width = tab_width * .5;
var padding = max(24 * global.gui_scale, 32);
var title_y = max(48, 32 * global.gui_scale);
var button_height = max(20 * global.gui_scale, 24);
var row_gap = max(24 * global.gui_scale, button_height + 16);
var ladder_y = title_y + row_gap * 2;
var rank_height = min(sprite_get_height(spr_ranks) * global.gui_scale, floor((tab_height - ladder_y - padding) / (RankType.Total * 1.1)));
var rank_width = rank_height * sprite_get_width(spr_ranks) / sprite_get_height(spr_ranks);
var rank_gap = rank_height * 1.1;
var button_width = max(56 * global.gui_scale, 64);
rating_graph_margin = max(24, string_height("Ag") + 4);
rating_graph_width = column_width - rank_width - padding * 3 - rating_graph_margin * 2;
var game = global.game_struct;

for (var mode = 0; mode < 2; mode++) {
	var multiplayer = mode == 1;
	var history = multiplayer ? game.Multi_history : game;
	var rating_es = multiplayer ? game.Multi_ep : game.Single_ep;
	var rd_es = multiplayer ? game.Multi_rd : game.Single_rd;
	var rank = ers_player_rank(multiplayer);
	var column_x = mode * column_width + padding;
	var details_x = column_x + rank_width + padding;
	var title = multiplayer ? "Multiplayer_rating" : "Singleplayer_rating";

	with (zui_create(column_x, title_y, objUILabel)) {
		color = MAIN_COLOR;
		caption = title;
	}
	with (zui_create(details_x, title_y + row_gap, objUILabel)) {
		color = MAIN_COLOR;
		caption = tr("Rank") + ": " + string(tr(global.RankIndex[#rank, RankStat.Name]));
	}

	for (var i = 0; i <= RankType.Total; i++) {
		var is_frame = i == RankType.Total;
		var rank_id = is_frame ? rank : i;
		with (zui_create(column_x, ladder_y + rank_id * rank_gap, objUIImage)) {
			zui_set_anchor(0, 0);
			zui_set_size(rank_width, rank_height);
			sprite = is_frame ? spr_current_rank : spr_ranks;
			sprite_image_index = is_frame ? 0 : rank_id;
			sprite_width_size = rank_width;
			sprite_height_size = rank_height;
			rank_value = rank_id;
			callback = function(_image) {
				ui_show_popup(
					tr(global.RankIndex[#_image.rank_value, RankStat.Name]),
					"Min R: " + string(global.RankIndex[#_image.rank_value, RankStat.Ep]),
					"OK", -1, 288 * global.gui_scale, 64 * global.gui_scale, -1, -1
				);
			};
		}
	}

	var played_rounds = array_create(TRACKING_PERIOD, 0);
	for (var i = 0; i < TRACKING_PERIOD; i++) {
		played_rounds[i] = history.Winned_rounds[i] + history.Lost_rounds[i];
	}
	var predictive = history.Predictive_volatility;
	var game_volatility = average(history.Game_volatility, true, true, played_rounds);
	var volatility = calculate_volatility(history.Game_volatility, predictive, played_rounds);
	var details = [
		"EP: " + string_format(convert_back(rating_es), 0, 2) + " (" + string_format(rating_es, 0, 2) + " ES)",
		"RD: " + string_format(convert_back(rd_es, true), 0, 2) + " (" + string_format(rd_es, 0, 2) + " ES)",
		"Volatility: " + string_format(volatility, 0, 2),
		"Predictive volatility: " + string_format(predictive, 0, 2),
		"Game volatility: " + string_format(game_volatility, 0, 2)
	];
	for (var i = 0; i < array_length(details); i++) {
		with (zui_create(details_x, ladder_y + i * row_gap, objUILabel)) {
			color = c_white;
			caption = details[i];
		}
	}

	var plot_labels = ["Opponent_rating", "Opponent_RD"];
	var plots_top = ladder_y + (array_length(details) + 1) * row_gap;
	rating_graph_top = plots_top + array_length(plot_labels) * row_gap + rating_graph_margin;
	for (var i = 0; i < array_length(plot_labels); i++) {
		var plot_y = plots_top + i * row_gap;
		with (zui_create(details_x + button_width + 16, plot_y + button_height/2, objUILabel)) {
			color = c_white;
			caption = plot_labels[i];
		}
		with (zui_create(details_x, plot_y, objUIButton)) {
			zui_set_anchor(0, 0);
			zui_set_size(button_width, button_height);
			caption = "Plot";
			rating_multiplayer = multiplayer;
			plot_kind = i;
			callback = other.rating_graph_callback;
		}
	}
}

with(zui_create(0, 0, objUIWindowCaption)){
	caption = "Eggy Rating System";
	draggable = 1;
}
