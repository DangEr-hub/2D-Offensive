// Jeden vysledek stisku pro Step i Draw GUI. Drzeni tlacitka se nefiltruje.
var now_ms = current_time;
for (var i = 0; i < array_length(mouse_buttons); i++) {
	var button = mouse_buttons[i];
	var raw_pressed = mouse_check_button_pressed(button);
	mouse_pressed[button] = raw_pressed && now_ms >= mouse_next_press_ms[button];
	// Odskok muze vzniknout pri stisku i pri pusteni.
	if (raw_pressed || mouse_check_button_released(button)) {
		mouse_next_press_ms[button] = now_ms + MOUSE_DEBOUNCE_MS;
	}
}
