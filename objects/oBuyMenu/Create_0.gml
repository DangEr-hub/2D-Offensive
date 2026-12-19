event_inherited();
buy_menu_width = clamp(1182 * global.gui_scale, round(global.GuiW * .825), round(global.GuiW * .975));
buy_menu_height = clamp(798 * global.gui_scale, round(global.GuiH * .825), round(global.GuiH * .975));

draw_set_font(set_font("GUI_small"));
zui_set_size(buy_menu_width, buy_menu_height);

buy_time_cap = zui_create(0, 0, objUIWindowCaption, depth - 1);
with (buy_time_cap) {
	caption = tr("Buy_time_remaining") + " " + string(oDraw.buy_time);
	draggable = 1;
}

function create_buy_item(_x, _y, _item, _clickable){
	var item_offset_y = 0;
	switch(_item){
		case ITEM.HEGrenade:
		case ITEM.smoke:
		case ITEM.StickyGrenade:
		case ITEM.flashbang:
		case ITEM.HELandMine:
		case ITEM.LELandMine:
		case ITEM.CELandMine:
		case ITEM.NightVision:
		case ITEM.KevlarHelm:
		case ITEM.KevlarVest:
		case ITEM.kevlar_shield:
		case ITEM.HealingKit:
		case ITEM.MAC11:
			item_offset_y = oBuyMenu.button_height * .12;
		break;

	}

    var item_button = zui_create(_x, _y, objUIButton);
    with(item_button){
        zui_set_size(other.button_width, other.button_height);
        zui_set_anchor(0.5, 0);
        caption_color = MAIN_COLOR;
        caption_offset_y = -other.button_height/4 - 4;
        caption = tr_name(_item);
        item_variable = _item;
        if(_clickable){
            callback = function(){ buy_item(item_variable); };
        }
    }

    with(zui_create(_x, _y + item_offset_y, objUIImage)){
        zui_set_size(other.button_width, other.button_height);
        zui_set_anchor(0.5, 0);
        item_variable = _item;
        buy_menu_button = item_button;
        buy_menu = true;
        clickable = false;
        hover = false;
        zui_set_enabled(false);
        sprite = spr_Items;
        sprite_image_index = _item;
        sprite_width_size = other.button_width;
        sprite_height_size = other.button_height;
    }

    if((!IS_NET && global.ItemIndex[#_item, ITEMSTATS.is_locked])
    || _item == ITEM.Bomb || (IS_NET && item_buy_limit_index(_item) >= 0)){
        with(zui_create(_x, _y + oBuyMenu.button_height/2, objUIImage)){
            zui_set_size(45 * global.gui_scale, 45 * global.gui_scale);
            zui_set_depth(-1000);
            sprite = spr_Lock;
            item_variable = _item;
            buy_menu_lock = true;
            zui_set_visible(item_buy_locked(_item));
            clickable = false;
            zui_set_enabled(false);
            alpha = .9;
			sprite_width_size = 45 * global.gui_scale;
			sprite_height_size = 45 * global.gui_scale;
        }
		with(zui_create(_x, _y + oBuyMenu.button_height/2, objUIImage)){
			zui_set_size(other.button_width, other.button_height);
			zui_set_depth(-1000);
			sprite = spr_lockbg;
			item_variable = _item;
			buy_menu_lock = true;
			zui_set_visible(item_buy_locked(_item));
			clickable = false;
            zui_set_enabled(false);
			sprite_image_index = 0;
			sprite_width_size = other.button_width;
			sprite_height_size = other.button_height;
		}
    }
}

button_width = min(144 * global.gui_scale, 192);
button_height = min(64 * global.gui_scale, 96);
buy_items = [
    [ITEM.AKM, ITEM.m4a1, ITEM.SG550, ITEM.galil, ITEM.MK18, ITEM.famas, ITEM.Scar, ITEM.g36c],
    [ITEM.MAC11, ITEM.MP9, ITEM.MP7, ITEM.P90, ITEM.None, ITEM.None, ITEM.None],
	[ITEM.SSG08, ITEM.awm, ITEM.Dragunov, ITEM.m200, ITEM.blue_laser, ITEM.None, ITEM.None],
    [ITEM.Glock, ITEM.usp, ITEM.DesertEagle, ITEM.p250, ITEM.tec9, ITEM.CZ75, ITEM.None],
    [ITEM.Javelin, ITEM.Spas, ITEM.None, ITEM.None, ITEM.None, ITEM.None, ITEM.None],
    [ITEM.HEGrenade, ITEM.smoke, ITEM.StickyGrenade, ITEM.flashbang, ITEM.HELandMine, ITEM.LELandMine, ITEM.CELandMine, ITEM.None],
    [ITEM.KevlarHelm, ITEM.KevlarVest, ITEM.kevlar_shield, ITEM.NightVision, ITEM.None, ITEM.None, ITEM.None],
	[ITEM.Bomb, ITEM.HealingKit, ITEM.None, ITEM.None, ITEM.None, ITEM.None, ITEM.None]
];

var start_x = zui_get_width() * .055;
var start_y = zui_get_height() * .05;
var col_spacing = button_width * 1.05;
var row_spacing = button_height * 1.05;

var cols = array_length(buy_items);

for(var xx = 0; xx < cols; xx++){
    var max_rows = xx < 6 ? 9 : 6;
    var rows = min(array_length(buy_items[xx]), max_rows);

    for(var yy = 0; yy < rows; yy++){
        var item = buy_items[xx][yy];
        if(item != ITEM.None){
            create_buy_item(
                start_x + xx * col_spacing,
				start_y + yy * row_spacing,
				item,
				true
			);
        }
    }
}
