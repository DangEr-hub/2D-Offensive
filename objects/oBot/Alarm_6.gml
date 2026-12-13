/// @description Check if ChasingObject is still available
if (network_visual_only) exit;
alarm[6] = check_chasing_timer;
chasing_available = check_if_available(ChasingObject);
if(!chasing_available && ChasingObjectSpotted){
	FacingX = last_seen_x + random_range(-128, 128) * clamp(rank_less, .5, 1.5);
	FacingY = last_seen_y + random_range(-128, 128) * clamp(rank_less, .5, 1.5);
}















// Hearing gives an uncertain location, never direct sight through obstacles.
if (!chasing_available && bot_target_is_enemy(ChasingObject)
&& ChasingObject.object_index != oTank && ChasingObject.Moving) {
	var target_running = ChasingObject.object_index == oPlayer && ChasingObject.running;
	if ((ChasingObject.walking || target_running)
	&& point_distance(x, y, ChasingObject.x, ChasingObject.y) <= min(ChasingDistance, target_running ? 768 : 384)
	&& percent_chance(clamp((target_running ? 55 : 15) * rank_boost, 5, 90))) {
		ChasingObjectSpot(chasing_time);
		var hearing_error = 192 * clamp(rank_less, .5, 1.5);
		last_seen_x = ChasingObject.x + random_range(-hearing_error, hearing_error);
		last_seen_y = ChasingObject.y + random_range(-hearing_error, hearing_error);
		FacingX = last_seen_x;
		FacingY = last_seen_y;
	}
}
