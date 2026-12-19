function calculate_damage_drop_stars(dmg_drop){
    var distance = 900;

    var b_func = global.ItemIndex[# ITEM.awm, ITEMSTATS.damage_drop];
    var w_func = global.ItemIndex[# ITEM.Spas, ITEMSTATS.damage_drop];

    if(!is_callable(dmg_drop) || !is_callable(b_func) || !is_callable(w_func)){return 1;}

    var best = b_func(distance);
    var worst = w_func(distance);
    var value = dmg_drop(distance);

    var t = (log10(worst) - log10(value)) / (log10(worst) - log10(best));
    t = clamp(t, 0, 1);
    t = power(t, 0.8);

    return clamp(1 + floor(t * 4), 1, 5);
}

with (zui_create(0, 0, objUIWindowCaption, depth - 1)) {
	caption = tr_name(other.item_variable);
	draggable = 1;
}

draw_set_font(set_font("GUI_grid"));
var text_gap = string_height("a")*1.19;
var start_x = zui_get_width() * .02;
var start_y = zui_get_height() * .185;
var offset_y = text_gap*3.5;

if(global.ItemIndex[# item_variable, ITEMSTATS.Type] == "Weapon"){

	#region Difficulty
	var difficulty_label = zui_create(start_x, start_y, objUILabel);
	with(difficulty_label){
		zui_set_anchor(0, 0);
		font = set_font("GUI_grid");
		color = c_white;
		caption = tr("Difficulty") + ": ";
	}

	for(var i=0;i<global.ItemIndex[#item_variable, ITEMSTATS.difficulty];i++){
		with(zui_create(start_x + string_width(difficulty_label.caption)*1.15 + (i*32), start_y, objUIImage)){
			zui_set_size(64, 64);
			sprite = spr_difficulty_star;
			sprite_image_index = 0
			sprite_width_size = 64;
			sprite_height_size = 64;
		}
	}
	#endregion

	#region Damage
	var base_damage = global.ItemIndex[#item_variable, ITEMSTATS.Damage];
	var damage_rating = min(round(.09 * (base_damage - 1)), 5);
	var weapon_damage_label = zui_create(start_x, start_y + text_gap, objUILabel);
	with(weapon_damage_label){
		zui_set_anchor(0, 0);
		font = set_font("GUI_grid");
		color = c_white;
		caption = tr("Damage") + ": ";
	}

	for(var i=0;i<damage_rating;i++){
		with(zui_create(start_x + string_width(weapon_damage_label.caption)*1.2 + (i*32), start_y + text_gap, objUIImage)){
			zui_set_size(64, 64);
			sprite = spr_difficulty_star;
			sprite_image_index = 0
			sprite_width_size = 64;
			sprite_height_size = 64;
		}
	}
	#endregion

	#region Penetration power
	var base_penetration_power = global.ItemIndex[#item_variable, ITEMSTATS.PenetrationPower];
	var penetration_power = round(clamp(((base_penetration_power - 0.5) / 0.5) * 4 + 1, 0, 5));
	var weapon_penetration_label = zui_create(start_x, start_y + text_gap*2, objUILabel);
	with(weapon_penetration_label){
		zui_set_anchor(0, 0);
		font = set_font("GUI_grid");
		color = c_white;
		caption = tr("Penetration") + ": ";
	}

	for(var i=0;i<penetration_power;i++){
		with(zui_create(start_x + string_width(weapon_penetration_label.caption)*1.15 + (i*32), start_y + text_gap*2, objUIImage)){
			zui_set_size(64, 64);
			sprite = spr_difficulty_star;
			sprite_image_index = 0
			sprite_width_size = 64;
			sprite_height_size = 64;
		}
	}
	#endregion	
	
	#region Damage drop
	var base_damage_drop = global.ItemIndex[#item_variable, ITEMSTATS.damage_drop];
	var damage_drop = calculate_damage_drop_stars(base_damage_drop);
	var weapon_drop_label = zui_create(start_x, start_y + text_gap*3, objUILabel);
	with(weapon_drop_label){
		zui_set_anchor(0, 0);
		font = set_font("GUI_grid");
		color = c_white;
		caption = tr("Damage_drop-off") + ": ";
	}
	
	if(global.ItemIndex[#item_variable, ITEMSTATS.Damage] > 0){
		for(var i=0;i<damage_drop;i++){
			with(zui_create(start_x + string_width(weapon_drop_label.caption)*1.15 + (i*32), start_y + text_gap*3, objUIImage)){
				zui_set_size(64, 64);
				sprite = spr_difficulty_star;
				sprite_image_index = 0
				sprite_width_size = 64;
				sprite_height_size = 64;
			}
		}
	}
	#endregion
	
	#region Range
	function range_to_stars(_range){
	    if(_range >= 825){return 5;}
	    if(_range >= 770){return 4;}
	    if(_range >= 600){return 3;}
	    if(_range >= 550){return 2;}
	    return 1;
	}
	
	var base_range = global.ItemIndex[#item_variable, ITEMSTATS.Range];
	var range = range_to_stars(base_range);
	var range_label = zui_create(start_x, start_y + text_gap*4, objUILabel);
	with(range_label){
		zui_set_anchor(0, 0);
		font = set_font("GUI_grid");
		color = c_white;
		caption = tr("Range") + ": ";
	}

	for(var i=0;i<range;i++){
		with(zui_create(start_x + string_width(range_label.caption)*1.15 + (i*32), start_y + text_gap*4, objUIImage)){
			zui_set_size(64, 64);
			sprite = spr_difficulty_star;
			sprite_image_index = 0
			sprite_width_size = 64;
			sprite_height_size = 64;
		}
	}
	#endregion
	
	#region Type
	with(zui_create(start_x, start_y + text_gap*5, objUILabel)){
		zui_set_anchor(0, 0);
		font = set_font("GUI_grid");
		color = c_white;
		
		var type = get_wpn_type(other.item_variable);
		
		caption = tr("Class") + ": " + tr(string_replace_all(type, " ", "_"));
	}
	#endregion

	#region Price
	var weapon_price_label = zui_create(start_x, start_y + text_gap*6, objUILabel);
	with(weapon_price_label){
		zui_set_anchor(0, 0);
		font = set_font("GUI_grid");
		color = c_white;
		caption = tr("Price") + ": " + string(global.ItemIndex[#other.item_variable, ITEMSTATS.Cost]);
	}

	with(zui_create(start_x + string_width(weapon_price_label.caption)*1.125, start_y + text_gap*6.175, objUIImage)){
		zui_set_size(other.coin_size, other.coin_size);
		sprite = spr_Coin;
		sprite_image_index = 0
		sprite_width_size = other.coin_size;
		sprite_height_size = other.coin_size;
	}
	#endregion

}else if(global.ItemIndex[# item_variable, ITEMSTATS.Type] == "Armour" ||
global.ItemIndex[# item_variable, ITEMSTATS.Type] == "Helmet" ||
global.ItemIndex[# item_variable, ITEMSTATS.Type] == "Shield"){
	offset_y = -text_gap*1.5;	
	
	function armour_to_stars(_armour){
	    if(_armour >= .925){return 1;}
	    if(_armour >= .875){return 2;}
	    return 3;
	}
	
	var price_gap = 0;
	if(global.ItemIndex[# item_variable, ITEMSTATS.Type] == "Shield"){
		
		price_gap = text_gap;
		
		#region Armour
		var base_armour = global.ItemIndex[#item_variable, ITEMSTATS.Defense];
		var armour_value = armour_to_stars(base_armour);
		var armour_label = zui_create(start_x, start_y, objUILabel);
		with(armour_label){
			zui_set_anchor(0, 0);
			font = set_font("GUI_grid");
			color = c_white;
			caption = tr("Armour") + ": ";
		}

		for(var i=0;i<armour_value;i++){
			with(zui_create(start_x + string_width(armour_label.caption)*1.15 + (i*32), start_y, objUIImage)){
				zui_set_size(64, 64);
				sprite = spr_difficulty_star;
				sprite_image_index = 0
				sprite_width_size = 64;
				sprite_height_size = 64;
			}
		}
		#endregion
	
	}
	
	#region Price
	var armour_price_label = zui_create(start_x, start_y + price_gap, objUILabel);
	with(armour_price_label){
		zui_set_anchor(0, 0);
		font = set_font("GUI_grid");
		color = c_white;
		caption = tr("Price") + ": " + string(global.ItemIndex[#other.item_variable, ITEMSTATS.Cost]);
	}

	with(zui_create(start_x + string_width(armour_price_label.caption)*1.125, start_y + text_gap*1.175, objUIImage)){
		zui_set_size(other.coin_size, other.coin_size);
		sprite = spr_Coin;
		sprite_image_index = 0
		sprite_width_size = other.coin_size;
		sprite_height_size = other.coin_size;
	}
	#endregion
	
}else if(global.ItemIndex[# item_variable, ITEMSTATS.Type] == "Grenade" || global.ItemIndex[# item_variable, ITEMSTATS.Type] == "Landmine" || item_variable == ITEM.Bomb){
	offset_y = text_gap*1.5;

	#region Damage
	var base_damage = global.ItemIndex[#item_variable, ITEMSTATS.Damage];
	var damage_rating = min(round(.07 * (base_damage - 1)), 5);
	var grenade_damage_label = zui_create(start_x, start_y, objUILabel);
	with(grenade_damage_label){
		zui_set_anchor(0, 0);
		font = set_font("GUI_grid");
		color = c_white;
		caption = tr("Damage") + ": ";
	}

	for(var i=0;i<damage_rating;i++){
		with(zui_create(start_x + string_width(grenade_damage_label.caption)*1.2 + (i*32), start_y, objUIImage)){
			zui_set_size(64, 64);
			sprite = spr_difficulty_star;
			sprite_image_index = 0
			sprite_width_size = 64;
			sprite_height_size = 64;
		}
	}
	#endregion
	
	#region Damage drop
	var base_damage_drop = global.ItemIndex[#item_variable, ITEMSTATS.damage_drop];
	var damage_drop = calculate_damage_drop_stars(base_damage_drop);
	var grenade_drop_label = zui_create(start_x, start_y + text_gap, objUILabel);
	with(grenade_drop_label){
		zui_set_anchor(0, 0);
		font = set_font("GUI_grid");
		color = c_white;
		caption = tr("Damage_drop-off") + ": ";
	}
	
	for(var i=0;i<damage_drop;i++){
		with(zui_create(start_x + string_width(grenade_drop_label.caption)*1.15 + (i*32), start_y + text_gap, objUIImage)){
			zui_set_size(64, 64);
			sprite = spr_difficulty_star;
			sprite_image_index = 0
			sprite_width_size = 64;
			sprite_height_size = 64;
		}
	}
	#endregion

	#region Penetration power
	var base_penetration_power = global.ItemIndex[#item_variable, ITEMSTATS.PenetrationPower];
	var penetration_power = round(clamp(((base_penetration_power - 0.5) / 0.5) * 4 + 1, 0, 5));
	var grenade_penetration_label = zui_create(start_x, start_y + text_gap*2, objUILabel);
	with(grenade_penetration_label){
		zui_set_anchor(0, 0);
		font = set_font("GUI_grid");
		color = c_white;
		caption = tr("Penetration") + ": ";
	}

	for(var i=0;i<penetration_power;i++){
		with(zui_create(start_x + string_width(grenade_penetration_label.caption)*1.15 + (i*32), start_y + text_gap*2, objUIImage)){
			zui_set_size(64, 64);
			sprite = spr_difficulty_star;
			sprite_image_index = 0
			sprite_width_size = 64;
			sprite_height_size = 64;
		}
	}
	#endregion

	#region Price
	var grenade_price_label = zui_create(start_x, start_y + text_gap*3, objUILabel);
	with(grenade_price_label){
		zui_set_anchor(0, 0);
		font = set_font("GUI_grid");
		color = c_white;
		caption = tr("Price") + ": " + string(global.ItemIndex[#other.item_variable, ITEMSTATS.Cost]);
	}

	with(zui_create(start_x + string_width(grenade_price_label.caption)*1.125, start_y + text_gap*3.175, objUIImage)){
		zui_set_size(other.coin_size, other.coin_size);
		sprite = spr_Coin;
		sprite_image_index = 0;
		sprite_width_size = other.coin_size;
		sprite_height_size = other.coin_size;
	}
	#endregion
	
}else if(item_variable == ITEM.HealingKit){
	offset_y = -text_gap*1.5;	
	
	#region Health
	with(zui_create(start_x, start_y, objUILabel)){
		zui_set_anchor(0, 0);
		font = set_font("GUI_grid");
		color = c_white;
		caption = tr("Healing_power") + ": " + string(global.ItemIndex[# other.item_variable, ITEMSTATS.Damage]);
		icon_sprite_index = spr_Icons;
		icon_image_index = ICON.health;
		icon_after = true;
	}
	#endregion
	
	#region Price
	var healing_price_label = zui_create(start_x, start_y + text_gap, objUILabel);
	with(healing_price_label){
		zui_set_anchor(0, 0);
		font = set_font("GUI_grid");
		color = c_white;
		caption = tr("Price") + ": " + string(global.ItemIndex[#other.item_variable, ITEMSTATS.Cost]);
	}

	with(zui_create(start_x + string_width(healing_price_label.caption)*1.125, start_y + text_gap*1.175, objUIImage)){
		zui_set_size(other.coin_size, other.coin_size);
		sprite = spr_Coin;
		sprite_image_index = 0;
		sprite_width_size = other.coin_size;
		sprite_height_size = other.coin_size;
	}
	#endregion
	
}

with(zui_create(start_x, start_y + offset_y, objUILabel)){
	zui_set_anchor(0, 0);
	item_id = other.item_variable;
	font = set_font("GUI_grid");
	color = c_white;
	description = "Buy_menu";
	max_width = other.desc_width;
}

