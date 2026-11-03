// Console state is global, but an open console must not carry into another room.
if (global.my_console[? "active"]) {
	console_toggle(global.my_console);
}
console_preset(global.my_console);





