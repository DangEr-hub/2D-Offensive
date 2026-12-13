/// @description Insert description here
// You can write your code in this editor
if (!Visible) exit;

var draw_hitbox = -1;
if (image_index <= HITBOX.HeadProne) {
	draw_hitbox = global.draw_head_hb;
} else if (image_index <= HITBOX.BodyProne) {
	draw_hitbox = global.draw_body_hb;
} else if (image_index <= HITBOX.ArmProneGrenade) {
	draw_hitbox = global.draw_arm_hb;
} else if (image_index <= HITBOX.LegProne_third) {
	draw_hitbox = global.draw_leg_hb;
}

if (draw_hitbox == -1) draw_hitbox = global.draw_other_models;
if (draw_hitbox) {
	draw_sprite_ext(sprite_index, image_index, x, y, image_xscale, image_yscale, image_angle, c_white, global.HitBoxAlpha);
}