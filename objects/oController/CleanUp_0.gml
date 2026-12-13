/// @description Insert description here
// You can write your code in this editor
if (surface_exists(menu_background_surface)) surface_free(menu_background_surface);
if (surface_exists(surf_horizontal)) surface_free(surf_horizontal);
if (surface_exists(surf_vertical)) surface_free(surf_vertical);
menu_background_surface = -1;
surf_horizontal = -1;
surf_vertical = -1;

with(objZUIMain){
	zui_destroy();
}


