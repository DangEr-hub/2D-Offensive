update_interest();

// Keep the hostage and its hitboxes active while following a player off camera.
if (interest_hostage != noone) {
	instance_activate_object(interest_hostage);
	if (instance_exists(interest_hostage)) {
		instance_activate_object(interest_hostage.Legs);
		instance_activate_object(interest_hostage.HeadHB);
		instance_activate_object(interest_hostage.BodyHB);
		instance_activate_object(interest_hostage.ArmHB);
	}
}
