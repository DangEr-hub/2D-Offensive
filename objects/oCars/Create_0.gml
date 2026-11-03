event_inherited();
// Pohyblivé auto potřebuje dynamický stín místo původního statického.
if (occluder != undefined) {
	var car_edges = occluder.vertexArray;
	occluder.Destroy();
	occluder = new BulbDynamicOccluder(oLightRenderer.lighting);
	occluder.vertexArray = car_edges;
	occluder.x = x;
	occluder.y = y;
	occluder.xscale = image_xscale;
	occluder.yscale = image_yscale;
	occluder.angle = image_angle;
}
image_speed = 0;
image_index = irandom(image_number - 1);

stains = [];
Type = MATERIAL.METAL;
car_velocity = 0;
relative_spd = 0.25;
max_spd = 10;
brake_spd = 0.1;
reflect_spd = 1.1; // x% aktualni rychlosti při odražení
bounce_timer = 0; // Krátce po nárazu nepřepisujeme odraz plynem.
bounce_turn = 0; // Úhlová rychlost náhodného natočení při odrazu.
impact_contact = undefined; // Diagnostika posledního kontaktu, bez surfaces a ds_* prostředků.

// Obvod masky vzorkujeme pouze při nárazu, v poloze, kterou kolize zamítla.
record_impact = function(test_x, test_y, test_angle, hit_tile) {
	if (!instance_exists(hit_tile)) return;
	if (is_struct(impact_contact) && current_time < impact_contact.next_check) return; // Netestujeme stále dokola při držení řízení proti zdi.
	var mask_sprite = mask_index == -1 ? sprite_index : mask_index;
	var mask_left = sprite_get_bbox_left(mask_sprite) - sprite_get_xoffset(mask_sprite);
	var mask_right = sprite_get_bbox_right(mask_sprite) - sprite_get_xoffset(mask_sprite);
	var mask_top = sprite_get_bbox_top(mask_sprite) - sprite_get_yoffset(mask_sprite);
	var mask_bottom = sprite_get_bbox_bottom(mask_sprite) - sprite_get_yoffset(mask_sprite);
	var angle_cos = dcos(test_angle);
	var angle_sin = dsin(test_angle);
	var contact_points = [];
	var sum_x = 0;
	var sum_y = 0;
	for (var edge_index = 0; edge_index < 4; edge_index++) {
		var horizontal_edge = edge_index < 2;
		var edge_length = horizontal_edge ? abs((mask_right - mask_left) * image_xscale) : abs((mask_bottom - mask_top) * image_yscale);
		var sample_count = clamp(ceil(edge_length / 8), 1, 64); // Zhruba jeden vzorek na 8 px; maximálně 65 na hranu.
		for (var sample_index = 0; sample_index <= sample_count; sample_index++) {
			var edge_fraction = sample_index / sample_count;
			var local_x = horizontal_edge ? lerp(mask_left, mask_right, edge_fraction) : (edge_index == 2 ? mask_left : mask_right);
			var local_y = horizontal_edge ? (edge_index == 0 ? mask_top : mask_bottom) : lerp(mask_top, mask_bottom, edge_fraction);
			// Lokální souřadnice masky převedeme do zamítnuté polohy auta v místnosti.
			var sample_x = test_x + local_x * image_xscale * angle_cos + local_y * image_yscale * angle_sin;
			var sample_y = test_y - local_x * image_xscale * angle_sin + local_y * image_yscale * angle_cos;
			// Malý kruh toleruje mezeru mezi vzorky; testujeme jen skutečně zasaženou překážku.
			if (collision_circle(sample_x, sample_y, 4, hit_tile, true, false) != noone) {
				array_push(contact_points, [local_x, local_y]);
				sum_x += local_x;
				sum_y += local_y;
			}
		}
	}
	var contact_count = array_length(contact_points);
	impact_contact = {
		points: contact_points,
		local_x: contact_count > 0 ? sum_x / contact_count : 0,
		local_y: contact_count > 0 ? sum_y / contact_count : 0,
		expires: current_time + 500, // Body zobrazíme půl sekundy a pak samy přestanou být vidět.
		next_check: current_time + 150
	};
};

// Metoda běží v kontextu auta, takže place_meeting testuje jeho masku a ignoruje auto samotné.
drive = function(car_throttle, car_steering) {

	var target_spd = max_spd * car_throttle * (car_throttle < 0 ? 0.5 : 1); // Couvání je poloviční; čas započítává až travel.

	if (bounce_timer > 0) {
		bounce_timer = max(0, bounce_timer - global.time_step);
		car_velocity = approach(car_velocity, 0, brake_spd * global.time_step); // Odraz postupně zpomaluje i bez kontaktu se zdí.
	}else if(keyboard_check(global.KeyBinds[| KEY.Brake])){
		car_velocity = approach(car_velocity, 0, brake_spd * global.time_step);
	}else{
		car_velocity = approach(car_velocity, target_spd, relative_spd * global.time_step);
	}

	var travel = car_velocity * global.time_step;
	var turn_amount = bounce_turn * global.time_step; // Natočení rozložíme do více kroků místo jednorázového skoku.
	bounce_turn = approach(bounce_turn, 0, 0.1 * global.time_step);
	var move_steps = max(1, ceil(abs(travel))); // Posun rozdělíme nejvýše na jeden pixel, aby neprošel tenkou zdí.
	var turn_threshold = max_spd * .25;
	if(abs(car_velocity) > turn_threshold){
		turn_amount += car_steering * 3 * global.time_step;
	}
	// Poloměr zahrnuje měřítko auta; roh se během jednoho kroku otáčení posune nejvýše přibližně o půl pixelu.
	var car_radius = point_distance(0, 0, sprite_width, sprite_height) * 0.5;
	var turn_steps = max(1, ceil(abs(degtorad(turn_amount)) * car_radius / 0.5));
	var turn_step = turn_amount / turn_steps;
	if (turn_amount != 0) repeat (turn_steps) {
		var previous_angle = image_angle;
		image_angle += turn_step; // Nejprve zkusíme skutečně natočit kolizní masku.
		var turn_tile = instance_place(x, y, oParentTile);
		if (turn_tile != noone) {
			record_impact(x, y, image_angle, turn_tile); // Zachytíme kontakt ještě před vrácením zakázaného úhlu.
			image_angle = previous_angle; // Zakázané natočení vrátíme, aby roh auta nezajel do zdi.
			bounce_turn = 0; // Natočení odrazu nesmí dál tlačit roh auta do překážky.
			break;
		}
	}

	// Posun odvozujeme až z úhlu, který prošel kolizní kontrolou.
	var move_x = lengthdir_x(travel / move_steps, image_angle);
	var move_y = lengthdir_y(travel / move_steps, image_angle);
	if (travel != 0) repeat (move_steps) {
		var hit_tile = instance_place(x + move_x, y + move_y, oParentTile);
		if (hit_tile != noone){
			if (bounce_timer <= 0) {
				record_impact(x + move_x, y + move_y, image_angle, hit_tile);
				car_velocity *= -reflect_spd; // Obrátíme rychlost; funguje také při nárazu během couvání.
				bounce_timer = 0.15 * game_get_speed(gamespeed_fps);
				bounce_turn = random_range(-1.5, 1.5) * clamp(abs(car_velocity) / max_spd, 0, 1); // Slabší náraz méně natočí auto.
			} else {
				car_velocity = 0; // Při dalším kontaktu během odrazu zastavíme, aby auto v rohu nekmitalo.
				bounce_turn = 0;
			}

			break;
		}

		x += move_x;
		y += move_y;
	}

	image_angle = (image_angle mod 360 + 360) mod 360; // Udržujeme úhel v rozsahu 0 až 360 stupňů.
};

