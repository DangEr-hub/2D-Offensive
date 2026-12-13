image_speed = 0;
//image_angle = random(360);
//image_xscale = random_range(1, 2);
//image_yscale = image_xscale;
time_modifier = random_range(50, 100);
amplitude = random_range(1, 2.5);
strength = random_range(1.5, 2.5);

image_index = irandom(1);

if(global.MapID == MAP.Desert || global.MapID == MAP.DesertMP){
	image_index = 1;
}



