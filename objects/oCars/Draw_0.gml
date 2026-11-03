/// @description Insert description here
// You can write your code in this editor















// Inherit the parent event
event_inherited();

draw_self();

// Červené body ukazují kontakt; bílý bod je jejich průměr pro budoucí impact efekt.
if (is_struct(impact_contact) && current_time < impact_contact.expires) {
	var old_color = draw_get_color();
	var old_alpha = draw_get_alpha();
	var point_count = array_length(impact_contact.points);
	var draw_cos = dcos(image_angle);
	var draw_sin = dsin(image_angle);
	draw_set_alpha(clamp((impact_contact.expires - current_time) / 500, 0, 1));
	for (var point_index = 0; point_index <= point_count; point_index++) {
		if (point_count == 0) break; // Pokud vzorky kontakt minuly, nevykreslujeme falešný impact ve středu auta.
		var is_center = point_index == point_count;
		var point_x = is_center ? impact_contact.local_x : impact_contact.points[point_index][0];
		var point_y = is_center ? impact_contact.local_y : impact_contact.points[point_index][1];
		// Body jsou uložené lokálně, takže se při odrazu pohybují a otáčejí s karoserií.
		var world_x = x + point_x * image_xscale * draw_cos + point_y * image_yscale * draw_sin;
		var world_y = y - point_x * image_xscale * draw_sin + point_y * image_yscale * draw_cos;
		draw_set_color(is_center ? c_white : c_red);
		draw_circle(world_x, world_y, is_center ? 4 : 2, false);
	}
	draw_set_color(old_color);
	draw_set_alpha(old_alpha);
}
