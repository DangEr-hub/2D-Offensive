/// @description Insert description here
// You can write your code in this editor
alarm[0] = global.clear_particles_timer;
audio_stop_sound(snd_Rain);
if(percent_chance(90)){
	global.Weather = 0;
}else{
	global.Weather = choose(1, 2);	
}	

clear_surfaces_pending = false;
ParticleSurface = -1;
gui_particle_surf = -1;
// Skryte partikly cekaji jen jako staticke otisky, nikdy jako zive objekty.
pending_particle_stains = [];
particle_stain_index = 0;
particle_stain_check_at = 0;