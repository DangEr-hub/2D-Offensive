function is_inventory_full(Item = ITEM.None){
	var Slot = 0;
	while(Slot < INVENTORY_SIZE){
		if(global.Inventory[# Slot, INDEX.slot_id] == ITEM.None || 
		(global.Inventory[# Slot, INDEX.slot_id] == Item && (global.ItemIndex[# global.Inventory[# Slot, INDEX.slot_id], ITEMSTATS.Type] == "Item" ||
		global.ItemIndex[# global.Inventory[# Slot, INDEX.slot_id], ITEMSTATS.Type] == "Grenade" || global.ItemIndex[# global.Inventory[# Slot, INDEX.slot_id], ITEMSTATS.Type] == "Landmine"))){
			return false;
		}
		Slot ++;
	}

	return true;
}

function gain_item(ID, Amount, ItemAmmo, ItemClipAmmo, ItemDurability, ItemScope, ItemBarrel, ItemGrip, Itemsuppressor, Destroy = true) {
	if (Destroy && object_index == oItems && ID == ITEM.Bomb
	&& global.local_player.stats.Team != TEAM.TERRORIST) return false;

	if (Destroy && object_index == oItems && IS_NET) return request_item_pickup(id);

	if (item_loadout_full(ID, Amount)) return false;
	var hotbar_n = HOTBAR_SIZE;
	var type = global.ItemIndex[#ID, ITEMSTATS.Type];
	var is_stackable = !(type == "Armour" || type == "Helmet" || type == "Weapon" || type == "Shield");
	var PickedUp = false;
	
	play_sound(global.local_player.x, global.local_player.y, snd_ItemPickup, global.local_player);

	// --- SEKCE 1: HLEDÁNÍ STEJNÉHO ID ---
	if(is_stackable) {
		// Nejdříve zkusíme přičíst item k existujícímu stacku kdekoli (včetně hotbaru)
		for(var i = 0; i < INVENTORY_SIZE; i++) {
			if(global.Inventory[# i, INDEX.slot_id] == ID) {
				global.Inventory[# i, INDEX.SlotAmount] += Amount;
				PickedUp = true;
				break;
			}
		}
	}

	// --- SEKCE 2: VOLNÉ MÍSTO (Pro zbraně nebo nové itemy) ---
	if(!PickedUp) {
		// Nejdříve hledáme volné místo v batohu.
		for(var i = hotbar_n; i < INVENTORY_SIZE; i++) {
			if(global.Inventory[# i, INDEX.slot_id] == ITEM.None) {
				insert_item_to_slot(i, ID, Amount, ItemAmmo, ItemClipAmmo, ItemDurability, ItemScope, ItemBarrel, ItemGrip, Itemsuppressor, type);
				PickedUp = true;
				break;
			}
		}
		
		// Pokud je batoh plný, použijeme volný slot v hotbaru.
		if(!PickedUp) {
			for(var i = 0; i < hotbar_n; i++) {
				if(global.Inventory[# i, INDEX.slot_id] == ITEM.None) {
					insert_item_to_slot(i, ID, Amount, ItemAmmo, ItemClipAmmo, ItemDurability, ItemScope, ItemBarrel, ItemGrip, Itemsuppressor, type);
					PickedUp = true;
					break;
				}
			}
		}
	}

	// --- FINÁLNÍ ZNIČENÍ PICKUPU ---
	if(PickedUp) {
		if (IS_NET) oNetworkManager.weapon_sync = true; // Posle i zmenu nesene vybavy.
		if(Destroy) { destroy_pickup_instance(id); }
		return true;
	}

	return false;
}

// Pomocná funkce
function insert_item_to_slot(_slot, _ID, _Amount, _Ammo, _Clip, _Dur, _Scope, _Barr, _Grip, _Supp, _type) {
	global.Inventory[# _slot, INDEX.slot_id] = _ID;
	global.Inventory[# _slot, INDEX.SlotAmount] = _Amount;
	global.Inventory[# _slot, INDEX.slot_durability] = _Dur;
	
	if(_type == "Weapon") {
		global.Inventory[# _slot, INDEX.slot_ammo] = _Ammo;
		global.Inventory[# _slot, INDEX.slot_clip_ammo] = _Clip;
		global.Inventory[# _slot, INDEX.slot_scope] = _Scope;
		global.Inventory[# _slot, INDEX.slot_barrel] = _Barr;
		global.Inventory[# _slot, INDEX.slot_grip] = _Grip;
		global.Inventory[# _slot, INDEX.slot_suppressor] = _Supp;
	}
}

function inventory_create() {
	var SlotRowSize = 7;
	var SlotColumnSize = 3;
	
	var slot_width = sprite_get_width(spr_Slot)/2*global.gui_scale;
	var slot_height = sprite_get_height(spr_Slot)/2*global.gui_scale;
	var start_x = camera_get_view_x(CAM) + camera_get_view_width(CAM)/2 - (SlotRowSize*slot_width/2);
	var start_y = camera_get_view_y(CAM) + camera_get_view_height(CAM)/1.3 - (SlotColumnSize*slot_height/2);
	
	for(var i=0;i<SlotRowSize;i++){
		var Instance = instance_create_layer(start_x + i*slot_width, start_y, "OtherO", oSlot);
		Instance.VarSlot = i;
		if(i == 0){
			global.InventoryLeftTopCorner = [Instance.x, Instance.y];
		}
		
		if(i < HOTBAR_SIZE){
			Instance.image_index = 8;	
		}
	}
	
	for(var i=0;i<SlotRowSize;i++){
		var Instance = instance_create_layer(start_x + i*slot_width, start_y + slot_height, "OtherO", oSlot);
		Instance.VarSlot = i + SlotRowSize;
	}
	
	for(var i=0;i<SlotRowSize;i++){
		var Instance = instance_create_layer(start_x + i*slot_width, start_y + slot_height*2, "OtherO", oSlot);
		Instance.VarSlot = i + SlotRowSize*2;
		if(i == SlotRowSize - 1){
			global.InventoryRightBottomCorner = [Instance.x + slot_width, Instance.y + slot_height];
		}
	}
	
	var equipment_slot_size = OtherSlot.Total - INVENTORY_SIZE - 1;
	for(var i = 0;i<equipment_slot_size;i++){
		var Instance = instance_create_layer(start_x + i*slot_width + ((SlotRowSize-equipment_slot_size)*slot_width/2), start_y - slot_height*1.25, "OtherO", oSlot);
		Instance.VarSlot = i + OtherSlot.Primary;
		Instance.image_index = i + 2;
		if(i == 0){
			global.InventoryEquipLeftTopCorner = [Instance.x, Instance.y];
		}else if(i == OtherSlot.Total - INVENTORY_SIZE - 2){
			global.InventoryEquipRightBottomCorner = [Instance.x + slot_width, Instance.y + slot_height];
		}
	}
}

function wpn_has_preattached(weapon_id, socket, item) {
	if(global.ItemIndex[# weapon_id, ITEMSTATS.preattached][$ socket] != undefined){
		return global.ItemIndex[# weapon_id, ITEMSTATS.preattached][$ socket] == item;	
	}
}

function InventoryInit() {

	enum ITEM{
	    None, AKM, KevlarHelm, DesertEagle, KevlarVest, Spas, SSG08, HEGrenade, MAC11, flashbang, SG550,
		NightVision, HealingKit, InfraredVision, smoke, Javelin, HELandMine, CELandMine, LELandMine, Glock,
		StickyGrenade, red_dot_scope, two_scope, adaptive_chambering, vertical_grip, horizontal_grip, suppressor, m4a1, awm, usp, base_explosion,
		nuclear_explosion, basic_machine_gun, galil, p250, MK18, famas, steel_knife, tec9, low_cal_box, med_cal_box, high_cal_box, gauge_box,
		range_finder, Dragunov, dilatation_pill, MP9, CZ75, kevlar_shield, MP7, P90, Scar, molotov, Bomb, defuse_kit, gold_card,
		magenta_card, red_card, aqua_card, green_card, black_card, white_card, m200, bipod, g36c, laser, adrenaline, steroids, blue_laser, red_laser, yellow_laser, Total
	}

	enum ITEMSTATS{
		/* Draw weapon stats */
	    Damage, MaxAmmo, ReloadSpeed, Range, ShootTimer, WeaponTypeClass, MovingSpdMul, PenetrationPower, ShootingMode, MovingInaccuracyMultiplier, Inaccuracy,
		KickBackInaccuracyMultiplier, damage_drop, accuracy_drop, ClipAmmo,
		
		/* Draw armour stats */
		Defense, BaseDurability, KickBackPower, RecoilOffsetX, RecoilOffsetY, Description, ShootSpdMul, EquipTime,
		BulletCasingID, ItemColor, ScopeInaccuracyResetTimer, WeaponType, AmmoType, NightVisionIntensityPower, NightVisionNoisePower, AmmoSpriteID,
		EnemyInaccuracyCompensation, Type, Name, Bullets, SoundID, CrosshairShake, CameraShake, HardRecoil, KBPhase1, KBPhase2, RecoilX, RecoilY,
		advantages, disadvantages, slot, Cost, ReloadSpdMul, difficulty, KBResetMultiplier, reward, KBStabilization, random_bullet_spread, is_locked, caliber,
		caliber_type, attach_sockets, attachments, preattached, BaseMaxAmmo, BaseReloadSpeed, BaseEquipTime, BaseMovingSpdMul, BasePenetrationPower, BaseDamage, Rarity,
		Total
	}
	
	enum OtherSlot{
		Primary = 22, Secondary = 23, Knife = 24,
		Helmet = 25, Armour = 26, Shield = 27, Total = 28
	}
	
	enum INDEX{
		slot_id, SlotAmount, slot_ammo, slot_clip_ammo, slot_durability, SlotShootingType, slot_scope, slot_barrel, slot_grip, slot_suppressor, Total
	}
	
	global.Inventory = ds_grid_create(OtherSlot.Total, INDEX.Total);
	global.ItemIndex = ds_grid_create(ITEM.Total, ITEMSTATS.Total);
	global.MouseSlot = ds_grid_create(1, INDEX.Total);
	ds_grid_clear(global.Inventory, 0);
	ds_grid_clear(global.ItemIndex, 0);
	ItemDataBase(); 
}

function ItemDeclare(){
	if (IS_NET) MaxAmmo = global.ItemIndex[# image_index, ITEMSTATS.MaxAmmo];

	if(Durability <= -1){
		Durability = global.ItemIndex[#image_index, ITEMSTATS.BaseDurability];
	}
	
	if (!IS_NET || !creating_network_item) {
		if(scope_attachment == ITEM.None){
			if(image_index == ITEM.SG550){
				scope_attachment = ITEM.red_dot_scope;	
			}else if(image_index == ITEM.SSG08 || image_index == ITEM.awm){
				scope_attachment = ITEM.two_scope;	
			}
		}
		
		if(suppressor_attachment == ITEM.None){
			if(image_index == ITEM.m4a1){
				suppressor_attachment = ITEM.suppressor;
			}else if(image_index == ITEM.usp){
				suppressor_attachment = ITEM.suppressor;
			}
		}
		
	}

	if(Ammo <= -1){
		Ammo = global.ItemIndex[#image_index, ITEMSTATS.MaxAmmo];
		ClipAmmo = global.ItemIndex[#image_index, ITEMSTATS.ClipAmmo];
		MaxAmmo = Ammo;
	}
}
	
function ItemAmountSubstract(ID, Amount, mouse = false){
	if(mouse == false){
		global.Inventory[# ID, INDEX.SlotAmount] -= Amount;
		if(global.Inventory[# ID, INDEX.SlotAmount] <= 0){
			for(i=0;i<INDEX.Total;i++){
				global.Inventory[# ID, i] = 0;
			}
		}
	}else{
		global.MouseSlot[# ID, INDEX.SlotAmount] -= Amount;
		if(global.MouseSlot[# ID, INDEX.SlotAmount] <= 0){
			for(i=0;i<INDEX.Total;i++){
				global.MouseSlot[# ID, i] = 0;
			}
		}
	}
}

function is_caliber_box_item(item_id) {
	return item_id == ITEM.low_cal_box
		|| item_id == ITEM.med_cal_box
		|| item_id == ITEM.high_cal_box
		|| item_id == ITEM.gauge_box;
}


function ItemDrop(ID, PositionX, PositionY, ObjectAmmo = -1, ObjectClipAmmo = -1, ObjectDurability = -1, ObjectAmount = 1, OWSA = -1, OWBA = -1, OWGA = -1, OWsuppressorA = -1, drop_owner_pid = 65535){
    var drop_scope = global.ItemIndex[#ID, ITEMSTATS.preattached][$ "scope"] ?? ITEM.None;
    var drop_barrel = global.ItemIndex[#ID, ITEMSTATS.preattached][$ "barrel"] ?? ITEM.None;
    var drop_grip = global.ItemIndex[#ID, ITEMSTATS.preattached][$ "grip"] ?? ITEM.None;
    var drop_suppressor = global.ItemIndex[#ID, ITEMSTATS.preattached][$ "suppressor"] ?? ITEM.None;
    var drop_ammo = global.ItemIndex[#ID, ITEMSTATS.MaxAmmo];
    var drop_clip_ammo = global.ItemIndex[#ID, ITEMSTATS.ClipAmmo];
    var drop_durability = ObjectDurability;

    if(OWSA != -1){
        drop_scope = OWSA;
    }
    if(OWBA != -1){
		drop_barrel = OWBA;
    }
    if(OWGA != -1){
		drop_grip = OWGA;
    }
    if(OWsuppressorA != -1){
		drop_suppressor = OWsuppressorA;
    }
    if(ObjectAmmo != -1){
        drop_ammo = ObjectAmmo;
    }
    if(ObjectClipAmmo != -1){
        drop_clip_ammo = ObjectClipAmmo;
    }

    if(global.ItemIndex[#ID, ITEMSTATS.Type] != "Armour" && global.ItemIndex[#ID, ITEMSTATS.Type] != "Helmet"
    && (!IS_NET || global.ItemIndex[#ID, ITEMSTATS.Type] != "Shield")){
        drop_durability = -1;
    }

    var drop_data = {
	    img_index: ID,
	    amount: ObjectAmount,
	    scope: drop_scope,
	    barrel: drop_barrel,
	    grip: drop_grip,
	    suppressor: drop_suppressor,
	    ammo: drop_ammo,
	    clip_ammo: drop_clip_ammo,
	    durability: drop_durability,
		obj_index: oItems,
		drop_owner_pid: drop_owner_pid
    };

    if (IS_NET) {
        if (oNetworkManager.is_server) {
            // SERVER: spawn + broadcast
            var net_inst = sync_object_create(PositionX, PositionY, drop_data);
            if (instance_exists(net_inst)) {
                net_inst.alarm[0] = 1;
            }
            return net_inst;
        }

        // CLIENT: nespawnuje item, jen request
        return undefined;
    }
    var ItemDropped = instance_create_layer(PositionX, PositionY, "ItemsO", oItems);
    ItemDropped.Amount = drop_data.amount;
    ItemDropped.image_index = ID;
    ItemDropped.scope_attachment = drop_scope;
    ItemDropped.barrel_attachment = drop_barrel;
    ItemDropped.grip_attachment = drop_grip;
    ItemDropped.suppressor_attachment = drop_suppressor;
    ItemDropped.Ammo = drop_ammo;
    ItemDropped.ClipAmmo = drop_clip_ammo;
    ItemDropped.Durability = drop_durability;

    ItemDropped.alarm[0] = 1;

    return ItemDropped;
}

function WeaponDrop(ID, ObjectType){
	if(ObjectType.object_index == oPlayer){
		global.local_player.Reloading = false;
		global.local_player.ReloadTime = 0;
		global.local_player.ReloadTimer = -1;
		for(var i = 0;i<INDEX.Total;i++){
			global.Inventory[# ID, i] = 0;
		}
		with(global.local_player){
			weapon_network_propagate();
		}
	}
}

function ArmourDrop(ID, ObjectType){
	if(ObjectType == oPlayer){
		if(global.local_player.ToggleNightVision == true){
			global.local_player.ToggleNightVision = false;
		}
		for(var i = 0;i<INDEX.Total;i++){
			global.Inventory[# ID, i] = 0;
		}
	}
	
}
	
function switch_weapon_number(){
	if(CanShoot == true){
		switch(WeaponNumber){
			case 0:
				if(WeaponID != OtherSlot.Primary){
					weapon_shooting_mode = 0;
					ReloadTime = 0;
					ReloadTimer = -1;
					WeaponID = OtherSlot.Primary;
					Reloading = false;
					if(kick_back_timer != -1){
						kick_back_timer = KickBackTime;
					}
				}
			break;
			
			case 1:
				if(WeaponID != OtherSlot.Secondary){
					weapon_shooting_mode = 0;
					ReloadTime = 0;
					ReloadTimer = -1;
					WeaponID = OtherSlot.Secondary;
					Reloading = false;
					if(kick_back_timer != -1){
						kick_back_timer = KickBackTime;
					}
				}
			break;

			case 2:
				if(WeaponID != OtherSlot.Knife){
					weapon_shooting_mode = 0;
					ReloadTime = 0;
					ReloadTimer = -1;
					WeaponID = OtherSlot.Knife;
					Reloading = false;
					if(kick_back_timer != -1){
						kick_back_timer = KickBackTime;
					}
				}
			break;
			
			case 3:
				if(WeaponID != OtherSlot.Shield){
					weapon_shooting_mode = 0;
					ReloadTime = 0;
					ReloadTimer = -1;
					WeaponID = OtherSlot.Shield;
					Reloading = false;
					if(kick_back_timer != -1){
						kick_back_timer = KickBackTime;
					}
				}
			break;
			
		}
		with(id){ weapon_network_propagate(); }
	}
}
	

// Novy MP round maze zbrane i u prezivsich; ostatni vybavu inventare ponechame.
function clear_round_player_weapons(player) {
	if (!instance_exists(player)) return;
	if (player.is_local) {
		for (var slot_index = 0; slot_index < OtherSlot.Total; slot_index++) {
			var item_id = global.Inventory[# slot_index, INDEX.slot_id];
			if (item_id == ITEM.None || global.ItemIndex[# item_id, ITEMSTATS.Type] != "Weapon") continue;
			for (var field_index = 0; field_index < INDEX.Total; field_index++) global.Inventory[# slot_index, field_index] = 0;
		}
		var mouse_item = global.MouseSlot[# 0, INDEX.slot_id];
		if (mouse_item != ITEM.None && global.ItemIndex[# mouse_item, ITEMSTATS.Type] == "Weapon") ds_grid_clear(global.MouseSlot, 0);
	}
	with (player) {
		WeaponID = OtherSlot.Primary; WeaponNumber = 0;
		network_weapon_id = ITEM.None;
		network_scope = ITEM.None; network_barrel = ITEM.None; network_grip = ITEM.None; network_suppressor = ITEM.None;
		Reloading = false; ReloadTime = 0; ReloadTimer = -1;
		remote_reload_active = false;
		equip_timer = -1; equip_time = 0; equip_time_max = -1;
		shooting = false; burst_fire = false; CanShoot = true; ShootTimer = -1;
		ScopeIn = false;
		if (instance_exists(Weapon)) Weapon.image_index = 0;
	}
}

function item_equip(slot, slot_string, weapon_id, equip = true){
	if (!instance_exists(global.local_player)) return;
	// Pouziti pres GUI musi bezet ve scope hrace, stejne jako klavesova zkratka.
	with (global.local_player) {
	var Id = global.Inventory[# slot, INDEX.slot_id];
	var wpn_id = global.Inventory[# weapon_id, INDEX.slot_id];
			
	if(global.ItemIndex[#Id, ITEMSTATS.Type] == "Grenade") {
				
		#region Grenade use
		if(EquippedGrenadeTimer == -1){
			create_grenade(Weapon.x + lengthdir_x(WeaponDistance/2, RotationAngle), Weapon.y + lengthdir_y(WeaponDistance/2, RotationAngle), 
			global.ItemIndex[#Id, ITEMSTATS.BulletCasingID], global.ItemIndex[#Id, ITEMSTATS.ReloadSpeed], oCrosshair.x, oCrosshair.y, Id);						
			item_equip_timer = item_equip_time;
			ItemAmountSubstract(slot, 1);
			EquippedGrenadeTimer = EquippedGrenadeTime;
			grenade_angle = random(360);
		}
		#endregion
				
	}else if(global.ItemIndex[#Id, ITEMSTATS.Type] == "Landmine"){
				
		#region Landmine use
		landmine_create(x, y, Id);
		item_equip_timer = item_equip_time;
		ItemAmountSubstract(slot, 1);
		#endregion
				
	}else if(global.ItemIndex[#Id, ITEMSTATS.Type] == "Item"){
				
		#region Item use
		switch(Id){
			case ITEM.HealingKit:
			    if(!Healing && !defusing && stats.Health_points < stats.Max_health_points){
			        global.local_player.item_equip_timer = global.local_player.item_equip_time;
			        HealingItemId = ITEM.HealingKit; Healing = true; ItemAmountSubstract(slot, 1);
			    }
			break;
			case ITEM.low_cal_box:
			case ITEM.med_cal_box:
			case ITEM.high_cal_box:
			case ITEM.gauge_box:
			    var cal_needed = global.ItemIndex[# Id, ITEMSTATS.caliber_type]; // Kalibr
			    if(global.ItemIndex[# wpn_id, ITEMSTATS.caliber_type] == cal_needed){
			        var amt = global.ItemIndex[# Id, ITEMSTATS.MaxAmmo];
			        global.Inventory[# WeaponID, INDEX.slot_clip_ammo] += amt;

					if (!IS_NET) {
						damage_indicator("+" + string(amt), global.local_player.x, global.local_player.y, c_white, spr_Icons, ICON.ammo);
					} else if (oNetworkManager.is_server) {
						server_process_item_action(network_id, Id, global.Inventory[# WeaponID, INDEX.slot_clip_ammo], WeaponID);
					} else if (oNetworkManager.is_connected) {
						send_item_action_complete_client(Id, global.Inventory[# WeaponID, INDEX.slot_clip_ammo], WeaponID);
					}

					item_equip_timer = item_equip_time;
			        ItemAmountSubstract(slot, 1);
			    }
			break;			
			case ITEM.two_scope: case ITEM.red_dot_scope: weapon_attachment_equip(Id, INDEX.slot_scope); break;
			case ITEM.vertical_grip: case ITEM.bipod: case ITEM.horizontal_grip: weapon_attachment_equip(Id, INDEX.slot_grip); break;
			case ITEM.suppressor: weapon_attachment_equip(Id, INDEX.slot_suppressor); break;	
			case ITEM.range_finder: case ITEM.laser: case ITEM.adaptive_chambering: weapon_attachment_equip(Id, INDEX.slot_barrel); break;
			case ITEM.dilatation_pill:
				if (!IS_NET) {
					global.time_step = .25;
					global.local_player.dilatation_timer = DILATATION_TIME;
				} else if (oNetworkManager.is_server) {
					server_process_item_action(global.local_player.network_id, Id);
				} else if (oNetworkManager.is_connected) {
					send_item_action_complete_client(Id);
				}
				global.local_player.item_equip_timer = global.local_player.item_equip_time;
				ItemAmountSubstract(slot, 1);
			break;
			case ITEM.adrenaline:
			case ITEM.steroids:
				if (!IS_NET) {
					if (Id == ITEM.adrenaline) global.local_player.adrenaline_timer = ADRENALINE_TIME;
					else global.local_player.steroids_timer = STEROID_TIME;
				} else if (oNetworkManager.is_server) {
					server_process_item_action(global.local_player.network_id, Id);
				} else if (oNetworkManager.is_connected) {
					send_item_action_complete_client(Id);
				}
				global.local_player.item_equip_timer = global.local_player.item_equip_time;
				ItemAmountSubstract(slot, 1);
			break;
		}
		#endregion
				
	}else if(global.ItemIndex[#Id, ITEMSTATS.Type] == "Bomb"){
		if (stats.Team == TEAM.TERRORIST && !global.bomb_planted && !Healing && !planting_pending && can_plant) {

			if(planting == false){
				planting = true;
				planting_value = 0;
				planting_slot = slot;
				CanShoot = false;
				player_can_shoot = false;
			}else{
				planting = false;
				planting_value = 0;
				planting_slot = slot;
				CanShoot = true;
				player_can_shoot = true;
			}
		}
	}
	}
}

function find_item(item_id, item_amount = 1){
	for(var i=0;i<ds_grid_width(global.Inventory);i++){
	    var item_to_find = global.Inventory[# i, INDEX.slot_id];
		var item_to_find_amount = global.Inventory[# i, INDEX.SlotAmount];
	    if(item_to_find == item_id && item_to_find_amount >= item_amount){
			return i;
	    }
	}

	return -1;
}





























// Jediny seznam vybavy pro serverovy drop; stejne zaznamy posila WEAPON_SYNC.
function get_death_drop_items(owner = global.local_player, include_healing = false) {
	var carried_items = [];
	if (instance_exists(owner) && owner.object_index == oBot) {
		for (var weapon_slot = 0; weapon_slot < 2; weapon_slot++) {
			if (owner.WeaponID[weapon_slot] == ITEM.None) continue;
			array_push(carried_items, [OtherSlot.Primary + weapon_slot, owner.WeaponID[weapon_slot],
				owner.Ammo[weapon_slot], owner.ClipAmmo[weapon_slot], 0, 1,
				owner.attachments[weapon_slot][ATTACHMENTS.scope], owner.attachments[weapon_slot][ATTACHMENTS.barrel],
				owner.attachments[weapon_slot][ATTACHMENTS.grip], owner.attachments[weapon_slot][ATTACHMENTS.suppressor]]);
		}
		var equipment_ids = [owner.HelmetID, owner.ArmourID, owner.ShieldID];
		var equipment_durability = [owner.ArmourDurability[1], owner.ArmourDurability[0], owner.ArmourDurability[2]];
		for (var equipment_index = 0; equipment_index < 3; equipment_index++) {
			if (equipment_ids[equipment_index] != ITEM.None) array_push(carried_items, [OtherSlot.Helmet + equipment_index, equipment_ids[equipment_index], 0, 0, equipment_durability[equipment_index], 1, 0, 0, 0, 0]);
		}
		var supply_ids = [ITEM.HEGrenade, ITEM.flashbang, ITEM.smoke, ITEM.molotov, ITEM.HELandMine, ITEM.CELandMine, ITEM.LELandMine, ITEM.defuse_kit];
		var supply_amounts = [owner.Grenades[0], owner.Grenades[1], owner.Grenades[2], owner.Grenades[3], owner.LandMines[0], owner.LandMines[1], owner.LandMines[2], owner.has_defuse_kit ? 1 : 0];
		for (var supply_index = 0; supply_index < array_length(supply_ids); supply_index++) {
			if (supply_amounts[supply_index] > 0) array_push(carried_items, [supply_index, supply_ids[supply_index], 0, 0, 0, supply_amounts[supply_index], 0, 0, 0, 0]);
		}
		if (include_healing && owner.health_packs > 0) array_push(carried_items, [OtherSlot.Total + 1, ITEM.HealingKit, 0, 0, 0, owner.health_packs, 0, 0, 0, 0]);
		return carried_items;
	}
	for (var inventory_slot = 0; inventory_slot <= OtherSlot.Total; inventory_slot++) {
		var on_mouse = inventory_slot == OtherSlot.Total;
		if (!on_mouse && (inventory_slot == OtherSlot.Knife || inventory_slot == INVENTORY_SIZE)) continue;
		var inventory_grid = on_mouse ? global.MouseSlot : global.Inventory;
		var grid_slot = on_mouse ? 0 : inventory_slot;
		var item_id = inventory_grid[# grid_slot, INDEX.slot_id];
		if (item_id <= ITEM.None || item_id >= ITEM.Total) continue;
		var item_type = global.ItemIndex[# item_id, ITEMSTATS.Type];
		if (!((item_type == "Weapon" && global.ItemIndex[# item_id, ITEMSTATS.WeaponTypeClass] != WEAPON_CLASS.KNIFE)
		|| item_type == "Armour" || item_type == "Helmet" || item_type == "Shield"
		|| item_type == "Grenade" || item_type == "Landmine" || item_id == ITEM.Bomb || item_id == ITEM.defuse_kit
		|| (include_healing && item_id == ITEM.HealingKit))) continue;
		array_push(carried_items, [inventory_slot, item_id,
			inventory_grid[# grid_slot, INDEX.slot_ammo], inventory_grid[# grid_slot, INDEX.slot_clip_ammo],
			inventory_grid[# grid_slot, INDEX.slot_durability], max(1, inventory_grid[# grid_slot, INDEX.SlotAmount]),
			inventory_grid[# grid_slot, INDEX.slot_scope], inventory_grid[# grid_slot, INDEX.slot_barrel],
			inventory_grid[# grid_slot, INDEX.slot_grip], inventory_grid[# grid_slot, INDEX.slot_suppressor]]);
	}
	return carried_items;
}
