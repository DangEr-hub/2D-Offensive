if (!Visible) {
	var observer = global.local_player;
	if (instance_exists(oDraw) && oDraw.spectating && instance_exists(oDraw.spectate_target)) observer = oDraw.spectate_target;
	if (object_in_fov(observer)) Visible = true;
}

if (alpha_timer > -1) {
    alpha_timer -= global.time_step;
} else {
    image_alpha -= .05 * global.time_step;
    image_alpha = max(image_alpha, min_alpha);
}

if (network_visual_only) {
	if (explode) {
		image_timer = min(explosion_timer, image_timer + global.time_step);
		image_index = lerp(ImageIndex, ImageIndex + 3, image_timer / explosion_timer);
	}
	exit;
}

if (!explode) {
    explode = should_explode(oPlayer, stats.Object) || should_explode(oBot, stats.Object) || should_explode(oGrenade, stats.Object);
	if (explode && IS_NET) server_send_mine_state(id);
}

if(explode == true){
	if (image_timer < explosion_timer) {
	    image_timer += global.time_step;
	    var progress = image_timer / explosion_timer;
	    image_index = lerp(ImageIndex, ImageIndex + 3, progress);
	}else{
	    image_index = ImageIndex + 3;
		if (IS_NET) server_grenade_explosion_broadcast(id);
		explosion_create(
			global.ItemIndex[#stats.Item_id, ITEMSTATS.AmmoSpriteID],
			[x, y],
			global.ItemIndex[#stats.Item_id, ITEMSTATS.Damage],
			true,
			stats.Object,
			stats.Item_id
		);
	}
}
