alpha_value = min(1, alpha_value + ALPHA_SPEED * 5);
for (var child_index = 0; child_index < array_length(__children); child_index++) {
	with (__children[child_index]) alpha_value = other.alpha_value;
}

if(!keyboard_check(global.KeyBinds[| KEY.Scoreboard])){
	zui_destroy();
}
