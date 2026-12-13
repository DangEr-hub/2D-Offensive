/// @description Insert description here
// You can write your code in this editor
crosshair_x = x;
crosshair_y = y;
DeltaY = 0;
recoil_offset_x = 0;
recoil_offset_y = 0;
recoil_speed = .1;
x = mouse_x;
y = mouse_y;

#region Crosshair shake vars
HitMarker = -1;
WobbleResetSpeed = .25;
var wobble_effect_count = array_length(global.local_player.cs_freq) + 1;
wobble_phase = array_create(wobble_effect_count, 0);
wobble_amplitude = array_create(wobble_effect_count, 0);
x_offset = 0;
y_offset = 0;
scope_sway_x = 0;
scope_sway_y = 0;
scope_sway_strength = 0;
scope_sway_phase_x = random(360);
scope_sway_phase_y = random(360);
aim_x = x;
aim_y = y;
RecoilTimer = [-1, -1];
recoil_pending = false;
Recoil = [0, 0];
StabilizationSpeed = 15;
axis_multiplier = [0, 0];
#endregion

