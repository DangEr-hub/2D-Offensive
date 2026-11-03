/// @description  console_toggle(console)
/// @param console
function console_toggle(argument0) {
	c = argument0;
	keyboard_string = "";

	if !c[? "active"]{
	    console_selection_clear(c);
	    c[? "active"] = true;
	}else{
	    console_selection_clear(c);
	    c[? "active"] = false;
	    c[? "select"] = 0;
	    c[? "string"] = "";
	    c[? "string_pos"] = 1;
	}





}
