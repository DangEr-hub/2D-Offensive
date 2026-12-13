occluder = undefined;
transparent = false;
hideable = false;draw_trace = true;
if(object_index != oMachineGunFloor && object_index != oTankTrap){
	occluder        = new BulbStaticOccluder(oLightRenderer.lighting);
	occluder.x      = x;
	occluder.y      = y;
	occluder.xscale = image_xscale;
	occluder.yscale = image_yscale;
	occluder.angle  = image_angle;

	var _l = -0.5*sprite_get_width(sprite_index);
	var _t = -0.5*sprite_get_height(sprite_index);
	var _r =  0.5*sprite_get_width(sprite_index);
	var _b =  0.5*sprite_get_height(sprite_index);

	if ((image_angle != 0) || (image_xscale != 1) || (image_yscale != 1)){
	    //If this instance has been rotated or stretched in the room editor, add every side as an occluder
	    //Use clockwise definitions!
	    occluder.AddEdge(_l, _t,   _r, _t); //Top
	    occluder.AddEdge(_r, _t,   _r, _b); //Right
	    occluder.AddEdge(_r, _b,   _l, _b); //Bottom
	    occluder.AddEdge(_l, _b,   _l, _t); //Left
	}
	else
	{
	    //If this instance is axis-aligned and non-stretched, only add shadow casting sides if they're external
	    //Use clockwise definitions!
	    if (!position_meeting(x, y - 32, oParentTile)) occluder.AddEdge(_l, _t,   _r, _t); //Top
	    if (!position_meeting(x + 32, y, oParentTile)) occluder.AddEdge(_r, _t,   _r, _b); //Right
	    if (!position_meeting(x, y + 32, oParentTile)) occluder.AddEdge(_r, _b,   _l, _b); //Bottom
	    if (!position_meeting(x - 32, y, oParentTile)) occluder.AddEdge(_l, _b,   _l, _t); //Left
	}
}
Type = MATERIAL.CONCRETE;
visible = true;
impact_lines = ds_list_create();
max_lines = 16;
// Jen casti tanku potrebuji vlastni surface s otisky strel.
if (object_index == oTank || object_index == oTankTop) {
    impact_surface = -1;
    impact_marks = [];
    impact_dirty = true;
    impact_frame = -1;
}
