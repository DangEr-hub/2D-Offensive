// Opozdeny alarm po zavreni menu uz nesmi zmrazit svet.
if (!PauseMenu && !RespawnMenu && !GameEndMenu) exit;

if(!IS_NET && !instance_exists(oSpectateControl)){
	// Snímek pauzy držíme na surface bez vytváření dynamického spritu.
	if (BackGround >= 0 && surface_exists(BackGround)) surface_free(BackGround);
	BackGround = -2;
	if (surface_exists(application_surface)) {
		var capture_width = surface_get_width(application_surface);
		var capture_height = surface_get_height(application_surface);
		var capture_surface = surface_create(capture_width, capture_height);
		if (surface_exists(capture_surface)) {
			surface_copy(capture_surface, 0, 0, application_surface);
			BackGround = capture_surface;
		}
	}
	with(oBot) cs_last_step_time = -1;
	var player_parts = [];
	with (global.local_player) player_parts = get_player_parts();
	instance_deactivate_all(true);
	instance_activate_object(oParticleSystem);
	instance_activate_object(oCamera);
	instance_activate_object(oGameEndMenu);
	instance_activate_object(oGameController);
	instance_activate_object(objUIImage);
	instance_activate_object(oRoundEndMenu);
	instance_activate_object(oWeapon);
	instance_activate_object(objUIGrid);
instance_activate_object(oDamageTable);
instance_activate_object(oStatisticsTable);
instance_activate_object(objUILabel);
	instance_activate_object(objUISliderHandle);
	instance_activate_object(objUISlider);
	instance_activate_object(objUIButton);
	instance_activate_object(objUIWindowCaption);
	instance_activate_object(objZUIMain);
	instance_activate_object(objUIBlack);
	instance_activate_object(oPause);
	instance_activate_object(oChooseTeam);
	instance_activate_object(oInterestPoint);
	instance_activate_object(oSpectateControl);
	instance_activate_object(oConsole);
	activate_player_parts(player_parts);
	instance_activate_object(oPlayer);
}else{
	if (BackGround >= 0 && surface_exists(BackGround)) surface_free(BackGround);
	BackGround = -2;
}
if (!IS_NET && instance_exists(oParticleSystem)) part_particles_clear(global.ParticleSystem);
