if(alpha_value < 1){
	alpha_value += ALPHA_SPEED;
}
if (variable_instance_exists(id, "buy_menu_lock") && buy_menu_lock) {
	zui_set_visible(item_buy_locked(item_variable));
}


