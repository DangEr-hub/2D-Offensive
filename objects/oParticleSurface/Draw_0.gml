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
	if (surface_exists(ParticleSurface)) draw_surface(ParticleSurface, 0, 0);
} else if (surface_exists(ParticleSurface)) {
	surface_free(ParticleSurface);
	ParticleSurface = -1;
}
