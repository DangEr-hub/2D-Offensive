//Draws the legs on the player
if (Visible && instance_exists(Object) && Object.Visible && Object.visible && 
 (!variable_struct_exists(Object.stats, "Health_points") || (variable_struct_exists(Object.stats, "Health_points") && Object.stats.Health_points > 0))) {
	draw_sprite_ext(spr_ObjectLegs,image_index,Object.x,Object.y,image_xscale,image_yscale,image_angle,image_blend,image_alpha);
}
