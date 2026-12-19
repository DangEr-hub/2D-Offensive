if (!global.bloom_shader) {
	draw_sprite_ext(spr_menu_background, 0, 0, 0, room_width/sprite_get_width(spr_menu_background), room_height/sprite_get_height(spr_menu_background), 0, c_white, 1);
	exit;
}

var bloom_width = max(1, ceil(room_width * 0.5));
var bloom_height = max(1, ceil(room_height * 0.5));
var rebuild_bloom = false;

// Staticke pozadi nepocitame znovu v kazdem snimku; obnovime je i po ztrate surfaces.
if (!surface_exists(menu_background_surface) || !surface_exists(surf_horizontal) || !surface_exists(surf_vertical)) {
	if (surface_exists(menu_background_surface)) surface_free(menu_background_surface);
	if (surface_exists(surf_horizontal)) surface_free(surf_horizontal);
	if (surface_exists(surf_vertical)) surface_free(surf_vertical);
	menu_background_surface = surface_create(room_width, room_height);
	surf_horizontal = surface_create(bloom_width, bloom_height);
	surf_vertical = surface_create(bloom_width, bloom_height);
	rebuild_bloom = true;
} else if (surface_get_width(menu_background_surface) != room_width || surface_get_height(menu_background_surface) != room_height) {
	surface_resize(menu_background_surface, room_width, room_height);
	surface_resize(surf_horizontal, bloom_width, bloom_height);
	surface_resize(surf_vertical, bloom_width, bloom_height);
	rebuild_bloom = true;
}

// Pokud alokace selze, zobrazime alespon samotny obrazek.
if (!surface_exists(menu_background_surface) || !surface_exists(surf_horizontal) || !surface_exists(surf_vertical)) {
	draw_sprite_ext(spr_menu_background, 0, 0, 0, room_width/sprite_get_width(spr_menu_background), room_height/sprite_get_height(spr_menu_background), 0, c_white, 1);
	exit;
}

var previous_filter = gpu_get_texfilter();
var previous_blend = gpu_get_blendmode_ext_sepalpha();
var previous_color = draw_get_color();
var previous_alpha = draw_get_alpha();
var bloom_sampler = shader_get_sampler_index(shd_BloomBlend, "bloom_texture");
var previous_bloom_filter = gpu_get_texfilter_ext(bloom_sampler);
gpu_set_texfilter(true);
gpu_set_blendmode_ext(bm_one, bm_zero);
draw_set_color(c_white);
draw_set_alpha(1);

if (rebuild_bloom) {
	// Vlastni surface zajisti UV 0..1, nezavisle na umisteni spritu v texture page.
	surface_set_target(menu_background_surface);
	draw_clear_alpha(c_black, 1);
	draw_sprite_ext(spr_menu_background, 0, 0, 0, room_width/sprite_get_width(spr_menu_background), room_height/sprite_get_height(spr_menu_background), 0, c_white, 1);
	surface_reset_target();

	// Stejny vyber svetlych pixelu a rozostreni ve dvou pruchodech jako ve hre.
	shader_set(shd_BloomTwo);
	shader_set_uniform_f(shader_get_uniform(shd_BloomTwo, "bloom_threshold"), menu_bloom_threshold);
	shader_set_uniform_f(shader_get_uniform(shd_BloomTwo, "bloom_range"), menu_bloom_range);
	surface_set_target(surf_horizontal);
	draw_surface_stretched(menu_background_surface, 0, 0, bloom_width, bloom_height);
	surface_reset_target();
	shader_reset();

	shader_set(shd_BlurLerp);
	shader_set_uniform_f(shader_get_uniform(shd_BlurLerp, "blur_steps"), 16);
	shader_set_uniform_f(shader_get_uniform(shd_BlurLerp, "sigma"), 0.5);
	shader_set_uniform_f(shader_get_uniform(shd_BlurLerp, "texel_size"), 1 / room_width, 1 / room_height);
	shader_set_uniform_f(shader_get_uniform(shd_BlurLerp, "blur_vector"), 1, 0);
	surface_set_target(surf_vertical);
	draw_surface(surf_horizontal, 0, 0);
	surface_reset_target();
	shader_set_uniform_f(shader_get_uniform(shd_BlurLerp, "blur_vector"), 0, 1);
	surface_set_target(surf_horizontal);
	draw_surface(surf_vertical, 0, 0);
	surface_reset_target();
	shader_reset();
}

shader_set(shd_BloomBlend);
shader_set_uniform_f(shader_get_uniform(shd_BloomBlend, "scene_texel_size"), 1 / surface_get_width(menu_background_surface), 1 / surface_get_height(menu_background_surface));
shader_set_uniform_f(shader_get_uniform(shd_BloomBlend, "bloom_intensity"), menu_bloom_intensity);
shader_set_uniform_f(shader_get_uniform(shd_BloomBlend, "bloom_darken"), 1);
shader_set_uniform_f(shader_get_uniform(shd_BloomBlend, "bloom_saturation"), menu_bloom_saturation);
shader_set_uniform_f(shader_get_uniform(shd_BloomBlend, "bloom_texel_size"), 1 / room_width, 1 / room_height);
// Intenzita menu ovlada i okolni vzorky, aby hodnota 0 vypla cely bloom.
shader_set_uniform_f(shader_get_uniform(shd_BloomBlend, "bloom_neighbor_strength"), menu_bloom_neighbor_strength * menu_bloom_intensity);
shader_set_uniform_f(shader_get_uniform(shd_BloomBlend, "bloom_neighbor_radius"), menu_bloom_neighbor_radius);
shader_set_uniform_f(shader_get_uniform(shd_BloomBlend, "bloom_threshold"), menu_bloom_threshold);
shader_set_uniform_f(shader_get_uniform(shd_BloomBlend, "bloom_range"), menu_bloom_range);
shader_set_uniform_f(shader_get_uniform(shd_BloomBlend, "size"), room_width, room_height, 0);
shader_set_uniform_f(shader_get_uniform(shd_BloomBlend, "color_saturation"), 1);
shader_set_uniform_f(shader_get_uniform(shd_BloomBlend, "aberration_strength"), 0);
shader_set_uniform_f(shader_get_uniform(shd_BloomBlend, "vignette_strength"), 0);
texture_set_stage(bloom_sampler, surface_get_texture(surf_horizontal));
gpu_set_texfilter_ext(bloom_sampler, true);
draw_surface(menu_background_surface, 0, 0);
shader_reset();

// Stejne jako ve hre pridame jeste jemnou rozostrenou zari.
gpu_set_blendmode(bm_add);
draw_set_alpha(menu_bloom_intensity);
draw_surface_stretched(surf_horizontal, 0, 0, room_width, room_height);

gpu_set_texfilter(previous_filter);
gpu_set_texfilter_ext(bloom_sampler, previous_bloom_filter);
gpu_set_blendmode_ext_sepalpha(previous_blend[0], previous_blend[1], previous_blend[2], previous_blend[3]);
draw_set_color(previous_color);
draw_set_alpha(previous_alpha);
//draw_blur_2d(spr_menu_background, 0, 0, 0, room_width/sprite_get_width(spr_menu_background), room_height/sprite_get_height(spr_menu_background), 0, c_white, 1, 1.5);
