if (clear_surfaces_pending) {
	clear_particle_surface(ParticleSurface);
	clear_particle_surface(gui_particle_surf);
	clear_surfaces_pending = false;
}

if (global.DrawParticles) {
	if (!surface_exists(ParticleSurface)) {
		ParticleSurface = surface_create(room_width, room_height);
		clear_particle_surface(ParticleSurface);
	}
	if (surface_exists(ParticleSurface)) {
		// Kontrolujeme jen 16 zaznamu za 100 ms, aby velka fronta nezpusobila spicku.
		if (current_time >= particle_stain_check_at && array_length(pending_particle_stains) > 0) {
			particle_stain_check_at = current_time + 100;
			var observer = global.local_player;
			if (instance_exists(oDraw) && oDraw.spectating && instance_exists(oDraw.spectate_target)) observer = oDraw.spectate_target;
			if (instance_exists(observer)) {
				repeat (min(16, array_length(pending_particle_stains))) {
					if (particle_stain_index >= array_length(pending_particle_stains)) particle_stain_index = 0;
					var stain = pending_particle_stains[particle_stain_index];
					var stain_angle = point_direction(observer.x, observer.y, stain.pos_x, stain.pos_y);
					var stain_visible = false;
					if (point_distance(observer.x, observer.y, stain.pos_x, stain.pos_y) <= max(camera_get_view_width(CAM), camera_get_view_height(CAM)) * 1.5
					&& abs(angle_difference(stain_angle, observer.RotationAngle)) <= global.fov) {
						stain_visible = !tile_blocks_target_view(observer.x, observer.y, stain.pos_x, stain.pos_y, noone, false, observer)
							&& collision_line(observer.x, observer.y, stain.pos_x, stain.pos_y, oSmokeTile, true, false) == noone;
					}
					if (stain_visible) {
						// Pouze hotovy otisk. Po odhaleni uz nema vlastni objekt ani kontrolu viditelnosti.
						surface_set_target(ParticleSurface);
						draw_sprite_ext(stain.sprite, stain.frame, stain.pos_x, stain.pos_y,
							stain.image_xscale, stain.image_yscale, stain.image_angle, stain.image_blend, stain.image_alpha);
						surface_reset_target();
						array_delete(pending_particle_stains, particle_stain_index, 1);
					} else {
						particle_stain_index++;
					}
				}
			}
		}
		draw_surface(ParticleSurface, 0, 0);
	}
} else {
	pending_particle_stains = [];
	particle_stain_index = 0;
	if (surface_exists(ParticleSurface)) surface_free(ParticleSurface);
	ParticleSurface = -1;
}
