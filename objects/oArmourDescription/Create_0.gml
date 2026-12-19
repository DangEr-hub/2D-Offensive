event_inherited();
armour_description_width = max(384 * global.gui_scale, 512);
armour_description_height = max(192 * global.gui_scale, 256);

draw_set_font(set_font("GUI_small"));
zui_set_size(armour_description_width, armour_description_height);

offset_position_x = zui_get_width() * .05;
offset_position_y = zui_get_height() * .2;

with (zui_create(0, 0, objUIWindowCaption, depth - 1)) {
	caption = oDraw.item_description;
	draggable = 1;
}

button_width = 128 * global.gui_scale;
button_height = 16 * global.gui_scale;
with(zui_create(zui_get_width() * .75, zui_get_height() - button_height*1.25, objUIButton)){
	zui_set_anchor(0.5, 0);
	zui_set_width(other.button_width);
	zui_set_height(other.button_height);
	caption = tr("Close");
	callback = function(){
		with(oArmourDescription){
			zui_destroy();
		}
	};
}

with(zui_create(zui_get_width() * .25, zui_get_height() - button_height*1.25, objUIButton)){
	zui_set_anchor(0.5, 0);
	zui_set_width(other.button_width);
	zui_set_height(other.button_height);	
	caption = tr("Unequip");
	if(oDraw.var_slot < OtherSlot.Primary){
		caption = tr("Equip");
	}	
	callback = function(){
		var source_slot = oDraw.var_slot;
		var item_id = global.Inventory[# source_slot, INDEX.slot_id];
		var item_type = global.ItemIndex[# item_id, ITEMSTATS.Type];
		var equipment_slot;
		switch (item_type) {
			case "Helmet": equipment_slot = OtherSlot.Helmet; break;
			case "Armour": equipment_slot = OtherSlot.Armour; break;
			default: return;
		}

		if (source_slot < OtherSlot.Primary) {
			item_swap("draw_varslot", equipment_slot);
		} else if (source_slot == equipment_slot) {
			var moved_to_inventory = gain_item(
				item_id,
				global.Inventory[# source_slot, INDEX.SlotAmount],
				global.Inventory[# source_slot, INDEX.slot_ammo],
				global.Inventory[# source_slot, INDEX.slot_clip_ammo],
				global.Inventory[# source_slot, INDEX.slot_durability],
				global.Inventory[# source_slot, INDEX.slot_scope],
				global.Inventory[# source_slot, INDEX.slot_barrel],
				global.Inventory[# source_slot, INDEX.slot_grip],
				global.Inventory[# source_slot, INDEX.slot_suppressor],
				false
			);
			if (!moved_to_inventory) return;
			item_swap("description_button", equipment_slot);
		}

		with (oArmourDescription) zui_destroy();
	};
}

draw_set_font(set_font("GUI_grid"));
var text_gap = string_height("A") * 1.5;
var armour_item_id = global.Inventory[# oDraw.var_slot, INDEX.slot_id];
var current_durability = global.Inventory[# oDraw.var_slot, INDEX.slot_durability];
var max_durability = global.ItemIndex[# armour_item_id, ITEMSTATS.BaseDurability];

var price_label = zui_create(offset_position_x, offset_position_y, objUILabel);
with(price_label){
	zui_set_anchor(0, 0);
	font = set_font("GUI_grid");
	color = c_white;
	caption = tr("Price") + ": " + string(global.ItemIndex[# armour_item_id, ITEMSTATS.Cost]);
}
var coin_size = min(32 * global.gui_scale, text_gap);
with(zui_create(offset_position_x + string_width(price_label.caption) + 8 * global.gui_scale,
	offset_position_y + (string_height("A") - coin_size) * .5, objUIImage)){
	zui_set_anchor(0, 0);
	zui_set_size(coin_size, coin_size);
	clickable = false;
	sprite = spr_Coin;
	sprite_image_index = 0;
	sprite_width_size = coin_size;
	sprite_height_size = coin_size;
}
with(zui_create(offset_position_x, offset_position_y + text_gap, objUILabel)){
	zui_set_anchor(0, 0);
	font = set_font("GUI_grid");
	color = c_white;
	caption = tr("Durability") + ": " + string_format(current_durability / max_durability * 100, 0, 1) + " %";
}
with(zui_create(offset_position_x, offset_position_y + text_gap * 2, objUILabel)){
	zui_set_anchor(0, 0);
	font = set_font("GUI_grid");
	item_id = armour_item_id;
	description = "Inventory";
	color = c_white;
	caption = tr_desc(armour_item_id);
}
