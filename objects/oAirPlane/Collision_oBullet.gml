var dmg = round(other.stats.Damage * global.ItemIndex[# other.stats.Item_id, ITEMSTATS.PenetrationPower]);
var p_number = round(dmg/10);

if (IS_NET && !oNetworkManager.is_server) {
	send_airplane_damage_request(network_id, dmg, other.x, other.y);
	exit;
}

var previous_hp = stats.Health_points;
record_other_damage(id, dmg, other.stats.Owner_id, other.stats.Object);
play_sound(other.x, other.y, snd_BulletMetal);

if (global.DrawParticles && instance_exists(oParticleSystem)) {
    part_particles_create(global.ParticleSystem, other.x, other.y, oParticleSystem.Spark, p_number);
    part_particles_create(global.ParticleSystem, other.y, other.x, oParticleSystem.headshot_particle, p_number);
}

damage_indicator("-" + string(dmg), other.x, other.y, c_white, spr_Icons, ICON.health);

stats.Health_points = max(stats.Health_points - dmg, 0);
if (previous_hp > 0 && stats.Health_points <= 0) record_other_kill(id, other.stats.Owner_id, other.stats.Object);












