/// @description Create objects
if(is_local == true){
	instance_activate_object(oCamera);
	if (!instance_exists(oCamera)) instance_create_depth(x, y, 0, oCamera);
	// Az ted existuje lokalni hrac i kamera nove mistnosti.
	with (oCamera) event_perform(ev_other, ev_room_start);

	if (!instance_exists(oGameController)) {
		instance_create_layer(x, y, "OtherO", oGameController);
	}

	if(global.DrawParticles == true){
		if (!instance_exists(oParticleSurface)) instance_create_layer(x, y, "ItemsO", oParticleSurface);
		if (!instance_exists(oParticleSystem)) instance_create_layer(x, y, "OtherO", oParticleSystem);
	}
	instance_create_layer(x, y, "OtherO", oDraw);
	instance_create_layer(x, y, "OtherO", oConsole);
	instance_create_layer(x, y, "OtherO", oCrosshair);
	Knife = instance_create_depth(x + 40, y - 5, depth - 1, oKnife);
	Knife.stats.Object = id;
	Knife.stats.Object_index = object_index; 
	Knife.stats.Owner_id = network_id;
	Knife.stats.Owner_name = stats.Name;
}










