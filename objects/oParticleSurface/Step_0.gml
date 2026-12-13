/// @description Insert description here
// You can write your code in this editor

var cam_x = camera_get_view_x(CAM);
var cam_y = camera_get_view_y(CAM);
var cam_width = camera_get_view_width(CAM);
var cam_height = camera_get_view_height(CAM);
var weather_indoors = instance_exists(global.local_player) && global.local_player.current_building_id != -1;
if(weather_indoors && instance_exists(oParticleSystem)){
	if(part_particles_count(oParticleSystem.weather_particle_system) > 0){
		part_particles_clear(oParticleSystem.weather_particle_system);
	}
}
if(global.Weather == WEATHER.RAIN && !weather_indoors){
	if!(audio_is_playing(snd_Rain)){
		audio_play_sound(snd_Rain, 0, true);
	}
	if(instance_exists(oParticleSystem)){
		repeat(2){
			var rain_drop = particle_create(
				1,
				0,
				0,
				spr_RainSplash,
				0,
				0,
				0,
				0,
				false,
				false,
				0,
				[random_range(cam_x, cam_x + cam_width),
				random_range(cam_y, cam_y + cam_height)],
				random_range(0.1, 0.25),
				-1
			);
			if(instance_exists(rain_drop)) rain_drop.weather_rain = true;
		}
	}
	if(percent_chance(1)){
		var m = 64;
		var s = irandom(3);
		var xx, yy;

		if (s == 0) { xx = cam_x - m;               yy = random_range(cam_y, cam_y + cam_height); }
		else if (s == 1) { xx = cam_x + cam_width + m; yy = random_range(cam_y, cam_y + cam_height); }
		else if (s == 2) { xx = random_range(cam_x, cam_x + cam_width); yy = cam_y - m; }
		else { xx = random_range(cam_x, cam_x + cam_width); yy = cam_y + cam_height + m; }
	}
}else if(global.Weather == WEATHER.SNOW && !weather_indoors){
	if(percent_chance(100)){
		if(instance_exists(oParticleSystem)){
			part_emitter_region(oParticleSystem.weather_particle_system, oParticleSystem.weather_emitter, cam_x, cam_x + cam_width, cam_y, cam_y + cam_height, ps_shape_rectangle, ps_distr_linear);
			part_emitter_burst(oParticleSystem.weather_particle_system, oParticleSystem.weather_emitter, oParticleSystem.snow_particle, 1);
		}
	}
}
if(weather_indoors && global.Weather == WEATHER.RAIN) audio_stop_sound(snd_Rain);


if(global.MapID == MAP.Desert || global.MapID == MAP.DesertMP){
	if(instance_exists(oParticleSystem)){
		part_particles_create(global.ParticleSystem, cam_x + random(cam_width), cam_y + random(cam_height), oParticleSystem.dust_particle, 1);
	}
}else if(global.MapID == MAP.RainForest){
	if(percent_chance(5)){
		if(instance_exists(oParticleSystem)){
			part_particles_create(global.ParticleSystem, cam_x + random(cam_width), cam_y + random(cam_height), oParticleSystem.leaf_particle, 1);
		}
	}
}

if(global.DrawParticles && instance_exists(oParticleSystem) && percent_chance(4)){
    var firefly_x = random_range(cam_x, cam_x + cam_width);
    var firefly_y = random_range(cam_y, cam_y + cam_height);

    part_particles_create(
        global.ParticleSystem,
        firefly_x,
        firefly_y,
        oParticleSystem.firefly_particle,
        1
    );
}
