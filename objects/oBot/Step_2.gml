/// @description Movement
/* End step */
if (network_visual_only || (IS_NET && oNetworkManager.round_resolved)) exit;
if(stats.Health_points <= 0){
	InaccuracyXSpeed = 0;
	InaccuracyYSpeed = 0;
	exit;
}

InaccuracyXSpeed = XSpeed;
InaccuracyYSpeed = YSpeed;
var hasLegs = instance_exists(Legs);
if(XSpeed == 0 && YSpeed == 0){
	if(hasLegs){
		Legs.image_speed = 0;
	}
	exit;
}
var movement_start_x = x;
var movement_start_y = y;

// --------------------
// Y AXIS (hybrid move)
// --------------------
var ys = YSpeed * global.time_step;
if(ys != 0){
	var ystep = sign(ys);
	// try full move
	if(!place_meeting(x, y + ys, oParentTile)){
		y += ys;

	}else{
		repeat(abs(ys)){
			// slopes only if blocked
			if(place_meeting(x, y + ystep, oParentTile)){
				if(!place_meeting(x - 1, y + ystep, oParentTile)){
					x -= 1;

				}else if(!place_meeting(x + 1, y + ystep, oParentTile)){
					x += 1;

				}
			}

			if(!place_meeting(x, y + ystep, oParentTile)){
				y += ystep;

			}else{
				YSpeed = 0;
				break;
			}
		}
	}
}

// --------------------
// X AXIS (hybrid move)
// --------------------
var xs = XSpeed * global.time_step;
if(xs != 0){
	var xstep = sign(xs);

	// try full move
	if(!place_meeting(x + xs, y, oParentTile)){
		x += xs;

	}else{
		repeat(abs(xs)){
			// slopes only if blocked
			if(place_meeting(x + xstep, y, oParentTile)){
				if(!place_meeting(x + xstep, y - 1, oParentTile)){
					y -= 1;

				}else if(!place_meeting(x + xstep, y + 1, oParentTile)){
					y += 1;

				}
			}

			if(!place_meeting(x + xstep, y, oParentTile)){
				x += xstep;

			}else{
				XSpeed = 0;
				break;
			}
		}
	}
}

// Hitboxes can be deactivated independently near the camera boundary.
var movement_children = [HeadHB, BodyHB, ArmHB, LegHB, Weapon];
for (var child_index = 0; child_index < array_length(movement_children); child_index++) {
	var child_instance = movement_children[child_index];
	if (!instance_exists(child_instance)) continue;
	child_instance.x += x - movement_start_x;
	child_instance.y += y - movement_start_y;
}

// Match the animation speed to the bot's final movement after collisions.
if(hasLegs){
	Legs.image_speed = XSpeed == 0 && YSpeed == 0
		? 0
		: (walking ? WALK_SPD * Legs.spd : 1.0 * Legs.spd) * global.time_step;
}

// --------------------
// Stay away from walls
// --------------------
if(place_meeting(x + 1, y, oParentTile)){
	MoveTime = random_range(9, 18);
	MoveDirection = 180 + random_range(-45, 45);
}else if(place_meeting(x - 1, y, oParentTile)){
	MoveTime = random_range(9, 18);
	MoveDirection = 0 + random_range(-45, 45);
}else if(place_meeting(x, y - 1, oParentTile)){
	MoveTime = random_range(9, 18);
	MoveDirection = 270 + random_range(-45, 45);
}else if(place_meeting(x, y + 1, oParentTile)){
	MoveTime = random_range(9, 18);
	MoveDirection = 90 + random_range(-45, 45);
}

bot_update_shield();
