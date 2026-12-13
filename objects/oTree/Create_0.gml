event_inherited();

//image_yscale = random_range(0.9, 1);
//image_xscale = image_yscale;
image_angle = random(360);
Visible = true;
Type = MATERIAL.WOOD;
image_speed = 0;
time_modifier = random_range(250.0, 300.0);
amplitude = random_range(1, 2.5);
strength = random_range(1.5, 2.5);

//image_index = irandom(3);

if(global.MapID == MAP.Desert || global.MapID == MAP.DesertMP){
	image_index = irandom_range(1, 3);
}





