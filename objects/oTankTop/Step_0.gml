/// @description Insert description here
// You can write your code in this editor
// Po zasahu nechame zluty pruh pul sekundy stat, pak teprve dobiha.
if (HPTimer > 0) HPTimer = max(0, HPTimer - global.time_step);
if (HPTimer == 0) {
    stats.Damage_health_points = max(stats.Health_points,
        stats.Damage_health_points - stats.Max_health_points / 100 * global.time_step);
    if (stats.Damage_health_points <= stats.Health_points) HPTimer = -1;
}

// Nove kolo ozivi vrak i na klientech podle obnovenych HP ze serveru.
if (stats.Health_points > 0 && image_index == 1) {
    image_index = 0;
    stats.Damage_health_points = stats.Health_points;
    HPTimer = -1;
    // Smrti zanikl stin veze; obnovime jeho puvodni obdelnik.
    if (is_undefined(occluder)) {
        occluder = new BulbStaticOccluder(oLightRenderer.lighting);
        occluder.x = x; occluder.y = y;
        occluder.xscale = image_xscale; occluder.yscale = image_yscale;
        occluder.angle = image_angle;
        var half_width = sprite_get_width(sprite_index) * .5;
        var half_height = sprite_get_height(sprite_index) * .5;
        occluder.AddEdge(-half_width, -half_height, half_width, -half_height);
        occluder.AddEdge(half_width, -half_height, half_width, half_height);
        occluder.AddEdge(half_width, half_height, -half_width, half_height);
        occluder.AddEdge(-half_width, half_height, -half_width, -half_height);
        oLightRenderer.lighting.RefreshStaticOccluders();
    }
}

// Poskozena textura zaroven hlida, ze exploze vznikne pouze jednou.
if (stats.Health_points <= 0 && image_index != 1) {
    image_index = 1;
    image_speed = 0;
    if (!is_undefined(occluder)) {
        occluder.Destroy();
        occluder = undefined;
    }
    // Server vytvori vybuch a strepy; existujici paket prenese efekt klientum.
    if (!IS_NET || oNetworkManager.is_server) {
        explosion_create(20, [x, y], stats.Damage, false, noone, ITEM.base_explosion, 2, 256);
    }
}





















