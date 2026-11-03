/// @description Insert description here
// You can write your code in this editor
part_emitter_destroy_all(global.ParticleSystem);
part_system_destroy(global.ParticleSystem);
part_emitter_destroy_all(weather_particle_system);
part_system_destroy(weather_particle_system);
part_type_destroy(snow_particle);
part_type_destroy(blood_line);
part_type_destroy(ember_particle);
part_type_destroy(bullet_trail_particle);
 