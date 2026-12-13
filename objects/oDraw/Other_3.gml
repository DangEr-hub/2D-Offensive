shutdown_trace("oDraw Game End begin");
/// @description Insert description here
// You can write your code in this editor
if(player_has_machine_gun()){
	for(var i = INDEX.slot_scope; i <= INDEX.slot_suppressor; i++){
		global.Inventory[# OtherSlot.Primary, i] = ITEM.None;
	}
	global.Inventory[# OtherSlot.Primary, INDEX.slot_id] = ITEM.None;
	global.Inventory[# OtherSlot.Primary, INDEX.slot_ammo] = ITEM.None;
	global.Inventory[# OtherSlot.Primary, INDEX.slot_clip_ammo] = ITEM.None;
}
for(var i=0;i<ds_grid_width(global.ItemIndex);i++){
	var shooting_modes = global.ItemIndex[#i, ITEMSTATS.ShootingMode];
	if(shooting_modes != 0 && ds_exists(shooting_modes, ds_type_list)){
		ds_list_destroy(shooting_modes);
	}
	// Globální seznam se uvolní jen jednou, i kdyby existovalo více oDraw.
	global.ItemIndex[#i, ITEMSTATS.ShootingMode] = 0;
}

shutdown_trace("oDraw Game End finished");
