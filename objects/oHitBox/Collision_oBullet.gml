// The owner may only be deactivated outside the camera; keep its hitbox alive.
if (!instance_exists(MainObject)) exit;
if (IS_NET && MainObject.object_index == oPlayer && MainObject.stats.Team == TEAM.NONE) exit;

var server_hostage_projectile = IS_NET
	&& instance_exists(oNetworkManager)
	&& oNetworkManager.is_server
	&& (MainObject.object_index == oHostage || MainObject.object_index == oBot
		|| other.stats.Object_index == oBot);

if(other.is_remote == false || server_hostage_projectile){
	if(other.stats.Object != MainObject || other.stats.Tracer_image == 2){
		var target_is_prone = (MainObject.object_index == oPlayer
			&& MainObject.moving_state == STATES_PLAYER.prone_state)
			|| (MainObject.object_index == oBot
			&& MainObject.State == STATES.Prone);
		if(other.hideable_col && (target_is_prone || other.shooter_prone)){
			instance_destroy(other);
			exit;
		}

		if (MainObject.object_index == oHostage) {
			hit_living_object(MainObject, image_index, other, ITEM.None, ITEM.None, ITEM.None, other.x, other.y);
			instance_destroy(other);
			exit;
		}
		var ObjectArmourID = global.Inventory[# OtherSlot.Armour, INDEX.slot_id];
		var ObjectHelmetID = global.Inventory[# OtherSlot.Helmet, INDEX.slot_id];
		var ObjectShieldID = global.Inventory[# OtherSlot.Shield, INDEX.slot_id];
		if(MainObject.object_index != oPlayer){ ///Pokud to neni hitbox hrace
			ObjectArmourID = MainObject.ArmourID;
			ObjectHelmetID = MainObject.HelmetID;
			ObjectShieldID = MainObject.ShieldID;
			MainObject.enemy_aimpunch_direction = point_direction(other.stats.Starting_x, other.stats.Starting_y, other.x, other.y);

			var attacker = other.stats.Object;
			if (MainObject.object_index == oBot
			&& instance_exists(attacker)
			&& variable_instance_exists(attacker, "stats")
			&& is_struct(attacker.stats)
			&& variable_struct_exists(attacker.stats, "Team")
			&& variable_struct_exists(attacker.stats, "Health_points")
			&& attacker.stats.Team != MainObject.stats.Team
			&& attacker.stats.Health_points > 0) {
				MainObject.ChasingObject = attacker;
			}
		}
		hit_living_object(MainObject, image_index, other, ObjectArmourID, ObjectHelmetID, ObjectShieldID, other.x, other.y);
		instance_destroy(other);
	}
}

