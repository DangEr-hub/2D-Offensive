event_inherited();
tab_width = 768 * global.gui_scale;
tab_height = 512 * global.gui_scale;
draw_set_font(set_font("GUI_small"));
zui_set_size(tab_width, tab_height);

pos_x = zui_get_width() * .01;
pos_y = zui_get_height() * .1;
gap = 170 * global.gui_scale;
text_height = string_height("a") * 1.55;
popup = noone;

waiting_keybind = false;
waiting_index = -1;
waiting_button = noone;

with (zui_create(0, 0, objUIWindowCaption)) {
	caption = "Keyboard configuration";
	draggable = 1;
}

draw_set_font(set_font("Console"));

captions = [
	"Up", "Left", "Down", "Right",
	"Open inventory", "Pick up", "Cycle item left",
	"Cycle item right", "Shoot", "Reload",
	"Grenade throw", "Pause", "Toggle night vision", "Change shooting mode",
	"Prone", "Show attachments", "Select bot", "Command bot",
	"Open buy menu",
	"Open console", "Knife light attack", "Knife heavy attack", "Use item",
	"Scope", "Show scoreboard", "Take hostage", "Defuse bomb", "Open door",
	"Bot info", "Run", "Walk", "Open terminal", "Take bot",
];

var count = array_length(captions);
var rows = ceil(count / 2);

for(i = 0;i < rows;i ++){
	var key_index = i >= KEY.DropWeapon ? i + 1 : i;

	with(zui_create(pos_x, pos_y + i*text_height, objUILabel)){
		color = c_white;
		caption = other.captions[other.i];
	}

	with(zui_create(pos_x + gap, pos_y + i*text_height - text_height/3, objUIButton)){
		zui_set_anchor(0.5, 0);
		idx = key_index;
		caption = keycode_to_string(global.KeyBinds[| idx]);
		zui_set_width(min(max(string_width(caption), string_width(tr(string_replace_all(caption, " ", "_")))) * global.gui_scale, 128 * global.gui_scale));
		zui_set_height(16 * global.gui_scale);
	
	    callback = function(){
	        oKeyboardTab.waiting_keybind = true;
	        oKeyboardTab.waiting_index = idx;
	        oKeyboardTab.waiting_button = id;
	        caption = "-";
	    };
	}

}

for(var k = 0; k < rows; k++){
    idx = k + rows;
    if(idx >= count){ break; }
	var key_index = idx >= KEY.DropWeapon ? idx + 1 : idx;

    with(zui_create(pos_x + gap * 1.5, pos_y + k * text_height, objUILabel)){
        color = c_white;
        caption = other.captions[other.idx];
    }

    with(zui_create(pos_x + gap * 2.5, pos_y + k * text_height - text_height / 3, objUIButton)){
        zui_set_anchor(0.5, 0);
		idx = key_index;
        caption = keycode_to_string(global.KeyBinds[| idx]);
        zui_set_width(min(max(string_width(caption), string_width(tr(string_replace_all(caption, " ", "_")))) * global.gui_scale, 128 * global.gui_scale));
        zui_set_height(16 * global.gui_scale);
	    callback = function(){
	        oKeyboardTab.waiting_keybind = true;
	        oKeyboardTab.waiting_index = idx;
	        oKeyboardTab.waiting_button = id;
	        caption = "-";
	    };
    }
}

reset_callback = function(){
	oKeyboardTab.popup = ui_show_popup("Are you sure?", "Exit", "Yes", "No", 288 * global.gui_scale, 128 * global.gui_scale, popup_reset_callback_positive, -1);
}

popup_reset_callback_positive = function(){
	// přepiš keybindy na default
	ds_list_copy(global.KeyBinds, global.DefaultKeyBinds);

	// projdi všechny UI buttony v tomhle tabu a updatuj caption
	with(objUIButton){
		if(idx != -1){
		    caption = keycode_to_string(global.KeyBinds[| idx]);
		    zui_set_width(
		        min(max(string_width(caption), string_width(tr(string_replace_all(caption, " ", "_")))) * global.gui_scale, 128 * global.gui_scale)
		    );
		}
	}	
	
	with (oKeyboardTab.popup) {
		with (black){
			zui_destroy();
		}

		zui_destroy();
	}
}

with(zui_create(zui_get_width() * .5, zui_get_height() * .9, objUIButton)){
    zui_set_anchor(0.5, 0);
    zui_set_width(128 * global.gui_scale);
    zui_set_height(16 * global.gui_scale);
	caption = "Reset";
	callback = oKeyboardTab.reset_callback;
}






