// Stabilni zaber bez vizualniho otresu. Mys i recoil pocitame v techto souradnicich.
var aim_view_x = camera_get_view_x(CAM);
var aim_view_y = camera_get_view_y(CAM);
var aim_view_width = camera_get_view_width(CAM);
var aim_view_height = camera_get_view_height(CAM);
if (instance_exists(oCamera)) {
    aim_view_x -= oCamera.shake_offset_x;
    aim_view_y -= oCamera.shake_offset_y;
}
var aim_mouse_x = aim_view_x + device_mouse_x_to_gui(0) / display_get_gui_width() * aim_view_width;
var aim_mouse_y = aim_view_y + device_mouse_y_to_gui(0) / display_get_gui_height() * aim_view_height;

recoil_speed = .1;
WobbleResetSpeed = .25;
StabilizationSpeed = 15;
if(instance_exists(global.local_player) && global.local_player.shooting_mode == "Semi"){
	recoil_speed = 1;
	StabilizationSpeed = 9;
}

if(HitMarker > -1){	
	HitMarker += .5;
	if(HitMarker % 4 == 0){
		HitMarker = -1;
	}
}

if(instance_exists(global.local_player)){
	
	#region Wobble

	x_offset = 0;
	y_offset = 0;
	var player_effect_count = array_length(global.local_player.cs_freq);
	for (var i = 0; i < player_effect_count; i++) {
		var phase_step = global.local_player.cs_freq[i];
		var amplitude = global.local_player.cs_amp[i];
		wobble_amplitude[i] = amplitude > 0 ? amplitude : lerp(wobble_amplitude[i], 0, WobbleResetSpeed);
		if (wobble_amplitude[i] < .01) continue;

		// Faze v stupnich. Po 720 stupnich se opakuji obe osy.
		wobble_phase[i] = (wobble_phase[i] + phase_step) mod 720;
		x_offset += dsin(wobble_phase[i]) * wobble_amplitude[i];
		y_offset += dsin(wobble_phase[i] * 1.5) * wobble_amplitude[i];
	}
	#endregion

	#region Recoil
	var horizontal_recoil_multiplier = global.ItemIndex[# global.Inventory[# global.local_player.WeaponID, INDEX.slot_grip], ITEMSTATS.KickBackInaccuracyMultiplier];
	var vertical_recoil_multiplier = global.ItemIndex[# global.Inventory[# global.local_player.WeaponID, INDEX.slot_grip], ITEMSTATS.KickBackPower];	
	var recoilY = global.ItemIndex[# global.local_player.wpn_id, ITEMSTATS.RecoilY] * horizontal_recoil_multiplier;
	var recoilX = global.ItemIndex[# global.local_player.wpn_id, ITEMSTATS.RecoilX] * vertical_recoil_multiplier;
	
	if(global.ItemIndex[#global.Inventory[# global.local_player.WeaponID, INDEX.slot_id], ITEMSTATS.HardRecoil] == true){
		
		#region Hard recoil
		if(global.local_player.KickBack > 0){
			
			#region Variables
			var KBPhase1 = global.ItemIndex[#global.Inventory[# global.local_player.WeaponID, INDEX.slot_id], ITEMSTATS.KBPhase1];
			var KBPhase2 = global.ItemIndex[#global.Inventory[# global.local_player.WeaponID, INDEX.slot_id], ITEMSTATS.KBPhase2];
			#endregion

			if ((!global.local_player.CanShoot && global.local_player.ShootTimer >= global.ItemIndex[# global.Inventory[# global.local_player.WeaponID, INDEX.slot_id], ITEMSTATS.ShootTimer] / 2 ) 
			|| (global.local_player.shooting)) {
				
				#region Recoil mechanic
			    axis_multiplier[1] = -sign(global.ItemIndex[#global.Inventory[# global.local_player.WeaponID, INDEX.slot_id], ITEMSTATS.RecoilY]);
			    var targetX = aim_mouse_x;
			    var targetY = aim_mouse_y;
				
			    if (global.local_player.KickBack == KBPhase1 || global.local_player.KickBack == KBPhase2) {
			        global.local_player.DeltaKickBack = global.local_player.KickBack;
			    }					

			    if (global.local_player.KickBack <= KBPhase1) {
					targetY = aim_mouse_y - global.local_player.KickBack * recoilY;
			    } else if (global.local_player.KickBack < KBPhase2) {
			        targetX -= ((global.local_player.KickBack - global.local_player.DeltaKickBack) * recoilX);
					targetY = aim_mouse_y - DeltaY;
			    } else {
					targetX += ((global.local_player.KickBack - global.local_player.DeltaKickBack) * recoilX) - ((KBPhase2 - KBPhase1) * recoilX);
					targetY = aim_mouse_y - DeltaY;
			    }

				// Pohyb myši je okamžitý, vyhlazuje se jen odchylka od ní.
				x = aim_mouse_x + lerp(recoil_offset_x, targetX - aim_mouse_x, recoil_speed);
				y = aim_mouse_y + lerp(recoil_offset_y, targetY - aim_mouse_y, recoil_speed);

				if(global.local_player.KickBack <= KBPhase1){
					DeltaY = aim_mouse_y - targetY;
				}
				#endregion
				
			}else {
				
				#region Recoil reset
				axis_multiplier[0] = sign(global.local_player.crosshair_position[0] - aim_mouse_x);
				distance[0] = abs(global.local_player.crosshair_position[0] - aim_mouse_x);
				distance[1] = abs(global.local_player.crosshair_position[1] - aim_mouse_y);
				
				if(axis_multiplier[0] == -1){ //If recoil goes to the left
					if(x < aim_mouse_x){
						x = global.local_player.crosshair_position[0] - (distance[0]/global.local_player.KickBack * axis_multiplier[0]);
					}else{
						x = aim_mouse_x;
					}
				}else if(axis_multiplier[0] == 1){ //If recoil goes to the right
					if(x > aim_mouse_x){
						x = global.local_player.crosshair_position[0] - (distance[0]/global.local_player.KickBack * axis_multiplier[0]);
					}else{
						x = aim_mouse_x;
					}
				}
				
				if(axis_multiplier[1] == -1){ //If recoil goes up
					if(y < aim_mouse_y){
						y = global.local_player.crosshair_position[1] - (distance[1]/global.local_player.KickBack * axis_multiplier[1]);
					}else{
						y = aim_mouse_y;
					}
				}else if(axis_multiplier[1] == 1){ //If recoil goes down
					if(y > aim_mouse_y){
						y = global.local_player.crosshair_position[1] - (distance[1]/global.local_player.KickBack * axis_multiplier[1]);
					}else{
						y = aim_mouse_y;
					}
				}
				#endregion
				
			}
		}else{
			x = aim_mouse_x//lerp(x, aim_mouse_x, WobbleResetSpeed);
			y = aim_mouse_y//lerp(y, aim_mouse_y, WobbleResetSpeed);
		}
		#endregion
		
	}else{

		#region Basic recoil
		if(recoil_pending){
			RecoilTimer[0] = floor(abs(recoilY)/StabilizationSpeed);
			RecoilTimer[1] = floor(abs(recoilX)/StabilizationSpeed);
		}
		
		
		#region Recoil Y
		if(RecoilTimer[0] > -1){
			Recoil[0] += StabilizationSpeed * sign(recoilY);
			Recoil[0] = min(Recoil[0], recoilY * global.local_player.KickBack);
			RecoilTimer[0] --;
		}else{
			Recoil[0] -= StabilizationSpeed * sign(recoilY);
			Recoil[0] = max(0, Recoil[0]);
		}
		#endregion
		
		#region Recoil X
		if(RecoilTimer[1] > -1){
			if(global.Inventory[# global.local_player.WeaponID, INDEX.slot_ammo] % 2 == 0){ 
				Recoil[1] += StabilizationSpeed * sign(recoilX);
				Recoil[1] = min(Recoil[1], recoilX * global.local_player.KickBack);
			}else{
				Recoil[1] -= StabilizationSpeed * sign(recoilX);
				Recoil[1] = min(abs(Recoil[1]), recoilX * global.local_player.KickBack);
			}
			RecoilTimer[1] --;
		}else{
			Recoil[1] -= StabilizationSpeed * sign(recoilX);
			Recoil[1] = clamp(Recoil[1], 0, aim_mouse_x);
		}
		#endregion
		
		
		x = aim_mouse_x - Recoil[1];//lerp(x, aim_mouse_x - Recoil[1]//, WobbleResetSpeed*2);
		y = aim_mouse_y - Recoil[0];//lerp(y, aim_mouse_y - Recoil[0]//, WobbleResetSpeed*2);
		
		#endregion
		
	}
	recoil_pending = false;
	// Fade only the recoil offset near the opposite viewport edge. This keeps
	// the spray pattern intact while allowing the crosshair to reach every edge.
	var view_left = aim_view_x;
	var view_top = aim_view_y;
	var view_right = view_left + aim_view_width;
	var view_bottom = view_top + aim_view_height;
	// Uložíme recoil před ořezem u okraje kamery.
	recoil_offset_x = x - aim_mouse_x;
	recoil_offset_y = y - aim_mouse_y;
	var recoil_from_mouse_x = recoil_offset_x;
	var recoil_from_mouse_y = recoil_offset_y;

	if(recoil_from_mouse_x < 0){
		recoil_from_mouse_x *= clamp((view_right - aim_mouse_x) / max(1, abs(recoil_from_mouse_x)), 0, 1);
	}else if(recoil_from_mouse_x > 0){
		recoil_from_mouse_x *= clamp((aim_mouse_x - view_left) / max(1, abs(recoil_from_mouse_x)), 0, 1);
	}

	if(recoil_from_mouse_y < 0){
		recoil_from_mouse_y *= clamp((view_bottom - aim_mouse_y) / max(1, abs(recoil_from_mouse_y)), 0, 1);
	}else if(recoil_from_mouse_y > 0){
		recoil_from_mouse_y *= clamp((aim_mouse_y - view_top) / max(1, abs(recoil_from_mouse_y)), 0, 1);
	}

	x = clamp(aim_mouse_x + recoil_from_mouse_x, view_left, view_right);
	y = clamp(aim_mouse_y + recoil_from_mouse_y, view_top, view_bottom);
	#endregion

	#region Scope sway
	var target_sway_strength = 0;
	if(global.local_player.ScopeIn){
		var stamina_ratio = clamp(
			global.local_player.stats.Stamina_points / max(1, (IS_NET ? 100 : global.player_stats.Max_stamina)),
			0,
			1
		);
		target_sway_strength = lerp(20, 10, stamina_ratio);

		if(global.local_player.moving_state == STATES_PLAYER.prone_state){
			target_sway_strength *= 0.5;
		}else if(global.local_player.Moving){
			target_sway_strength *= 2.0;
		}

		scope_sway_phase_x += 1.15 * global.time_step;
		scope_sway_phase_y += 0.85 * global.time_step;
	}

	var sway_lerp = min(1, 0.75 * global.time_step);
	scope_sway_strength = lerp(scope_sway_strength, target_sway_strength, sway_lerp);
	scope_sway_x = (dsin(scope_sway_phase_x) + dsin(scope_sway_phase_y * 0.7) * 0.35) * scope_sway_strength;
	scope_sway_y = (dsin(scope_sway_phase_y) + dsin(scope_sway_phase_x * 0.55) * 0.25) * scope_sway_strength * 1.25;

	#endregion
	
}

if(global.Inventory[# global.local_player.WeaponID, INDEX.slot_grip] == ITEM.bipod){
	if(global.local_player.moving_state == STATES_PLAYER.prone_state){
		x_offset = 0;
		y_offset = 0;
		scope_sway_x = 0;
		scope_sway_y = 0;
	}
}

x = round(x);
y = round(y);
aim_x = clamp(x + scope_sway_x +  x_offset, aim_view_x, aim_view_x + aim_view_width);
aim_y = clamp(y + scope_sway_y +  y_offset, aim_view_y, aim_view_y + aim_view_height);
if (instance_exists(global.local_player)) {
	global.local_player.crosshair_x = aim_x;
	global.local_player.crosshair_y = aim_y;
}
crosshair_x = (aim_x - aim_view_x) * (global.GuiW / aim_view_width);
crosshair_y = (aim_y - aim_view_y) * (global.GuiH / aim_view_height);
