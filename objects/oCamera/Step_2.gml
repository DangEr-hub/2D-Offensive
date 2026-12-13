if (room == rm_main_menu || !instance_exists(oDraw)) exit;

var camera_id = CAM;
if (camera_id == -1 || !view_enabled || !view_visible[0]) exit;

var view_width_px = camera_get_view_width(camera_id);
var view_height_px = camera_get_view_height(camera_id);
var max_view_x = max(0, room_width - view_width_px);
var max_view_y = max(0, room_height - view_height_px);

// Pozice oCamera je stred zaberu v obou hernich rezimech.
var view_x = x - view_width_px * .5;
var view_y = y - view_height_px * .5;
view_x = round(clamp(view_x, 0, max_view_x));
view_y = round(clamp(view_y, 0, max_view_y));
// Pred vyhlazenim odecteme otres predchoziho snimku, aby se nehromadil.
var next_view_x = lerp(camera_get_view_x(camera_id) - shake_offset_x, view_x, Speed);
var next_view_y = lerp(camera_get_view_y(camera_id) - shake_offset_y, view_y, Speed);
next_view_x = clamp(next_view_x, 0, max_view_x);
next_view_y = clamp(next_view_y, 0, max_view_y);

// Otres pridame az k hotovemu zaberu. Logika mireni pouziva pozici bez nej.
var shake_amount = 0;
if (instance_exists(global.local_player) && global.ViewShake && !oDraw.PauseMenu
&& !oDraw.RespawnMenu && !oDraw.GameEndMenu && !oDraw.spectating
&& !global.my_console[? "active"] && global.local_player.stats.Health_points > 0) {
    shake_amount = global.local_player.ViewShakeValuePower;
}
// U kraje roomky si ulozime opravdu pouzity posun, nikoliv pozadovanou amplitudu.
shake_offset_x = clamp(next_view_x + shake_amount, 0, max_view_x) - next_view_x;
shake_offset_y = clamp(next_view_y + shake_amount, 0, max_view_y) - next_view_y;
camera_set_view_pos(camera_id, next_view_x + shake_offset_x, next_view_y + shake_offset_y);
