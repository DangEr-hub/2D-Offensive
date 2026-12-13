if (Visible) {
	var body_width = sprite_get_width(sprite_index);
	var body_height = sprite_get_height(sprite_index);
	var origin_x = sprite_get_xoffset(sprite_index);
	var origin_y = sprite_get_yoffset(sprite_index);

	if (surface_exists(body_surface)
	&& (surface_get_width(body_surface) != body_width || surface_get_height(body_surface) != body_height)) {
		surface_free(body_surface);
		body_surface = -1;
	}
	if (!surface_exists(body_surface)) body_surface = surface_create(body_width, body_height);
	if (!surface_exists(body_surface)) {
		draw_self();
		exit;
	}

	surface_set_target(body_surface);
	draw_clear_alpha(c_black, 0);
	draw_sprite_ext(sprite_index, image_index, origin_x, origin_y, 1, 1, 0, image_blend, 1);
	draw_body_blood_stains(body_blood_stains, false);
	surface_reset_target();

	var surface_pos_x = x - body_visual_scale * (origin_x * dcos(RotationAngle) + origin_y * slim_modifier * dsin(RotationAngle));
	var surface_pos_y = y + body_visual_scale * (origin_x * dsin(RotationAngle) - origin_y * slim_modifier * dcos(RotationAngle));
	draw_surface_ext(body_surface, surface_pos_x, surface_pos_y, body_visual_scale, body_visual_scale * slim_modifier, RotationAngle, c_white, image_alpha);
}

//draw_text(x, y - 50,stats.Health_points );
