/// @description Post-create event
if (network_visual_only) exit;
if (stats.Team == TEAM.NONE) {
	alarm[0] = 1;
	exit;
}
has_defuse_kit = stats.Team == TEAM.POLICE && percent_chance(25);
sprite_index = get_player_team_sprite(stats.Team, IS_NET ? network_id : -1);
equipment_level = EQUIPMENT_LEVEL.FIRST;
if(!IS_NET && global.ranked_game == false){
	ShieldID = choose(ITEM.None, ITEM.kevlar_shield);
	ArmourID = choose(ITEM.None, ITEM.KevlarVest);
	HelmetID = choose(ITEM.None, ITEM.KevlarHelm);
}else{
	var streak_team = stats.Team;
	if (!IS_NET && instance_exists(global.local_player) && global.local_player.stats.Team != TEAM.NONE) {
		streak_team = global.local_player.stats.Team;
	}
	var streak_team_index = streak_team - TEAM.POLICE;
	var lost_rounds = global.game_struct.Loss_streak[streak_team_index];
	var won_rounds = global.game_struct.Win_streak[streak_team_index];
	// V MP plati kolo serveru, nezavisle na predchozi SP hre hosta.
	var first_round = global.game_struct.Current_round == 1;
	if (IS_NET) first_round = oNetworkManager.team_round_wins[TEAM.POLICE] + oNetworkManager.team_round_wins[TEAM.TERRORIST] == 0;
	if(first_round){
		LandMines = [0, 0, 0];
		Grenades = array_create(4, irandom(1)); //HEGrenades, FlashGrenades, smokes, molotoves
		// First round equipment
		equipment_level = EQUIPMENT_LEVEL.FIRST;
		ArmourID = percent_chance(75) ? ITEM.None : ITEM.KevlarVest;
		HelmetID = ITEM.None;
		ShieldID = ITEM.None;
	}else{
		if(lost_rounds == 2 || won_rounds >= 3){
			equipment_level = !IS_NET && stats.Team == global.local_player.stats.Team ? EQUIPMENT_LEVEL.LOW : EQUIPMENT_LEVEL.HIGH;
			ArmourID = ITEM.KevlarVest;
			HelmetID = ITEM.KevlarHelm;
			ShieldID = ITEM.kevlar_shield;
		}else if(lost_rounds >= 4 || won_rounds == 1){
			equipment_level = !IS_NET && stats.Team == global.local_player.stats.Team ? EQUIPMENT_LEVEL.HIGH : EQUIPMENT_LEVEL.LOW;
			ArmourID = percent_chance(75) ? ITEM.KevlarVest : ITEM.None;
			HelmetID = percent_chance(75) ? ITEM.KevlarHelm : ITEM.None;
			ShieldID = percent_chance(50) ? ITEM.kevlar_shield : ITEM.None;
		}else{
			// Equipment if player lost one last round or won last two rounds (2nd best equipment)
			equipment_level = EQUIPMENT_LEVEL.MED;
			ArmourID = ITEM.KevlarVest;
			HelmetID = ITEM.KevlarHelm;
			ShieldID = choose(ITEM.None, ITEM.kevlar_shield);
		}
	}
	if (equipment_level == EQUIPMENT_LEVEL.FIRST && percent_chance(75)) {
	    WeaponID[0] = ITEM.None;
	} else {
	    WeaponID[0] = choose_weighted_weapon(
	        equipment_level,
	        WEAPON_TYPE.PRIMARY
	    );
	}

	WeaponID[1] = choose_weighted_weapon(
	    equipment_level,
	    WEAPON_TYPE.SECONDARY
	);
}


if(equipment_level != EQUIPMENT_LEVEL.FIRST){
	if(predefined_primary != ITEM.None){
		WeaponID[0] = predefined_primary;
	}

	if(predefined_secondary != ITEM.None){
		WeaponID[1] = predefined_secondary;
	}
}


//ShieldID = ITEM.None;

#region Attachments
for(var weapon_slot = 0; weapon_slot < 2; weapon_slot++){
	attachments[weapon_slot] = array_create(ATTACHMENTS.total, ITEM.None);
	var preattached = global.ItemIndex[# WeaponID[weapon_slot], ITEMSTATS.preattached];
	if(is_struct(preattached)){
		weapon_attachment_equip(preattached[$ "scope"] ?? ITEM.None, ATTACHMENTS.scope, id, weapon_slot);
		weapon_attachment_equip(preattached[$ "barrel"] ?? ITEM.None, ATTACHMENTS.barrel, id, weapon_slot);
		weapon_attachment_equip(preattached[$ "grip"] ?? ITEM.None, ATTACHMENTS.grip, id, weapon_slot);
		weapon_attachment_equip(preattached[$ "suppressor"] ?? ITEM.None, ATTACHMENTS.suppressor, id, weapon_slot);
	}
}

if(percent_chance(10 * rank_boost)){
	weapon_attachment_equip(ITEM.suppressor, ATTACHMENTS.suppressor, id, choose(0, 1));
}

if(percent_chance(10 * rank_boost)){
	var barrel_item = choose(ITEM.adaptive_chambering, ITEM.range_finder, ITEM.laser);
	weapon_attachment_equip(barrel_item, ATTACHMENTS.barrel, id, choose(0, 1));
}

if(percent_chance(10 * rank_boost)){
	var grip_item = choose(ITEM.vertical_grip, ITEM.horizontal_grip, ITEM.bipod);
	weapon_attachment_equip(grip_item, ATTACHMENTS.grip, id, choose(0, 1));
}

if(percent_chance(10 * rank_boost)){
	var scope_item = choose(ITEM.red_dot_scope, ITEM.two_scope);
	weapon_attachment_equip(scope_item, ATTACHMENTS.scope, id, 0);
}
#endregion

var equipment_cost = global.ItemIndex[# WeaponID[0], ITEMSTATS.Cost]
	+ global.ItemIndex[# WeaponID[1], ITEMSTATS.Cost]
	+ global.ItemIndex[# ArmourID, ITEMSTATS.Cost]
	+ global.ItemIndex[# HelmetID, ITEMSTATS.Cost];
stats.Money = max(0, stats.Money - equipment_cost);

Ammo[0] = global.ItemIndex[#WeaponID[0], ITEMSTATS.MaxAmmo];
ClipAmmo[0] = global.ItemIndex[#WeaponID[0], ITEMSTATS.ClipAmmo];
MaxAmmo[0] = global.ItemIndex[#WeaponID[0], ITEMSTATS.MaxAmmo];
Ammo[1] = global.ItemIndex[#WeaponID[1], ITEMSTATS.MaxAmmo];
ClipAmmo[1] = global.ItemIndex[#WeaponID[1], ITEMSTATS.ClipAmmo];
MaxAmmo[1] = global.ItemIndex[#WeaponID[1], ITEMSTATS.MaxAmmo];
ArmourDurability = [global.ItemIndex[#ArmourID, ITEMSTATS.BaseDurability], global.ItemIndex[#HelmetID, ITEMSTATS.BaseDurability], global.ItemIndex[# ShieldID, ITEMSTATS.BaseDurability]];	
if (IS_NET && !variable_struct_exists(stats, "network_spawn")) {
	stats.network_spawn = {pos_x: x, pos_y: y, draw_depth: depth, primary: predefined_primary, secondary: predefined_secondary};
}
// SP tabulka musi znat i dodatecne boty (klavesa O, kamera, creation code).
// Puvodni boti uz svuj stats struct v databazi maji.
if (!IS_NET) stats.scoreboard_present = true;
if (!IS_NET && !array_contains(global.BotMatchStats, stats)) {
	array_push(global.BotMatchStats, stats);
}
network_ready = true;
if (IS_NET) {
	network_spawn_sequence = oNetworkManager.send_sequence++;
	ds_map_set(oNetworkManager.bot_registry, network_id, id);
	server_update_bot_ratings();
}












