draw_set_font(set_font("Console"));
var TextHeightSmall = string_height("a");
draw_set_valign(fa_middle);




if(instance_exists(oPlayer) && RespawnMenu == false && PauseMenu == false && !spectating && !instance_exists(oBuyMenu)){
	
	
	#region Draw lens flare
	if(instance_exists(oObjectLamp)){
		with(oObjectLamp){
			draw_lens_flare(id, global.local_player, spr_FlareEffect, 0.5, 1, 0.1 * oLightRenderer.intensity, .25 * oLightRenderer.intensity, sprite_get_width(spr_FlareEffect)*.5);
		}
	}
	#endregion
	
	#region Draw flashed background
	if(global.local_player.FlashedBackGround != -1){
		draw_sprite_ext(global.local_player.FlashedBackGround, 0, 0, 0, global.GuiW/sprite_get_width(global.local_player.FlashedBackGround), global.GuiH/sprite_get_height(global.local_player.FlashedBackGround), 0, c_white, global.local_player.FlashedAlpha);	
	}
	#endregion
	
	#region Draw scope
	if (global.local_player.ScopeIn == true) {
		var inaccuracy = inaccuracy_formula(global.Inventory[# global.local_player.WeaponID, INDEX.slot_id], global.local_player);
		if(global.local_player.player_has_scope == 0){
			var ScopeBlurValue = min((.005 + (global.local_player.ViewShake / 100)) * 5*inaccuracy, 0.1);
			BlurValue = lerp(BlurValue, ScopeBlurValue, 0.05);
			var ScopeRadius = sprite_get_width(spr_SniperScope) * 1.75;
			SurfaceWidth = global.GuiW;
			SurfaceHeight = global.GuiH;
			if (!surface_exists(BlackoutSurface)) {
				BlackoutSurface = surface_create(SurfaceWidth, SurfaceHeight);
			} else if (surface_get_width(BlackoutSurface) != SurfaceWidth || surface_get_height(BlackoutSurface) != SurfaceHeight) {
				surface_resize(BlackoutSurface, SurfaceWidth, SurfaceHeight);
			}
			
			#region Fish eye zoom
			var scope_zoom_value = 1.5;
			ZoomValue = lerp(ZoomValue, scope_zoom_value, .01);
			var captureWidth = ScopeRadius * 4;
			var captureHeight = ScopeRadius * 4;
			var captureX = (oCrosshair.crosshair_x - captureWidth / 2);
			var captureY = (oCrosshair.crosshair_y - captureHeight / 2);
			var scope_source_surface = application_surface;
			if(surface_exists(final_surface)){
				scope_source_surface = final_surface;
			}

			if(!surface_exists(zoomSurface)){
				zoomSurface = surface_create(captureWidth, captureHeight);
			}else if(surface_get_width(zoomSurface) != captureWidth || surface_get_height(zoomSurface) != captureHeight){
				surface_resize(zoomSurface, captureWidth, captureHeight);
			}

			surface_set_target(zoomSurface);
			draw_clear_alpha(c_black, 0);
			draw_surface_part_ext(scope_source_surface, captureX, captureY, captureWidth, captureHeight, 0, 0, 1, 1, c_olive, 1);
			surface_reset_target();

			// Set the fish-eye shader
			shader_set(shd_FishEye);
			shader_set_uniform_f(shader_get_uniform(shd_FishEye, "u_zoomFactor"), ZoomValue); // Adjust this for the zoom level you want
			draw_surface(zoomSurface, captureX, captureY);
			shader_reset();
			#endregion
			
			
			#region Draw black surface
			surface_set_target(BlackoutSurface);
			draw_clear_alpha(c_black, 1);
			gpu_set_blendmode(bm_subtract);

			// Draw a circle at the mouse position to create a "view" in the black surface
			draw_circle(oCrosshair.crosshair_x, oCrosshair.crosshair_y, ScopeRadius, false);

			gpu_set_blendmode(bm_normal);
			
			draw_set_alpha(.5);
			draw_circle_color(oCrosshair.crosshair_x, oCrosshair.crosshair_y, ScopeRadius, c_olive, c_olive, false);
			draw_set_alpha(1);
			surface_reset_target();
			draw_surface(BlackoutSurface, 0, 0);
			#endregion
			
			#region Draw scope
		    shader_set(shd_Blur1Pass);
		    shader_set_uniform_f(usize, 64, 64, BlurValue);
			draw_sprite_ext(spr_SniperScope, global.local_player.player_has_scope, oCrosshair.crosshair_x, oCrosshair.crosshair_y, 4.2, 4.2, 0, c_white, 0.75);
			shader_reset();
			#endregion
			
		}else if(global.local_player.player_has_scope == 1){
			var ScopeBlurValue = min((.0025 + (global.local_player.ViewShake / 250)) * inaccuracy, 0.15);
			BlurValue = lerp(BlurValue, ScopeBlurValue, 0.05);
		    shader_set(shd_Blur1Pass);
		    shader_set_uniform_f(usize, 64, 64, BlurValue);
			draw_sprite_ext(spr_SniperScope, global.local_player.player_has_scope, oCrosshair.crosshair_x, oCrosshair.crosshair_y, 2.1, 2.1, 0, c_white, 1);
			shader_reset();
		}

	}else{
		if(surface_exists(zoomSurface)){
			surface_free(zoomSurface);
		}
		zoomSurface = -1;
		if(surface_exists(BlackoutSurface)){
			surface_free(BlackoutSurface);
		}
		BlackoutSurface = -1;
		if(surface_exists(final_surface)){
			surface_free(final_surface);
		}
		final_surface = -1;
		if(ZoomValue != 1){
			ZoomValue = 1;	
		}
	}
	#endregion
	
	#region Draw snow fog
	if(global.local_player.current_building_id == -1 && global.Weather == WEATHER.SNOW){
		draw_set_color(c_white);
		draw_set_alpha(.1);
		draw_rectangle(0, 0, global.GuiW, global.GuiH, false);
		draw_set_color(c_white);
		draw_set_alpha(1);
	}else if(global.local_player.current_building_id == -1 && global.Weather == WEATHER.RAIN){
		draw_set_color(c_dkgray);
		draw_set_alpha(.5);
		draw_rectangle(0, 0, global.GuiW, global.GuiH, false);
		draw_set_color(c_white);
		draw_set_alpha(1);
	}
	#endregion
	
	if(global.local_player.player_has_scope != 0 || (global.local_player.player_has_scope == 0 && global.local_player.ScopeIn == false)){
		
		#region Draw inventory controls
		if(instance_exists(oInventory)){
			var str = "Quick equip: [" + keycode_to_string(vk_control) + "] + [" + keycode_to_string(mb_right) + "]";
			var tx = display_get_gui_width() * .5 - string_width(str)/2;
			var ty = 15;
			draw_set_font(set_font("GUI_small"));
			draw_text_outlined(tx, ty, str, c_white, c_black, 1);
		}
		#endregion
				
		#region Draw mortar GUI
		if (global.local_player.moving_state == STATES_PLAYER.mortar_state) {
		    var mortar_object = instance_nearest(global.local_player.x, global.local_player.y, oMortar);	
			var xx = (mortar_object.x - oDraw.ViewX) * (global.GuiW / oDraw.ViewW);
			var yy = (mortar_object.y - oDraw.ViewY) * (global.GuiH / oDraw.ViewH);

			// hranice GUI
			var left   = 0;
			var right  = global.GuiW;
			var top    = 0;
			var bottom = global.GuiH;
			// osy
			draw_set_color(c_white);
			draw_line_width(left,  yy, right, yy, 2);   // X osa
			draw_line_width(xx, top,  xx, bottom, 2);   // Y osa
			
			
			var range_left   = mortar_object.x - camera_get_view_x(CAM);
			var range_right  = camera_get_view_x(CAM) + oDraw.ViewW - mortar_object.x;
			var range_top    = mortar_object.y - camera_get_view_y(CAM);
			var range_bottom = camera_get_view_y(CAM) + oDraw.ViewH - mortar_object.y;
			var step = 50;

			// scale ROOM -> GUI
			var sx = global.GuiW / oDraw.ViewW;
			var sy = global.GuiH / oDraw.ViewH;

			// ===== Y osa =====

			// nahoru (+Y)
			for(var d = step; d <= range_top; d += step){
			    draw_text(xx + string_height("a"), yy - d * sy, string(d));
				draw_line_width(xx - 4, yy - d * sy, xx + 4, yy - d * sy, 2);
			}

			// dolů (-Y)
			for(var d = step; d <= range_bottom; d += step){
			    draw_text(xx + string_height("a"), yy + d * sy, string(-d));
				draw_line_width(xx - 4, yy + d * sy, xx + 4, yy + d * sy, 2);
			}

			// ===== X osa =====

			// doprava (+X)
			for(var d = step; d <= range_right; d += step){
			    draw_text(xx + d * sx, yy + string_height("a"), string(d));
				draw_line_width(xx + d * sx + string_width(string(-d))/4, yy - 4, xx + d * sx + string_width(string(-d))/4, yy + 4, 2);
			}

			// doleva (-X)
			for(var d = step; d <= range_left; d += step){
			    draw_text(xx - d * sx, yy + string_height("a"), string(-d));
				draw_line_width(xx - d * sx + string_width(string(-d))/2, yy - 4, xx - d * sx + string_width(string(-d))/2, yy + 4, 2);
			}


		}
		#endregion
		
		#region Bokeh effect
		if(instance_exists(oLightRenderer)){
			if(oLightRenderer.intensity > 1){
				for (var i = 0; i < numParticles; i++) {
				    var px = bokehProperties[i, 0];
				    var py = bokehProperties[i, 1];
				    var size = bokehProperties[i, 2];
				    var alpha = clamp(0.05, 0, bokehProperties[i, 3] * oLightRenderer.intensity);
					shader_set(shd_Blur1Pass);
					shader_set_uniform_f(usize, 128, 128, .5);
				    draw_sprite_ext(spr_FlareEffect, 0, px, py, size, size, 0, c_white, alpha);
					shader_reset();
				}
			}
		}
		#endregion
		
		#region Draw airplane health
		with(oAirPlane){
			if(global.draw_damage == true){
				var HealthX = (x - oDraw.ViewX) * (global.GuiW / oDraw.ViewW);
				var HealthY = (y - oDraw.ViewY) * (global.GuiH / oDraw.ViewH);
				draw_set_font(set_font("Console"));
				draw_set_color(c_black);
				var health_bar_x = HealthX - round(sprite_width/2);
				var health_bar_y = HealthY - sprite_height/2;
				draw_health_bar_fill(health_bar_x, health_bar_y, stats.Damage_health_points/stats.Max_health_points, global.gui_scale, c_yellow, 1);
				draw_health_bar_fill(health_bar_x, health_bar_y, stats.Health_points/stats.Max_health_points, global.gui_scale, c_red, 1, false);
			}
		}
		#endregion
		
		#region Draw rain lens flare
		if((global.Weather == WEATHER.RAIN || global.Weather == WEATHER.SNOW) && global.local_player.current_building_id != -1){
			rain_flares = [];
			rain_timer = -1;
		}else{
		rain_timer--;
		var max_n = 50;
    
		if(rain_timer <= 0){
			var rain_time = irandom_range(game_get_speed(gamespeed_fps) * 0.5, game_get_speed(gamespeed_fps) * 2);	
			if(global.Weather == WEATHER.RAIN || global.Weather == WEATHER.SNOW){
				rain_time = irandom_range(game_get_speed(gamespeed_fps) * 0.05, game_get_speed(gamespeed_fps) * 0.1);
			}			
			if(global.local_player.in_water){
				rain_time = irandom_range(1, 5);
			}
			if(array_length(rain_flares) < max_n){
			    var flare = {
			        xx: random(global.GuiW),
			        yy: random(global.GuiH),
			        size: global.Weather == WEATHER.SNOW ? random_range(0.25, 0.5) : random_range(0.5, 1),
			        alpha: random_range(0.1, 0.15),
			        life: irandom_range(game_get_speed(gamespeed_fps) * 3, game_get_speed(gamespeed_fps) * 5),
			        drift_x: random_range(-0.1, 0.1),
			        drift_y: random_range(-0.05, 0.05),
					angle: random(360),
					spr: (global.Weather == WEATHER.RAIN || global.local_player.in_water || global.Weather == WEATHER.SUN) ? spr_FlareEffect : spr_SnowFlake,
					col: global.Weather == WEATHER.SUN  ? c_orange : (global.Weather == WEATHER.RAIN ? c_aqua : c_white)
			    };
			    array_push(rain_flares, flare);
			}
			rain_timer = rain_time;
		}
		for(var i = array_length(rain_flares) - 1; i >= 0; i--){
			var f = rain_flares[i];
    
			f.life--;
			f.alpha -= 0.0005;
			f.xx += f.drift_x;
			f.yy += f.drift_y;
			f.xx = clamp(f.xx, 0, global.GuiW);
			f.yy = clamp(f.yy, 0, global.GuiH);

			if(irandom(100) == 0){
				f.alpha += 0.1;
			}
    
			if(f.life <= 0 || f.alpha <= 0){
				array_delete(rain_flares, i, 1);
			}else{
				rain_flares[i] = f;
			}
		}
		for(var i = 0; i < array_length(rain_flares); i++){
			var f = rain_flares[i];
    
			draw_sprite_ext(
				f.spr,
				0,
				f.xx,
				f.yy,
				f.size,
				f.size,
				f.angle,
				f.col,
				f.alpha
			);
		}
		}

		#endregion

		#region Draw enemy health
		with(oBot){
			var roof = collision_point(x, y, oRoof, true, false);
			var covered_by_roof = false;
			if(roof != noone) covered_by_roof = roof.visible && roof.image_alpha > 0;
			if(stats.Health_points > 0 && Visible == true && !covered_by_roof){
				var HealthX = (x - oDraw.ViewX) * (global.GuiW / oDraw.ViewW);
				var HealthY = (y - oDraw.ViewY) * (global.GuiH / oDraw.ViewH);
				var select_x = (headshot_x - oDraw.ViewX) * (global.GuiW / oDraw.ViewW);
				var select_y = (headshot_y - oDraw.ViewY) * (global.GuiH / oDraw.ViewH);
				var default_xx = round(HealthX - sprite_width/2);
				var default_yy = round(HealthY - sprite_height*.75 - sprite_get_height(spr_HealthBar)*global.gui_scale*1.1);
				var bar_spacing = round(sprite_get_height(spr_ranks)*.5 * global.gui_scale);
				draw_set_font(set_font("Console"));
				draw_set_color(c_black);
				
				if(global.draw_damage == true){
					var health_bar_x = round(HealthX - sprite_width/2);
					var health_bar_y = round(HealthY - sprite_height/2);
					draw_health_bar_fill(health_bar_x, health_bar_y, stats.Damage_health_points/stats.Max_health_points, global.gui_scale, c_yellow, global.gui_alpha);
					draw_health_bar_fill(health_bar_x, health_bar_y, stats.Health_points/stats.Max_health_points, global.gui_scale, c_red, global.gui_alpha, false);
				}
				
				if(id == global.local_player.selected_bot){
					draw_sprite_ext(spr_BotSelect, 0, select_x, select_y, 0.5 * global.gui_scale, 0.5 * global.gui_scale, false, c_white, global.gui_alpha);
				}

				if (planting) {
					draw_health_bar_fill(default_xx, default_yy, planting_value / max(1, planting_max), global.gui_scale, c_orange, global.gui_alpha);
					default_yy -= bar_spacing;
				}

				if(healing == true){
					var healing_duration = max(1, global.ItemIndex[#ITEM.HealingKit, ITEMSTATS.ReloadSpeed]);
					draw_health_bar_fill(default_xx, default_yy, healing_time/healing_duration, global.gui_scale, c_purple, global.gui_alpha);
					default_yy -= bar_spacing;
				}

				if(Reloading == true){
					var reload_duration = max(1, global.ItemIndex[#WeaponID[WeaponPositionID], ITEMSTATS.ReloadSpeed]);
					draw_health_bar_fill(default_xx, default_yy, ReloadTime/reload_duration, global.gui_scale, c_dkgray, global.gui_alpha);
					default_yy -= bar_spacing;
				}
			
				if(equip_timer > -1){
					var equip_duration = max(1, global.ItemIndex[#WeaponID[1 - WeaponPositionID], ITEMSTATS.EquipTime]);
					draw_health_bar_fill(default_xx, default_yy, equip_time/equip_duration, global.gui_scale, c_olive, global.gui_alpha);
					default_yy -= bar_spacing;
				}
					
				//if!(instance_exists(oInventory)){
				//	draw_sprite_ext(spr_ranks, get_rank(global.game_struct.Enemy_ep[global.game_struct.Current_game]), default_xx, default_yy, 1, 1, 0, c_white, global.gui_alpha);
				//}
			}
		}
		#endregion

        #region Draw tank health
        if (global.draw_damage) with (oTankTop) {
            if (!visible || stats.Health_points <= 0) continue;
            var roof = collision_point(x, y, oRoof, true, false);
            if (roof != noone && roof.visible && roof.image_alpha > 0) continue;
            var HealthX = (x - oDraw.ViewX) * (global.GuiW / oDraw.ViewW);
            var HealthY = (y - oDraw.ViewY) * (global.GuiH / oDraw.ViewH);
            var health_bar_x = round(HealthX - sprite_width / 2);
            var health_bar_y = round(HealthY - sprite_height / 2);
            draw_health_bar_fill(health_bar_x, health_bar_y, stats.Damage_health_points / stats.Max_health_points, global.gui_scale, c_yellow, global.gui_alpha);
            draw_health_bar_fill(health_bar_x, health_bar_y, stats.Health_points / stats.Max_health_points, global.gui_scale, c_red, global.gui_alpha, false);
        }
        #endregion


		#region Draw damage indicator
		with(oDamageIndicator){
			// Posuzujeme puvodni misto zasahu, aby stoupajici indikator nevyjel ze strechy.
			if (Sprite != spr_Coin && position_under_visible_roof(xstart, ystart)) continue;
		    var xx = (x - oDraw.ViewX) * (global.GuiW / oDraw.ViewW);
		    var yy = (y - oDraw.ViewY) * (global.GuiH / oDraw.ViewH);
			draw_set_font(Font);
		    draw_text_outlined(xx, yy, Damage_Indicator, Color, c_black, 1);
		    draw_sprite_ext(Sprite, SpriteID, xx + string_width(Damage_Indicator), yy, 1, 1, 0, c_white, 1);
			draw_set_font(set_font("Console"));
		}
		#endregion
		
		
	
		#region Draw use button
		// Auto zatím ovládáme pouze v singleplayeru; nápověda používá skutečně přiřazenou klávesu.
		if (!IS_NET && global.draw_hud && !instance_exists(oInventory)
		&& (global.local_player.moving_state == STATES_PLAYER.none_state || global.local_player.moving_state == STATES_PLAYER.car_state)) {
			var driving_car = global.local_player.moving_state == STATES_PLAYER.car_state;
			var nearby_car = driving_car ? global.local_player.car_object : instance_nearest(global.local_player.x, global.local_player.y, oCars);
			if (instance_exists(nearby_car) && point_distance(global.local_player.x, global.local_player.y, nearby_car.x, nearby_car.y) <= 160) {
				// Převod středu auta ze souřadnic místnosti do GUI.
				var car_gui_x = (nearby_car.x - ViewX) * (global.GuiW / ViewW);
				var car_gui_y = (nearby_car.y - ViewY) * (global.GuiH / ViewH);
				var car_prompt = (driving_car ? "Exit - [" : "[") + keycode_to_string(global.KeyBinds[| KEY.Interact]) + "]";
				draw_text_outlined(round(car_gui_x - string_width(car_prompt) * .5), round(car_gui_y), car_prompt, c_white, c_black, 1);
			}
		}
		if(!instance_exists(oInventory) && global.draw_hud){
			if(!IS_NET && instance_exists(oRespawnPoint)){
				var respawn_point = instance_nearest(global.local_player.x, global.local_player.y, oRespawnPoint);
				if(instance_exists(respawn_point)
				&& point_distance(global.local_player.x, global.local_player.y, respawn_point.x, respawn_point.y) <= 96){
					var respawn_gui_x = (respawn_point.x - ViewX) * (global.GuiW / ViewW);
					var respawn_gui_y = (respawn_point.y - ViewY) * (global.GuiH / ViewH);
					var respawn_prompt = "Set respawn point - " + keycode_to_string(global.KeyBinds[| KEY.Interact]);
					draw_text_outlined(round(respawn_gui_x - string_width(respawn_prompt) * .5), round(respawn_gui_y), respawn_prompt, c_white, c_black, 1);
				}
			}
			if(instance_exists(oItems)){
				with(oItems){
					var xx = (x - oDraw.ViewX) * (global.GuiW / oDraw.ViewW);
					var yy = (y - oDraw.ViewY) * (global.GuiH / oDraw.ViewH);
				    if(Visible && distance_to_object(global.local_player) <= global.local_player.PickUpDistance){
						draw_text_outlined(round(xx) - string_width(tr_name(image_index))/4, round(yy) - string_height("a"), tr_name(image_index), c_white, c_black, 1);
						if (image_index != ITEM.Bomb || global.local_player.stats.Team == TEAM.TERRORIST) {
							draw_text_outlined(round(xx), round(yy), item_loadout_full(image_index) ? tr("Full_loadout") : oDraw.Pick, c_white, c_black, 1);
						}
				    }
				}
			}
			
			if(global.local_player.moving_state == STATES_PLAYER.none_state){
				if(instance_exists(oMachineGun)){
					with(oMachineGun){
						var xx = (x - oDraw.ViewX) * (global.GuiW / oDraw.ViewW);
						var yy = (y - oDraw.ViewY) * (global.GuiH / oDraw.ViewH);
					    if(distance_to_object(global.local_player) <= global.local_player.PickUpDistance){   
							draw_text_outlined(round(xx), round(yy), oDraw.Pick, c_white, c_black, 1);
					    }
					}
				}
			
				if(instance_exists(oMortar)){
					with(oMortar){
						var xx = (x - oDraw.ViewX) * (global.GuiW / oDraw.ViewW);
						var yy = (y - oDraw.ViewY) * (global.GuiH / oDraw.ViewH);
					    if(distance_to_object(global.local_player) <= global.local_player.PickUpDistance){   
							draw_text_outlined(round(xx), round(yy), oDraw.Pick, c_white, c_black, 1);
					    }
					}
				}
			}

			if (global.local_player.stats.Team == TEAM.POLICE && instance_exists(oHostage)) {
				var hostage = find_nearest_available_hostage(global.local_player.x, global.local_player.y);
				if (instance_exists(hostage) && !hostage.rescuing
				&& point_distance(global.local_player.x, global.local_player.y, hostage.x, hostage.y) <= HOSTAGE_RANGE && hostage.Visible) {
					var hostage_x = (hostage.x - ViewX) * (global.GuiW / ViewW);
					var hostage_y = (hostage.y - ViewY) * (global.GuiH / ViewH);
					var hostage_prompt = tr("Take_hostage") + " - [" + keycode_to_string(global.KeyBinds[| KEY.HostageTake]) + "]";
					draw_text_outlined(round(hostage_x - string_width(hostage_prompt) * .5), round(hostage_y), hostage_prompt, c_white, c_black, 1);
				}
			}

			if (global.local_player.stats.Team == TEAM.POLICE && instance_exists(oBomb)) {
				var bomb = instance_nearest(global.local_player.x, global.local_player.y, oBomb);
				if (instance_exists(bomb) && point_distance(global.local_player.x, global.local_player.y, bomb.x, bomb.y) <= HOSTAGE_RANGE/2 && bomb.Visible) {
					var bomb_x = (bomb.x - ViewX) * (global.GuiW / ViewW);
					var bomb_y = (bomb.y - ViewY) * (global.GuiH / ViewH);
					var defuse_prompt = tr("Defuse_bomb") + " - [" + keycode_to_string(global.KeyBinds[| KEY.Defuse]) + "]";
					draw_text_outlined(round(bomb_x - string_width(defuse_prompt) * .5), round(bomb_y), defuse_prompt, c_white, c_black, 1);
				}
			}

			if (instance_exists(oDoor)) {
				var door = instance_nearest(global.local_player.x, global.local_player.y, oDoor);
				if (instance_exists(door) && point_distance(global.local_player.x, global.local_player.y, door.x, door.y) <= 96) {
					var door_center_x = (door.bbox_left + door.bbox_right) * 0.5;
					var door_center_y = (door.bbox_top + door.bbox_bottom) * 0.5;

					var door_x = (door_center_x - ViewX) * (global.GuiW / ViewW);
					var door_y = (door_center_y - ViewY) * (global.GuiH / ViewH);
					var door_action = door.opened ? "Close" : "Open";
					var door_prompt = door_action + " - [" + keycode_to_string(global.KeyBinds[| KEY.Door]) + "]";
					draw_text_outlined(round(door_x - string_width(door_prompt) * .5), round(door_y), door_prompt, c_white, c_black, 1);
				}
			}

			if (!instance_exists(oTerminal) && instance_exists(oTerminalTile)) {
				var terminal_tile = instance_nearest(global.local_player.x, global.local_player.y, oTerminalTile);
				if (instance_exists(terminal_tile) && point_distance(global.local_player.x, global.local_player.y, terminal_tile.x, terminal_tile.y) <= 96) {
					var terminal_x = ((terminal_tile.bbox_left + terminal_tile.bbox_right) * .5 - ViewX) * (global.GuiW / ViewW);
					var terminal_y = ((terminal_tile.bbox_top + terminal_tile.bbox_bottom) * .5 - ViewY) * (global.GuiH / ViewH);
					var terminal_prompt = "Open - [" + keycode_to_string(global.KeyBinds[| KEY.Interact]) + "]";
					draw_text_outlined(round(terminal_x - string_width(terminal_prompt) * .5), round(terminal_y), terminal_prompt, c_white, c_black, 1);
				}
			}
		}
		#endregion

		#region Draw aimpunch
		if(instance_exists(global.local_player)){
			if (global.local_player.stats.Health_points > 0 && global.local_player.AimPunchTimer > -1) {
				var scale = choose(-1, 1);
				draw_sprite_ext(spr_AimPunch, global.local_player.AimPunchDir, 0, 0, global.GuiW/sprite_get_width(spr_AimPunch),
				global.GuiH/sprite_get_height(spr_AimPunch), 0, c_white, max(global.local_player.AimPunchMultiplier, 0.5));
			}
		}
		#endregion	

		if(!instance_exists(oInventory) && global.draw_hud){
			
			#region Draw shooting mode
			var weapon = global.Inventory[# global.local_player.WeaponID, INDEX.slot_id];
			if(global.ItemIndex[# weapon, ITEMSTATS.Type] == "Weapon" && global.ItemIndex[# weapon, ITEMSTATS.WeaponTypeClass] != WEAPON_CLASS.KNIFE){ 
				var shooting_mode_string = ds_list_find_value(global.ItemIndex[#global.Inventory[# global.local_player.WeaponID, INDEX.slot_id], ITEMSTATS.ShootingMode], global.local_player.weapon_shooting_mode) + 
											"[" + keycode_to_string(global.KeyBinds[| KEY.ChangeMode]) + "]";
				var shooting_mode_x = display_get_gui_width()/2 - string_width(shooting_mode_string);
				var shooting_mode_y = display_get_gui_height() - HUDShift*2;
				draw_text_outlined(shooting_mode_x, shooting_mode_y, shooting_mode_string, c_white, c_black, 1);
			}
			#endregion
			
			#region Draw item switching outside of inventory
			#endregion
			
			
			#region Draw player healtbars, mags and money
			var bar_gap = (sprite_get_height(spr_HealthBar)*global.gui_scale);
			var HealthX = HUDShift;
			var HealthY = global.GuiH - HUDShift - bar_gap;
			var StaminaX = HUDShift;
			var StaminaY = HealthY - bar_gap*2;
			var xp_x = HUDShift;
			var xp_y = StaminaY - bar_gap*2;
			var MagX = HealthX + sprite_get_width(spr_HealthBar) * 2 * global.gui_scale + HUDShift;
			var MagY = StaminaY;
			var AmmoSpriteWidth = (sprite_get_bbox_right(spr_AmmoType) - sprite_get_bbox_left(spr_AmmoType))*global.gui_scale;
			var AmmoDrawValue = min(round(global.Inventory[# global.local_player.WeaponID, INDEX.slot_clip_ammo]/global.ItemIndex[# global.Inventory[# global.local_player.WeaponID, INDEX.slot_id], ITEMSTATS.MaxAmmo]), 10);
			var AmmoRemain = round(global.Inventory[# global.local_player.WeaponID, INDEX.slot_clip_ammo]/global.ItemIndex[# global.Inventory[# global.local_player.WeaponID, INDEX.slot_id], ITEMSTATS.MaxAmmo]) - AmmoDrawValue;
			var Value = 0;
			var money_string = tr("Money") + ": " + string(global.player_stats.Money);
			money_x = HUDShift;
			money_y = StaminaY - bar_gap*4.5;
			if (IS_NET) money_y += bar_gap * 2; // Misto skryteho XP baru; pozice itemu se odvodi nize.
			var life_x = HUDShift * 2;
			var life_y = money_y - sprite_get_height(spr_Icons) * global.gui_scale;
			var w = sprite_get_width(spr_Icons) * global.gui_scale * 1.1;
			
			if(global.Inventory[#global.local_player.item_use_position, INDEX.slot_id] != ITEM.None){
				var CycleLeftString = "[" + string(keycode_to_string(global.KeyBinds[| KEY.CycleLeft])) + "] - Left ";
				var CycleRightString = "[" + string(keycode_to_string(global.KeyBinds[| KEY.CycleRight])) + "] - Right";
				var ItemX = HUDShift + sprite_get_width(spr_Items)/2 * global.gui_scale;
				var ItemY = life_y - 75 * global.gui_scale;
			    var Id = global.Inventory[#global.local_player.item_use_position, INDEX.slot_id];        
			    draw_sprite_ext(spr_Items, Id, ItemX, ItemY, 1 * global.gui_scale, 1 * global.gui_scale, 0, c_white, 1);  
				draw_text_outlined(ItemX - sprite_get_width(spr_Items)/2 * global.gui_scale, ItemY + TextHeightSmall*2, tr_name(Id), c_white, c_black, 1);            
				draw_text_outlined(ItemX - sprite_get_width(spr_Items)/2 * global.gui_scale, ItemY + TextHeightSmall*3, CycleLeftString, c_white, c_black, 1);
				draw_text_outlined(ItemX - sprite_get_width(spr_Items)/2 * global.gui_scale + string_width(CycleLeftString), ItemY + TextHeightSmall*3, CycleRightString, c_white, c_black, 1);
			}
			
			if (!IS_NET) {
				for(var i = 0; i < global.player_stats.Lifes; i ++){
					draw_sprite_ext(spr_Icons, ICON.lifes, life_x + i*w, life_y, 1 * global.gui_scale, 1 * global.gui_scale, 0, c_white, global.gui_alpha * 2);	
				}
			}
			weapon = global.Inventory[# global.local_player.WeaponID, INDEX.slot_id];
			if(global.ItemIndex[# weapon, ITEMSTATS.Type] == "Weapon" && global.ItemIndex[# weapon, ITEMSTATS.WeaponTypeClass] != WEAPON_CLASS.KNIFE){ 
				for(var i=0;i<AmmoDrawValue;i++){
					draw_sprite_ext(spr_AmmoType, global.ItemIndex[#global.Inventory[# global.local_player.WeaponID, INDEX.slot_id], ITEMSTATS.AmmoSpriteID], MagX + (i*AmmoSpriteWidth), MagY, 2 * global.gui_scale, 2 * global.gui_scale, 0, c_white, global.gui_alpha * 2);
					Value ++;
				}
		
				if(AmmoRemain > 0){
					var AmmoRemainString = "(+" + string(AmmoRemain) + ")";
					draw_text_outlined(MagX*1.25 + ((Value-1)*AmmoSpriteWidth) - string_width(AmmoRemainString), MagY + string_height("a")/2, AmmoRemainString, c_white, c_black, 1);
				}
			}
			
			var money = tr("Money") + ": ";
			draw_text_outlined(money_x, money_y, money, c_white, c_black, 1);
			draw_text_outlined(money_x + string_width(money), money_y, string(global.player_stats.Money), MAIN_COLOR, c_black, 1);
			draw_sprite_ext(spr_Coin, 0, money_x + string_width(money_string) * .9, money_y, 2 * global.gui_scale, 2 * global.gui_scale, 0, c_white, 1);

			draw_set_color(c_black);
		
			#region Health bar
			draw_health_bar_fill(HealthX, HealthY, global.local_player.stats.Damage_health_points/global.local_player.stats.Max_health_points, global.gui_scale * 2, c_yellow, 1);
			draw_health_bar_fill(HealthX, HealthY, global.local_player.stats.Health_points/global.local_player.stats.Max_health_points, global.gui_scale * 2, c_red, 1, false);
			#endregion
			
			#region Stamina bar
			draw_health_bar_fill(StaminaX, StaminaY, global.local_player.stats.Damage_stamina_points/(IS_NET ? 100 : global.player_stats.Max_stamina), global.gui_scale * 2, c_yellow, 1);
			draw_health_bar_fill(StaminaX, StaminaY, global.local_player.stats.Stamina_points/(IS_NET ? 100 : global.player_stats.Max_stamina), global.gui_scale * 2, c_white, 1, false);
			#endregion
		
			#region Experience bar
			if (!IS_NET) draw_health_bar_fill(xp_x, xp_y, global.player_stats.Xp/global.player_stats.Max_xp, global.gui_scale * 2, c_olive, 1);
			#endregion
			
			#endregion
			
			#region Draw HUD weapon, armour and helmet
			with(global.local_player){
		
				var HotBarOffsetX = sprite_get_width(spr_Items)/2 * global.gui_scale;
				var HotBarOffsetY = sprite_get_height(spr_Items) * global.gui_scale;
				var HotBarX = display_get_gui_width() - HotBarOffsetX - oDraw.HUDShift;
				var HotBarY = display_get_gui_height();
				var HotBarTabWidth = display_get_gui_width() - (HotBarX - HotBarOffsetX*2) - oDraw.HUDShift;
		
				#region Draw HUD weapon
				var r = 54;
				var g = 54;
				var b = 54;
				Value = 0;
				for(var i=0;i<oDraw.HotBarItems;i++){
					var Id = global.Inventory[# (OtherSlot.Knife - i), INDEX.slot_id];
					if(Id != ITEM.None){
					
						#region Draw weapon
						shader_set(shd_LightGray);
						if(WeaponID == OtherSlot.Knife - i){
							shader_set_uniform_f(oDraw.BlendColor, 0.1, 0.1, 0.1, 1.0);
						}else{
							shader_set_uniform_f(oDraw.BlendColor, r/255, g/255, b/255, 1.0);	
						}
						draw_sprite_ext(
							spr_Items, Id, HotBarX, HotBarY - HotBarOffsetY - Value*HotBarOffsetY, 
							1 * global.gui_scale, 1 * global.gui_scale, 0, c_white, 1
						);		
						shader_reset();
						#endregion
					
						#region Draw no ammo weapon
						if(global.ItemIndex[# Id, ITEMSTATS.MaxAmmo] != -1){ ///Pokud item není nůž
							if(global.Inventory[# (OtherSlot.Knife - i), INDEX.slot_clip_ammo] <= 0 && global.Inventory[# (OtherSlot.Knife - i), INDEX.slot_ammo] <= 0){
								draw_sprite_ext(
									spr_broken, 0, HotBarX, HotBarY - HotBarOffsetY - Value*HotBarOffsetY, 
									1 * global.gui_scale, 1 * global.gui_scale, 0, c_white, 1
								);		
							}
						}
						#endregion
					
						Value ++;
					}
				}
				#endregion
				
				#region Draw HUD armour and helmet
				Value = 0;
				var armour_slots = 3;
				var ArmourHotBarX = HotBarX - sprite_get_width(spr_Items)/1.25*global.gui_scale;
				var ArmourHotBarY = HotBarY;
				for(var i=0;i<armour_slots;i++){
					if(global.Inventory[# (OtherSlot.Shield - i), INDEX.slot_id] != ITEM.None){
					
						#region Draw armour and helmet
						shader_set(shd_LightGray);
						shader_set_uniform_f(oDraw.BlendColor, 0.1, 0.1, 0.1, 1.0);
						draw_sprite_ext(
							spr_Items, global.Inventory[# (OtherSlot.Shield - i), INDEX.slot_id], ArmourHotBarX, ArmourHotBarY - HotBarOffsetY - Value*HotBarOffsetY, 
							1 * global.gui_scale, 1 * global.gui_scale, 0, c_white, 1
						);		
						shader_reset();
						#endregion
					
					
						#region Draw broken armour and helmet
						if(global.Inventory[# (OtherSlot.Shield - i), INDEX.slot_durability] <= 0 && global.Inventory[# (OtherSlot.Shield - i), INDEX.slot_id] != ITEM.None){
							draw_sprite_ext(
								spr_broken, 0, ArmourHotBarX, ArmourHotBarY - HotBarOffsetY - Value*HotBarOffsetY, 
								1 * global.gui_scale, 1 * global.gui_scale, 0, c_white, 1
							);	
						}
						#endregion
					
						Value ++;
					}
				}		
				#endregion
		
				draw_set_alpha(1);
		
			}	
			#endregion
		
		}
	
		#region Player
		with(oPlayer){
			// Skrytá nebo mrtvá postava nesmí prozradit polohu žádným barem ani značkou.
			if (!Visible || !visible || image_alpha <= 0 || stats.Health_points <= 0) continue;
			var xx = (x - oDraw.ViewX) * (global.GuiW / oDraw.ViewW);
			var yy = (y - oDraw.ViewY) * (global.GuiH / oDraw.ViewH);
			var show_world_bars = true;
			if(!is_local){
				var roof = collision_point(x, y, oRoof, true, false);
				if(roof != noone) show_world_bars = !roof.visible || roof.image_alpha == 0;
			}
			
			draw_set_font(set_font("Console"));
			var default_yy = yy;
			var bar_spacing = sprite_get_height(spr_HealthBar) * global.gui_scale;

            if (is_remote && global.draw_damage && show_world_bars) {
                var health_bar_x = round(xx - sprite_width / 2);
                var health_bar_y = round(yy - sprite_height / 2);
                draw_health_bar_fill(health_bar_x, health_bar_y, stats.Damage_health_points / stats.Max_health_points, global.gui_scale, c_yellow, global.gui_alpha);
                draw_health_bar_fill(health_bar_x, health_bar_y, stats.Health_points / stats.Max_health_points, global.gui_scale, c_red, global.gui_alpha, false);
                default_yy = health_bar_y - bar_spacing;
            }
			
			if(command[0] != -1 && global.draw_hud){
				var cx = (command[0] - oDraw.ViewX) * (global.GuiW / oDraw.ViewW);
				var cy = (command[1] - oDraw.ViewY) * (global.GuiH / oDraw.ViewH);
				draw_sprite_ext(spr_CommandPoint, 0, cx, cy, 0.5 * global.gui_scale, 0.5 * global.gui_scale, 0, c_white, command[2]);	
			}

			if (show_world_bars && defusing_time > 0 && (!is_local || global.draw_hud)) {
				var defuse_bar_x = xx - sprite_width / 2;
				draw_health_bar_fill(defuse_bar_x, default_yy, defusing_time / max(1, defusing_max), global.gui_scale, c_navy);
				default_yy -= bar_spacing;
			}
			
			if(show_world_bars && Reloading == true && (!is_local || global.draw_hud)){
				var reload_item_id = is_remote ? network_weapon_id : wpn_id;
				var player_reload_duration = max(1, global.ItemIndex[# reload_item_id, ITEMSTATS.ReloadSpeed]);
				var reload_progress = clamp(ReloadTime / player_reload_duration, 0, 1);
				draw_health_bar_fill(xx - sprite_width/2, default_yy, reload_progress, global.gui_scale, c_dkgray);
				default_yy -= bar_spacing;
			}

			if (show_world_bars && planting && (!is_local || global.draw_hud)) {
				var planting_bar_x = xx - sprite_width/2;
				draw_health_bar_fill(planting_bar_x, default_yy, planting_value / max(1, planting_max), global.gui_scale, c_orange);
				default_yy -= bar_spacing;
			}

			if (show_world_bars && Healing && (!is_local || global.draw_hud)) {
				var healing_duration = max(1, global.ItemIndex[# ITEM.HealingKit, ITEMSTATS.ReloadSpeed]);
				draw_health_bar_fill(xx - sprite_width/2, default_yy, HealingTime / healing_duration, global.gui_scale, c_purple);
				default_yy -= bar_spacing;
			}
			
			if(is_local && global.draw_hud){
				if(equip_timer > -1){
					draw_health_bar_fill(xx - sprite_width/2, default_yy, equip_time/equip_time_max, global.gui_scale, c_olive);
					default_yy -= bar_spacing;
				}
			
				var rank_position = ers_player_rank();
				if!(instance_exists(oInventory)){
					draw_sprite_ext(spr_ranks, rank_position, xx - sprite_get_width(spr_ranks), default_yy, 1, 1, 0, c_white, global.gui_alpha);
				}
			}
		}
		#endregion
		
	}

}
if(!instance_exists(oBuyMenu) && !instance_exists(oInventory) && !instance_exists(oWeaponAttachments) && global.draw_hud){
	
	#region Fps
	draw_set_font(set_font("Console"));
	draw_text_outlined(50, 50, "Fps: " + string(fps), c_white, c_black, 1);
	draw_text_outlined(50, 50 + TextHeightSmall, "Real fps: " + string(fps_real), c_white, c_black, 1);
	#endregion

	#region Time
	if(instance_exists(oLightRenderer)){
		draw_set_font(set_font("Console"));
		var hour_str = (oLightRenderer.CurrentHour < 10 ? "0" + string(oLightRenderer.CurrentHour) : string(oLightRenderer.CurrentHour));
		var minute_str = (oLightRenderer.CurrentMinute < 10 ? "0" + string(oLightRenderer.CurrentMinute) : string(oLightRenderer.CurrentMinute));
		draw_text_outlined(50, 50 + TextHeightSmall*2, tr("Time: ") + string(hour_str) + ":" + string(minute_str), c_white, c_black, 1);
	}
	#endregion

	#region Bomb timer
	if (global.bomb_planted) {
		draw_set_font(set_font("Console"));
		var bomb_seconds = max(0, ceil(global.bomb_timer / game_get_speed(gamespeed_fps)));
		var bomb_timer_text = tr("Bomb_planted") + ": " + string(bomb_seconds) + " s";
		var bomb_timer_x = round(global.GuiW * 0.5 - string_width(bomb_timer_text) * 0.5);
		var bomb_timer_y = round(global.GuiH * 0.2);
		draw_text_outlined(bomb_timer_x, bomb_timer_y, bomb_timer_text, c_orange, c_black, 1);
	}
	#endregion
	
	if(instance_exists(global.local_player) && RespawnMenu == false && PauseMenu == false){
	
		#region Draw ranked score_
		if(global.ranked_game == true){
			draw_set_font(set_font("Title"));
			var player_score = string(global.game_struct.Rounds_win);
			var enemy_score = string(global.game_struct.Rounds_lost);
			var separator = "/";
			var score_string_width = string_width(player_score + enemy_score + separator);
			var player_score_string_width = string_width(player_score);
			var position_y = oDraw.HUDShift*2;
			var position_x = global.GuiW/2 - score_string_width/2; 
			draw_text_outlined(position_x, position_y, player_score, MAIN_COLOR, c_black, 1);
			draw_text_outlined(position_x + player_score_string_width, position_y, separator, MENU_COLOR, c_black, 1);
			draw_text_outlined(position_x + player_score_string_width + string_width(separator), position_y, enemy_score, MENU_COLOR, c_black, 1);
			draw_set_font(set_font("Console"));
		}
		#endregion
		
		#region Draw compass
		var w = 256 * global.gui_scale; var h = 24 * global.gui_scale;
		var position_y = oDraw.HUDShift*2;
		var position_x = global.GuiW/2 - w/2; 
		draw_set_font(set_font("Title"));
		var score_h = string_height("1")*1;
		draw_set_font(set_font("Console"));
		
		draw_compass(position_x, position_y + score_h, w, h);
		
		
		#endregion
	
		#region Draw admin HUD
		if(global.draw_advanced_hud == true){
				
			var AdminHUDX = global.GuiW - HUDShift;
			var AdminHUDY = HUDShift;
		
			draw_set_font(set_font("GUI_grid"));
			//Player velocity
			var PlayerVelocity = sqrt(power(global.local_player.XSpeed, 2) + power(global.local_player.YSpeed, 2)) * 1000000 / max(delta_time, 1);
			var SpdString = tr("Velocity") + ": " + string_format(PlayerVelocity, 0, 1) + " " + tr("Units_per_second");
			draw_text_outlined(AdminHUDX - string_width(SpdString), AdminHUDY, SpdString, c_white, c_black, 1);	
		
			//Crosshair range
			var RangeString = tr("Range") + ": " + string_format(global.local_player.Range, 0, 1) + " " + tr("Units");
			draw_text_outlined(AdminHUDX - string_width(RangeString), AdminHUDY + TextHeightSmall, RangeString, c_white, c_black, 1);	
		
			//KickBack
			var KBString = tr("Kickback") + ": " + string_format(global.local_player.KickBack, 0, 1);
			draw_text_outlined(AdminHUDX - string_width(KBString), AdminHUDY + TextHeightSmall*2, KBString, c_white, c_black, 1);	
				
			//Inaccuracy
			var player_inaccuracy = inaccuracy_formula(global.Inventory[# global.local_player.WeaponID, INDEX.slot_id], global.local_player);
			var inaccuracy_string = tr("Inaccuracy") + ": " + string_format(player_inaccuracy, 0, 1) + " " + tr("Units");
			draw_text_outlined(AdminHUDX - string_width(inaccuracy_string), AdminHUDY + TextHeightSmall*3, inaccuracy_string, c_white, c_black, 1);	
		
			if(global.ranked_game == true){
				//Ep
				var player_r = IS_NET ? global.game_struct.Multi_ep : global.game_struct.Single_ep;
				var player_rd = IS_NET ? global.game_struct.Multi_rd : global.game_struct.Single_rd;
				var r_string = "R: " + string(round(convert_back(player_r)));
				var r_string_es = "R (ES): " + string_format(player_r, 0, 1);
				var rd_string = "RD: " + string_format(convert_back(player_rd, true), 0, 1);
				var rd_string_es = "RD (ES): " + string_format(player_rd, 0, 1);
				draw_text_outlined(AdminHUDX - string_width(r_string), AdminHUDY + TextHeightSmall*4, r_string, c_white, c_black, 1);	
				draw_text_outlined(AdminHUDX - string_width(r_string_es), AdminHUDY + TextHeightSmall*5, r_string_es, c_white, c_black, 1);	
				draw_text_outlined(AdminHUDX - string_width(rd_string), AdminHUDY + TextHeightSmall*6, rd_string, c_white, c_black, 1);	
				draw_text_outlined(AdminHUDX - string_width(rd_string_es), AdminHUDY + TextHeightSmall*7, rd_string_es, c_white, c_black, 1);	
		
				//Volatility
				var rating_history = IS_NET ? global.game_struct.Multi_history : global.game_struct;
				var pv = rating_history.Predictive_volatility;
				var pv_string = tr("Predictive_volatility") + ": " + string_format(pv, 0, 2);
				var gv_string = tr("Game_volatility") + ": " + string(rating_history.Game_volatility);

				draw_text_outlined(AdminHUDX - string_width(gv_string), AdminHUDY + TextHeightSmall * 8, gv_string, c_white, c_black, 1);
				draw_text_outlined(AdminHUDX - string_width(pv_string), AdminHUDY + TextHeightSmall * 9, pv_string, c_white, c_black, 1);

			
				//Enemy elos
				var enemy_ratings = IS_NET ? global.game_struct.Enemy_player_ep : global.game_struct.Enemy_ep;
				var enemy_deviations = IS_NET ? global.game_struct.Enemy_player_rd : global.game_struct.Enemy_rd;
				var enemy_elos_string = tr("Enemy") + " R: [ ";
				var enemy_elos_string_eggy_scale = tr("Enemy") + " R (ES): " + string(enemy_ratings);
				var enemy_rd_string = tr("Enemy") + " RD: [ ";
				var enemy_rd_string_es = tr("Enemy") + " RD (ES) " + string(enemy_deviations);
			
				for (var i = 0; i < array_length(enemy_ratings); i++) {
				    var converted_elo = convert_back(enemy_ratings[i]);
					var converted_rd = convert_back(enemy_deviations[i], true);
				    enemy_elos_string += string(round(converted_elo)) + (i < array_length(enemy_ratings) - 1 ? "," : "");
					enemy_rd_string += string(converted_rd) + (i < array_length(enemy_deviations) - 1 ? "," : "");
				}
				enemy_elos_string += " ]";
				enemy_rd_string += " ]";
				draw_text_outlined(AdminHUDX - string_width(enemy_elos_string), AdminHUDY + TextHeightSmall*10, enemy_elos_string, c_white, c_black, 1);	
				draw_text_outlined(AdminHUDX - string_width(enemy_elos_string_eggy_scale), AdminHUDY + TextHeightSmall*11, enemy_elos_string_eggy_scale, c_white, c_black, 1);	
				draw_text_outlined(AdminHUDX - string_width(enemy_rd_string), AdminHUDY + TextHeightSmall*12, enemy_rd_string, c_white, c_black, 1);	
				draw_text_outlined(AdminHUDX - string_width(enemy_rd_string_es), AdminHUDY + TextHeightSmall*13, enemy_rd_string_es, c_white, c_black, 1);	
			}
		
		}
		#endregion
	
	}

}

#region Slot
with(oSlot){
	var scale = min(1 * global.gui_scale, 2 * global.gui_scale);
	var xx = (x - oDraw.ViewX) * (global.GuiW / oDraw.ViewW);
	var yy = (y - oDraw.ViewY) * (global.GuiH / oDraw.ViewH);
	var Id = global.Inventory[# VarSlot, INDEX.slot_id];
	var Amount = global.Inventory[# VarSlot, INDEX.SlotAmount];
	var xx2 = (mouse_x - oDraw.ViewX) * (global.GuiW / oDraw.ViewW);
	var yy2 = (mouse_y - oDraw.ViewY) * (global.GuiH / oDraw.ViewH);
	var Ammo = global.Inventory[# VarSlot, INDEX.slot_ammo];
	var ClipAmmo = global.Inventory[# VarSlot, INDEX.slot_clip_ammo];
	var Durability = global.Inventory[# VarSlot, INDEX.slot_durability];
	var MouseID = global.MouseSlot[# 0, INDEX.slot_id];
	var MouseAmount = global.MouseSlot[# 0, INDEX.SlotAmount];
	var slot_alpha = global.gui_alpha*2.75;

	draw_sprite_ext(sprite_index, image_index, xx, yy, scale, scale, 0, image_blend, slot_alpha);
	if (Id != ITEM.None){ 
		var c_x = xx + sprite_get_width(spr_Slot) * 0.5 * scale;
		var c_y = yy + sprite_get_height(spr_Slot) * 0.5 * scale;
		draw_sprite_ext(spr_Items, Id, c_x, c_y, scale, scale, 0, c_white, slot_alpha);
		var sockets = global.ItemIndex[# Id, ITEMSTATS.attach_sockets];
		var slot_keys = [
			"scope",
			"barrel",
			"grip",
			"suppressor"
		];
		var inv_slots = [
			INDEX.slot_scope,
			INDEX.slot_barrel,
			INDEX.slot_grip,
			INDEX.slot_suppressor
		];

		for(var i = 0; i < (ATTACHMENTS.suppressor + 1); i++){
			var att = global.Inventory[# VarSlot, inv_slots[i]];
			if(att != ITEM.None && sockets[$ slot_keys[i]] != undefined){
			    var off = sockets[$ slot_keys[i]];
			    draw_sprite_ext(spr_Items, att, c_x + off[0] * scale, c_y + off[1] * scale, scale * 0.5, scale * 0.5, 0, c_white, slot_alpha);
			}
		}

		draw_set_alpha(slot_alpha);
		if(VarSlot < OtherSlot.Primary && (global.ItemIndex[# Id, ITEMSTATS.Type] == "Item" || global.ItemIndex[# Id, ITEMSTATS.Type] == "Grenade" || global.ItemIndex[# Id, ITEMSTATS.Type] == "Landmine")){
			draw_text_outlined(xx + sprite_get_width(spr_Slot)/1.5*scale - string_width(Amount), yy + sprite_get_height(spr_Slot)/1.5*scale, Amount, c_white, c_black, 1);
		}
		draw_set_alpha(1);
		
	}
	
	if(instance_exists(global.local_player)){
		if(VarSlot == global.local_player.WeaponID || global.local_player.item_use_position == VarSlot){
			draw_sprite_ext(sprite_index, 1, xx, yy, scale, scale, 0, image_blend, slot_alpha);
		}
	}
	
	if (global.MouseSlot[# 0, INDEX.slot_id] != ITEM.None){
	    draw_sprite_ext(spr_Items, global.MouseSlot[# 0, INDEX.slot_id], xx2, yy2, scale, scale, 0, c_white, slot_alpha);
	} 
	
	
	if(mouse_to_gui(xx, yy, xx + sprite_get_width(spr_Slot)*scale, yy + sprite_get_height(spr_Slot)*scale)){
		image_blend = MAIN_COLOR;
		
		if(input_check(mb_right, true) && keyboard_check(vk_control)){
			if(VarSlot < OtherSlot.Primary && Id != ITEM.None && global.ItemIndex[# Id, ITEMSTATS.Type] != "Item" && global.ItemIndex[# Id, ITEMSTATS.Type] != "Grenade"
			&& global.ItemIndex[# Id, ITEMSTATS.Type] != "Bomb"){
	
				#region Primary equip
				var primary_slot_id = global.Inventory[# OtherSlot.Primary, INDEX.slot_id];
				if (primary_slot_id != ITEM.None && (Id == ITEM.None || global.ItemIndex[# Id, ITEMSTATS.WeaponType] == WEAPON_TYPE.PRIMARY)) {
					item_swap("varslot", OtherSlot.Primary);
					primary_slot_id = ITEM.None;
					with(global.local_player){ weapon_network_propagate(); }
				} else if (global.ItemIndex[# Id, ITEMSTATS.WeaponType] == WEAPON_TYPE.PRIMARY) {
					item_swap("varslot", OtherSlot.Primary);
					with(global.local_player){ weapon_network_propagate(); }
				}
				#endregion
				
				#region Secondary equip
				var secondary_slot_id = global.Inventory[# OtherSlot.Secondary, INDEX.slot_id];
				if (secondary_slot_id != ITEM.None && (Id == ITEM.None || global.ItemIndex[# Id, ITEMSTATS.WeaponType] == WEAPON_TYPE.SECONDARY)) {
					item_swap("varslot", OtherSlot.Secondary);
					secondary_slot_id = ITEM.None;
					with(global.local_player){ weapon_network_propagate(); }
				} else if (global.ItemIndex[# Id, ITEMSTATS.WeaponType] == WEAPON_TYPE.SECONDARY) {
					item_swap("varslot", OtherSlot.Secondary);
					with(global.local_player){ weapon_network_propagate(); }
				}
				#endregion
				
				#region Knife equip
				var knife_slot_id = global.Inventory[# OtherSlot.Knife, INDEX.slot_id];
				if (knife_slot_id != ITEM.None && (Id == ITEM.None || global.ItemIndex[# Id, ITEMSTATS.WeaponType] == WEAPON_TYPE.TERTIARY)) {
					item_swap("varslot", OtherSlot.Knife);
					knife_slot_id = ITEM.None;
					with(global.local_player){ weapon_network_propagate(); }
				} else if (global.ItemIndex[# Id, ITEMSTATS.WeaponType] == WEAPON_TYPE.TERTIARY) {
					item_swap("varslot", OtherSlot.Knife);
					with(global.local_player){ weapon_network_propagate(); }
				}
				#endregion
				
				#region Armour equip and dequip
				var armour_slot_id = global.Inventory[# OtherSlot.Armour, INDEX.slot_id];
				if (armour_slot_id != ITEM.None && (Id == ITEM.None || global.ItemIndex[# Id, ITEMSTATS.Type] == "Armour")) {
					item_swap("varslot", OtherSlot.Armour);
					armour_slot_id = ITEM.None;
					with(global.local_player){ equip_network_propagate(); }
				} else if (global.ItemIndex[# Id, ITEMSTATS.Type] == "Armour") {
					item_swap("varslot", OtherSlot.Armour);
					with(global.local_player){ equip_network_propagate(); }
				}
				#endregion
				
				#region Helmet equip and dequip
				var helmet_slot_id = global.Inventory[# OtherSlot.Helmet, INDEX.slot_id];
				if (helmet_slot_id != ITEM.None && (Id == ITEM.None || global.ItemIndex[# Id, ITEMSTATS.Type] == "Helmet")) {
					item_swap("varslot", OtherSlot.Helmet);
					helmet_slot_id = ITEM.None;
					with(global.local_player){ equip_network_propagate(); }
				} else if (global.ItemIndex[# Id, ITEMSTATS.Type] == "Helmet") {
					item_swap("varslot", OtherSlot.Helmet);
					with(global.local_player){ equip_network_propagate(); }
				}
				#endregion
				
				#region Shield equip
				var shield_slot_id = global.Inventory[# OtherSlot.Shield, INDEX.slot_id];
				if (shield_slot_id != ITEM.None && (Id == ITEM.None || global.ItemIndex[# Id, ITEMSTATS.Type] == "Shield")) {
					item_swap("varslot", OtherSlot.Shield);
					shield_slot_id = ITEM.None;
					with(global.local_player){ equip_network_propagate(); }
				} else if (global.ItemIndex[# Id, ITEMSTATS.Type] == "Shield") {
					item_swap("varslot", OtherSlot.Shield);
					with(global.local_player){ equip_network_propagate(); }
				}
				#endregion
				
			}
		}
		
		if(input_check(mb_left, true) && MouseID == ITEM.None && !keyboard_check(vk_control)){
			item_description_destroy();
			if(oDraw.DrawInfo == true){
				oDraw.DrawInfo = false;
			}
			with(oSlot){
				DrawItemInfo = false;
			}
			if(VarSlot < HOTBAR_SIZE){
				global.local_player.item_use_position = VarSlot;
			}
			DrawItemInfo = true;	
		}
		
		if(input_check(mb_right, true) && !keyboard_check(vk_control)){
			item_description_destroy();
			if(oDraw.DrawInfo == true){
				oDraw.DrawInfo = false;
			}
			with(oSlot){
				DrawItemInfo = false;
			}

			if(VarSlot <= INVENTORY_SIZE){
	
				
				#region Usable slots item switching
				var type = global.ItemIndex[#Id, ITEMSTATS.Type];
				var mouse_type = global.ItemIndex[# MouseID, ITEMSTATS.Type];
				if (Id == 0 || MouseID == 0 || Id != MouseID || (Id == MouseID && type == "Armour" || type  == "Helmet" || type == "Shield" || type == "Weapon")){
					
					if(!(type == "Armour" || type == "Helmet" || type == "Shield" || type == "Weapon") && 
					!(mouse_type == "Armour" || mouse_type == "Helmet" || mouse_type == "Shield" || mouse_type == "Weapon")){
						item_swap("mouse", VarSlot);
					}else if(VarSlot >= HOTBAR_SIZE){
						item_swap("mouse", VarSlot);
					}
				}else if (Id == MouseID){
					global.Inventory[# VarSlot, 1] += global.MouseSlot[# 0, INDEX.SlotAmount];
					global.MouseSlot[# 0, INDEX.slot_id] = ITEM.None;
					global.MouseSlot[# 0, INDEX.SlotAmount] = 0;
				}
				#endregion
			
			}else if(VarSlot == OtherSlot.Primary){
			
				#region Primary equip and dequip
				if (Id != ITEM.None && (MouseID == ITEM.None || (global.ItemIndex[#MouseID, ITEMSTATS.WeaponType] == WEAPON_TYPE.PRIMARY && !is_caliber_box_item(MouseID)))) {
				    item_swap("mouse", VarSlot);
				    Id = ITEM.None;
				} else if (global.ItemIndex[#MouseID, ITEMSTATS.WeaponType] == WEAPON_TYPE.PRIMARY) {
				    item_swap("mouse", VarSlot);
				}
				
				if(global.ItemIndex[# MouseID, ITEMSTATS.MaxAmmo] > 0){
					if(global.ItemIndex[# Id, ITEMSTATS.caliber_type] == global.ItemIndex[# MouseID, ITEMSTATS.caliber_type]){
						var amt = global.ItemIndex[# MouseID, ITEMSTATS.MaxAmmo];
						global.Inventory[# VarSlot, INDEX.slot_clip_ammo] += amt;
						if (!IS_NET) {
							damage_indicator("+" + string(amt), mouse_x, mouse_y, c_white, spr_Icons, ICON.ammo);
						} else if (oNetworkManager.is_server) {
							server_process_item_action(global.local_player.network_id, MouseID, global.Inventory[# VarSlot, INDEX.slot_clip_ammo], VarSlot);
						} else if (oNetworkManager.is_connected) {
							send_item_action_complete_client(MouseID, global.Inventory[# VarSlot, INDEX.slot_clip_ammo], VarSlot);
						}
						
				        ItemAmountSubstract(0, 1, true);
					}
				}
				
				#endregion
				
			}else if(VarSlot == OtherSlot.Secondary){
				
				#region Secondary equip and dequip
				if (Id != ITEM.None && (MouseID == ITEM.None || (global.ItemIndex[#MouseID, ITEMSTATS.WeaponType] == WEAPON_TYPE.SECONDARY && !is_caliber_box_item(MouseID)))) {
				    item_swap("mouse", VarSlot);
				    Id = ITEM.None;
				} else if (global.ItemIndex[#MouseID, ITEMSTATS.WeaponType] == WEAPON_TYPE.SECONDARY) {
				    item_swap("mouse", VarSlot);
				}
				
				if(global.ItemIndex[# MouseID, ITEMSTATS.MaxAmmo] > 0){
					if(global.ItemIndex[# Id, ITEMSTATS.caliber_type] == global.ItemIndex[# MouseID, ITEMSTATS.caliber_type]){
						var amt = global.ItemIndex[# MouseID, ITEMSTATS.MaxAmmo];
						global.Inventory[# VarSlot, INDEX.slot_clip_ammo] += amt;
						if (!IS_NET) {
							damage_indicator("+" + string(amt), mouse_x, mouse_y, c_white, spr_Icons, ICON.ammo);
						} else if (oNetworkManager.is_server) {
							server_process_item_action(global.local_player.network_id, MouseID, global.Inventory[# VarSlot, INDEX.slot_clip_ammo], VarSlot);
						} else if (oNetworkManager.is_connected) {
							send_item_action_complete_client(MouseID, global.Inventory[# VarSlot, INDEX.slot_clip_ammo], VarSlot);
						}
						
				        ItemAmountSubstract(0, 1, true);
					}
				}
				#endregion
				
			}else if(VarSlot == OtherSlot.Knife){
				
				#region Knife equip and dequip
				if (Id != ITEM.None && (MouseID == ITEM.None || global.ItemIndex[#MouseID, ITEMSTATS.WeaponType] == WEAPON_TYPE.TERTIARY)) {
				    item_swap("mouse", VarSlot);
				    Id = ITEM.None;
				} else if (global.ItemIndex[#MouseID, ITEMSTATS.WeaponType] == WEAPON_TYPE.TERTIARY) {
				    item_swap("mouse", VarSlot);
				}
				#endregion
				
			}else if(VarSlot == OtherSlot.Helmet){
				
				#region Helmet equip and dequip
				if (Id != ITEM.None && (MouseID == ITEM.None || global.ItemIndex[#MouseID, ITEMSTATS.Type] == "Helmet")) {
				    item_swap("mouse", VarSlot);
				    Id = ITEM.None;
				} else if (global.ItemIndex[#MouseID, ITEMSTATS.Type] == "Helmet") {
				    item_swap("mouse", VarSlot);
				}
				#endregion
				
			}else if(VarSlot == OtherSlot.Armour){
				
				#region Armour equip and dequip
				if (Id != ITEM.None && (MouseID == ITEM.None || global.ItemIndex[#MouseID, ITEMSTATS.Type] == "Armour")) {
				    item_swap("mouse", VarSlot);
				    Id = ITEM.None;
				} else if (global.ItemIndex[#MouseID, ITEMSTATS.Type] == "Armour") {
				    item_swap("mouse", VarSlot);
				}
				#endregion
				
			}else if(VarSlot == OtherSlot.Shield){
				
				#region Shield equip and dequip
				if (Id != ITEM.None && (MouseID == ITEM.None || global.ItemIndex[#MouseID, ITEMSTATS.Type] == "Shield")) {
				    item_swap("mouse", VarSlot);
				    Id = ITEM.None;
				} else if (global.ItemIndex[#MouseID, ITEMSTATS.Type] == "Shield") {
				    item_swap("mouse", VarSlot);
				}
				#endregion
				
			}		
		}
	}else{
		image_blend = c_white;
	}
}

#endregion
#region Flashed
if(RespawnMenu == false && !spectating){
	if(instance_exists(global.local_player)){	
		if(global.local_player.Flashed == true){
			draw_set_alpha(global.local_player.FlashedAlpha);
			draw_set_color(c_white);
			draw_rectangle(0, 0, display_get_gui_width(), display_get_gui_height(), false);
			draw_set_alpha(1);
		}
	}
}

#region Server response warning
if (IS_NET && !oNetworkManager.is_server) {
	var server_silence_time = current_time - oNetworkManager.last_server_packet_time;
	var host_not_responding = oNetworkManager.server_disconnect_handled
		|| (oNetworkManager.is_connected
		&& server_silence_time >= oNetworkManager.server_response_warning_threshold);
	if (host_not_responding) {
		draw_set_font(set_font("Title"));
		var server_warning = tr("Host_not_responding");
		var server_warning_x = round(global.GuiW * 0.5 - string_width(server_warning) * 0.5);
		var server_warning_y = round(global.GuiH * 0.5);
		draw_text_outlined(server_warning_x, server_warning_y, server_warning, c_red, c_black, 1);
	}
}
#endregion
#endregion

if (spectating) {
	draw_set_alpha(0.05);
	draw_set_color(c_gray);
	draw_rectangle(0, 0, display_get_gui_width(), display_get_gui_height(), false);
	draw_set_alpha(1);
	draw_set_color(c_white);
}

// Debug FOV kreslime v GUI jako dve hranicni poloprimky. Jejich konec neni hranici videni.
if (global.draw_fov && instance_exists(global.local_player)) {
	var fov_observer = global.local_player;
	if (spectating && instance_exists(spectate_target)) fov_observer = spectate_target;
	var v_w = camera_get_view_width(CAM);
	var v_h = camera_get_view_height(CAM);
	var v_a = camera_get_view_angle(CAM);
	var view_center_x = camera_get_view_x(CAM) + v_w * .5;
	var view_center_y = camera_get_view_y(CAM) + v_h * .5;
	var offset_x = fov_observer.x - view_center_x;
	var offset_y = fov_observer.y - view_center_y;
	var scale_x = global.GuiW / v_w;
	var scale_y = global.GuiH / v_h;
	var origin_x = global.GuiW * .5 + (offset_x * dcos(v_a) - offset_y * dsin(v_a)) * scale_x;
	var origin_y = global.GuiH * .5 + (offset_x * dsin(v_a) + offset_y * dcos(v_a)) * scale_y;
	var ray_length = point_distance(0, 0, v_w, v_h) + point_distance(0, 0, offset_x, offset_y);
	var previous_color = draw_get_color();
	var previous_alpha = draw_get_alpha();
	draw_set_color(c_aqua);
	draw_set_alpha(1);
	if (global.fov >= 180) draw_rectangle(0, 0, global.GuiW, global.GuiH, true);
	else {
		var left_angle = fov_observer.RotationAngle - global.fov - v_a;
		var right_angle = fov_observer.RotationAngle + global.fov - v_a;
		draw_line(origin_x, origin_y, origin_x + lengthdir_x(ray_length, left_angle) * scale_x, origin_y + lengthdir_y(ray_length, left_angle) * scale_y);
		draw_line(origin_x, origin_y, origin_x + lengthdir_x(ray_length, right_angle) * scale_x, origin_y + lengthdir_y(ray_length, right_angle) * scale_y);
	}
	draw_set_alpha(previous_alpha);
	draw_set_color(previous_color);
}

