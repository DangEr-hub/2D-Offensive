var area_types = [[MAP_STAT.BombAreas, c_red, 0.05]];

if (IS_NET || global.player_stats.Player_team == TEAM.POLICE) {
	array_push(area_types, [MAP_STAT.HostageAreas, c_green, 0.05]);
}
if (IS_NET) {
	array_push(area_types, [MAP_STAT.police_spawn, c_blue, 0.05]);
	array_push(area_types, [MAP_STAT.terrorist_spawn, c_orange, 0.05]);
}

var old_color = draw_get_color();
var old_alpha = draw_get_alpha();

for (var type_index = 0; type_index < array_length(area_types); type_index++) {
	var area_type = area_types[type_index];
	var areas = global.MapProperties[# global.MapID, area_type[0]];
	if (!ds_exists(areas, ds_type_map)) continue;

	var area_key = ds_map_find_first(areas);
	while (!is_undefined(area_key)) {
		var area = areas[? area_key];
		if (is_array(area) && array_length(area) >= 4) {
			draw_set_color(area_type[1]);
			draw_set_alpha(0.25);
			draw_set_alpha(area_type[2]);
			draw_rectangle(area[0], area[1], area[2], area[3], false);
			var w = 4;
			var x1 = area[0], y1 = area[1];
			var x2 = area[2], y2 = area[3];

			draw_set_alpha(1);
			draw_line_width(x1, y1, x2, y1, w);
			draw_line_width(x2, y1, x2, y2, w);
			draw_line_width(x2, y2, x1, y2, w);
			draw_line_width(x1, y2, x1, y1, w);

		}
		area_key = ds_map_find_next(areas, area_key);
	}
}

draw_set_color(old_color);
draw_set_alpha(old_alpha);
