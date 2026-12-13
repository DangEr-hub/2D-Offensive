/// @description Insert description here
// You can write your code in this editors
sprite_index = spr_TankBase;


if(tile_only){
	sprite_index = spr_TankTile;
}else{
	top_part = instance_create_depth(x, y, depth - 1, oTankTop);	
}

// Alarm bezi az po creation codu roomky, kde se nastavuje main_dir.
if (!tile_only) {
    main_dir = ((main_dir mod 360) + 360) mod 360;
    dir = main_dir;
    // Podvozek i vez maji ve spritu predek smerem dolu.
    RotationAngle = (main_dir + 90) mod 360;
    image_angle = RotationAngle;
    start_angle = image_angle;
}














