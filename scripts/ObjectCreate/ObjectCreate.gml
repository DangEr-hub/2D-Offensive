function create_fog(xx, yy, radius, dir, spd, rot_spd, num, alpha, fade, time, moving = [0, 0, false]){
    // Velky kour musi stale vytvorit oSmokeTile pro pravidla viditelnosti.
    if (!global.draw_fog && radius < 96) return noone;
	if(instance_number(oFog) < MAX_FOG){
		var Fog = instance_create_layer(xx, yy, "OtherO", oFog);
		Fog.moving = moving[2];
		Fog.moving_x = moving[0];
		Fog.moving_y = moving[1];
		with(Fog){
			smoke_setup(radius, dir, spd, rot_spd, num, alpha, fade, time * global.time_step);	
		}
		return Fog;
	}
	
	return noone;
}

function point_in_grenade_smoke(pos_x, pos_y){
	var smoke_count = instance_number(oSmokeTile);
	for(var i = 0; i < smoke_count; i++){
		var smoke = instance_find(oSmokeTile, i);
		if(position_meeting(pos_x, pos_y, smoke)){
			return true;
		}
	}
	return false;
}


function create_grenade(PositionX, PositionY, ID, GrenadeSpeed, TargetX, TargetY, ItemID, ObjectType = id, ThrowMoveX = XSpeed, ThrowMoveY = YSpeed){
	if(IS_NET && instance_exists(oNetworkManager) && !oNetworkManager.is_server && oNetworkManager.is_connected){
		send_grenade_spawn_request(ID, GrenadeSpeed, TargetX, TargetY, ItemID, ThrowMoveX, ThrowMoveY);
		return noone;
	}

	var owner_id = -1;
	if(instance_exists(ObjectType) && variable_instance_exists(ObjectType, "network_id")){
		owner_id = ObjectType.network_id;
	}

	GrenadeDirX = dcos(point_direction(PositionX, PositionY, TargetX, TargetY)) * GrenadeSpeed;
	GrenadeDirY = -dsin(point_direction(PositionX, PositionY, TargetX, TargetY)) * GrenadeSpeed;
	DotProduct = dot_product(ThrowMoveX, ThrowMoveY, GrenadeDirX, GrenadeDirY);
	GrenadeObject = instance_create_depth(PositionX, PositionY, depth + 1, oGrenade);
	GrenadeObject.stats = {
		Object_index: ObjectType.object_index,
		Owner_name: ObjectType.stats.Name,
		Speed: max(GrenadeSpeed * global.time_step + (DotProduct * .05), 1),
		Object: ObjectType,
		Item_id: ItemID,
		Owner_id: owner_id,
		Direction: point_direction(PositionX, PositionY, TargetX, TargetY)
	};
	GrenadeObject.image_index = ID;
	GrenadeObject.Visible = ObjectType == global.local_player; // Vlastni granat vidime hned, i mimo FOV.

	if(IS_NET && instance_exists(oNetworkManager) && oNetworkManager.is_server){
		GrenadeObject.network_id = compute_grenade_network_id();
		GrenadeObject.network_owner_pid = owner_id >= 0 ? owner_id : 65535;
		GrenadeObject.network_authority = true;
		GrenadeObject.network_visual_only = false;
		GrenadeObject.grenade_explosion_broadcasted = false;

		if(ObjectType.object_index == oPlayer){
			GrenadeObject.network_owner_pid = ObjectType.network_id;
		}

		ds_map_set(oNetworkManager.grenade_registry, GrenadeObject.network_id, GrenadeObject);
		server_grenade_spawn_broadcast(GrenadeObject);
	}

	return GrenadeObject;
}

function create_molotov_impact(PositionX, PositionY, Damage, ObjectType, ItemID, OwnerName = "Noone", OwnerID = -1, CanDamage = true, NetworkID = -1, InitialAge = 0){
	var impact = instance_create_layer(PositionX, PositionY, "ItemsO", oMolotovImpact);
	var object_index_value = -1;
	if(instance_exists(ObjectType)){
		object_index_value = ObjectType.object_index;
	}

	impact.can_damage = CanDamage;
	impact.network_id = NetworkID;
	impact.age = max(0, InitialAge);
	impact.stats = {
		Damage: Damage,
		Starting_x: PositionX,
		Starting_y: PositionY,
		Object: ObjectType,
		Item_id: ItemID,
		Penetration_damage: 0,
		Tracer_image: 4,
		Object_index: object_index_value,
		Owner_name: OwnerName,
		Owner_id: OwnerID
	};

	return impact;
}

// Jen staticky otisk: zadny cekajici objekt ani opozdeny rozlet.
function queue_particle_stain(stain) {
	if (!global.DrawParticles || !instance_exists(oParticleSurface)) return;
	with (oParticleSurface) {
		if (array_length(pending_particle_stains) >= 128) return;
		var nearby_stains = 0;
		for (var stain_index = 0; stain_index < array_length(pending_particle_stains); stain_index++) {
			var pending_stain = pending_particle_stains[stain_index];
			// Krev, nabojnice a zasobniky si navzajem nevycerpaji mistni limit.
			if (pending_stain.sprite == stain.sprite
			&& point_distance(stain.pos_x, stain.pos_y, pending_stain.pos_x, pending_stain.pos_y) <= 64) nearby_stains++;
		}
		if (nearby_stains >= 8) return;
		array_push(pending_particle_stains, stain);
	}
}

function particle_create(Number, Friction, Angle, Sprite, Speed, AngleRandomness, Dir, ImageSpeed, CanStay, CanBounce, ImageIndex, pos, Alpha = 1, FadeAwayTime = 1, BlendColor = c_white, scale = 1){
	// Treti prvek pozice je volitelna viditelnost; [x, y] znamena viditelny partikl.
	var particle_visible = true;
	if (array_length(pos) > 2) particle_visible = pos[2];
	if (!particle_visible) {
		if (CanStay) {
			repeat (min(Number, 3)) {
				queue_particle_stain({
					pos_x: pos[0] + random_range(-12, 12),
					pos_y: pos[1] + random_range(-12, 12),
					sprite: Sprite,
					frame: ImageIndex,
					image_xscale: scale,
					image_yscale: scale,
					image_angle: Angle,
					image_blend: BlendColor,
					image_alpha: Alpha
				});
			}
		}
		return noone;
	}
	var created_particle = noone;
	if(global.DrawParticles == true){
		repeat(Number){
			created_particle = instance_create_layer(pos[0], pos[1], "ItemsO", oParticle);
			with(created_particle){
				sprite_index = Sprite;
				image_blend = BlendColor;
				image_angle = Angle;
				fric = Friction;
				image_speed = ImageSpeed * global.time_step;
				Stay = CanStay;
				Bounce = CanBounce;
				image_index = ImageIndex;
				alpha = Alpha;
				FadeAwayTimer = FadeAwayTime * global.time_step;
				image_xscale = scale;
				image_yscale = scale;
				motion_add(Dir + AngleRandomness, Speed * global.time_step);
			}
		}
	}
	return created_particle;
}

// Efekt potvrzeného přebití vzdáleného hráče; lokální hráč používá svůj stávající efekt.
function create_remote_reload_particle(actor, item_id){
	if (!instance_exists(actor) || !actor.is_remote || actor.stats.Health_points <= 0) return;
	if (item_id <= ITEM.None || item_id >= ITEM.Total || item_id == ITEM.Javelin) return;
	if (global.ItemIndex[# item_id, ITEMSTATS.BaseDurability] == 1) return;
	particle_create(1, 0.75, random(360), spr_AmmoType, random_range(10, 30),
		random_range(-90, 90),
		point_direction(actor.x, actor.y, actor.x + lengthdir_x(35, actor.RotationAngle - 90), actor.y + lengthdir_y(40, actor.RotationAngle - 90)),
		0, true, true, global.ItemIndex[# item_id, ITEMSTATS.AmmoSpriteID], [actor.x, actor.y, actor.Visible]);
}

function create_wall_debris(particle_number, pos_x, pos_y, impact_color, impact_dir, can_stay){
	if(!global.DrawParticles) return;
	repeat(particle_number){
		particle_create(1, .8, random(360), choose(spr_WallParticle, spr_WallParticle2),
			random_range(5, 10), random_range(-90, 90), impact_dir,
			1, can_stay, false, 0, [pos_x, pos_y], 1, 5, impact_color);
	}
}

function explosion_create(ShrapnelNumber, pos, ExplosionDamage, Destroy, ObjectType, Id, ShrapnelInaccuracy = 2, ExplosionDistance = max(power(ExplosionDamage / 10, 2), 256), Attribution = undefined, scale = 1){
	if (IS_NET && !oNetworkManager.is_server) {
		if (Destroy) instance_destroy(id);
		return;
	}
	if (IS_NET && object_index != oGrenade && object_index != oLandMine) {
		var projectile_id = variable_instance_exists(id, "bullet_network_id") && image_index == 1 ? bullet_network_id : -1;
		server_explosion_visual_broadcast(projectile_id, pos[0], pos[1], Id, ExplosionDamage, variable_struct_exists(stats, "Owner_id") ? stats.Owner_id : -1);
	}
	
	Explosion = instance_create_depth(pos[0], pos[1], -99, oExplosion);
	Explosion.ExplosionPower = min(ExplosionDamage / 10, 2);
	Explosion.image_xscale = scale;
	Explosion.image_yscale = scale;
	Explosion.Angle = random(360);	
	Explosion.ExplosionWidth = bbox_right - bbox_left;
	Explosion.ExplosionHeight = bbox_bottom - bbox_top;
	Explosion.LightObject = new BulbLight(oLightRenderer.lighting, sLight128, 0, pos[0], pos[1]);
	Explosion.LightObject.blend = c_orange;
	Explosion.LightObject.xscale = ExplosionDamage/10;
	Explosion.LightObject.yscale = ExplosionDamage/10;

	play_sound(pos[0], pos[1], snd_Explosion, Explosion, 100, 2500, .75);
	var attribution_object_index = stats.Object_index;
	var attribution_owner_name = stats.Owner_name;
	var attribution_owner_id = variable_struct_exists(stats, "Owner_id") ? stats.Owner_id : -1;
	if (is_struct(Attribution)) {
		attribution_object_index = Attribution.object_index;
		attribution_owner_name = Attribution.owner_name;
		attribution_owner_id = Attribution.owner_id;
	}

	for(i=0;i<ShrapnelNumber;i++){
		var shrapnel = create_bullet_tracer(
			[random_range(pos[0] - Explosion.ExplosionWidth/2 * Explosion.ExplosionPower, pos[0] + Explosion.ExplosionWidth/2 * Explosion.ExplosionPower), 
			random_range(pos[1] - Explosion.ExplosionHeight/2 * Explosion.ExplosionPower, pos[1] + Explosion.ExplosionHeight/2 * Explosion.ExplosionPower)],
			[pos[0] + lengthdir_x(ExplosionDistance, i * (360/ShrapnelNumber)),
			pos[1] + lengthdir_y(ExplosionDistance, i * (360/ShrapnelNumber))],
			2,
			[
				Id,
				i * (360/ShrapnelNumber),
				BULLET_SPEED * global.time_step,
				ExplosionDistance,
			],
			ObjectType,
			ExplosionDamage,
			attribution_object_index,
			[attribution_owner_name, false],
			noone,
			[pos[0], pos[1]],
			false,
			[true, false],
			[-1, -1],
			true
		);
		if (instance_exists(shrapnel)) {
			shrapnel.stats.Owner_id = attribution_owner_id;
		}
	}
	if(global.DrawParticles && instance_exists(oParticleSystem)){
		create_fog(pos[0], pos[1], clamp(random_range(ExplosionDamage, 1.5*ExplosionDamage), 50, 75), random(360), 0.1, random_range(.1, .5), 
			clamp(round(ExplosionDamage/10), 5, 7.5), 
			clamp(ExplosionDamage/250, .5, .9), 
			clamp(ExplosionDamage/250, .1, .75), 2 * game_get_speed(gamespeed_fps)
		);
		
		part_particles_create(global.ParticleSystem, pos[0], pos[1], oParticleSystem.ember_particle, ShrapnelNumber*2);
	}
	
	
	
	if(Destroy == true){
		instance_destroy(id);
	}
}

function landmine_create(PositionX, PositionY, ItemID, ObjectType = id){
	if (IS_NET && !oNetworkManager.is_server) {
		with (oNetworkManager) {
			buffer_seek(send_buffer, buffer_seek_start, 0);
			buffer_write(send_buffer, buffer_u8, PACKET.GRENADE_SYNC);
			buffer_write(send_buffer, buffer_u32, send_sequence++);
			buffer_write(send_buffer, buffer_u8, GRENADE_SYNC_ACTION.REQUEST_MINE);
			buffer_write(send_buffer, buffer_u16, ItemID);
			network_send_udp(client_socket, server_ip, server_port, send_buffer, buffer_tell(send_buffer));
		}
		return noone;
	}
	LandMine = instance_create_layer(PositionX, PositionY, "ItemsO", oLandMine);
	LandMine.ImageIndex = global.ItemIndex[#ItemID, ITEMSTATS.BulletCasingID];
	LandMine.image_index = LandMine.ImageIndex;
	LandMine.Visible = ObjectType == global.local_player; // Vlastni mina neceka na vstup do FOV.
	LandMine.stats = {
		Owner_name: ObjectType.stats.Name,
		Object: ObjectType,
		Item_id: ItemID,
		Object_index: ObjectType.object_index,
		Owner_id: IS_NET ? ObjectType.network_id : -1
	};
	return LandMine;
}

























