shutdown_trace("particle system cleanup begin");
/// @description Insert description here
// You can write your code in this editor
if (part_system_exists(global.ParticleSystem)) part_system_destroy(global.ParticleSystem);
global.ParticleSystem = -1;
if (part_system_exists(weather_particle_system)) part_system_destroy(weather_particle_system);
weather_particle_system = -1;
// Typy casti jsou samostatne prostredky, znicenim systemu se neuvolni.
var owned_types = [headshot_particle, fire_particle, flame_particle, ember_particle, fog_particle, BloodParticle, blood_line, bullet_trail_particle, Spark, LightParticle, dust_particle, rain_particle, leaf_particle, firefly_particle, snow_particle, level_up_particle];
for (var type_index = 0; type_index < array_length(owned_types); type_index++) {
    if (part_type_exists(owned_types[type_index])) part_type_destroy(owned_types[type_index]);
}
shutdown_trace("particle system cleanup finished");
