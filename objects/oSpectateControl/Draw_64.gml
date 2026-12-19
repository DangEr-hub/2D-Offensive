if(!instance_exists(oDraw) || !oDraw.spectating || !instance_exists(oDraw.spectate_target)) exit;
if(oDraw.spectate_target.object_index != oBot || oDraw.spectate_target.stats.Health_points <= 0
|| oDraw.spectate_target.stats.Team != global.local_player.stats.Team) exit;
if (IS_NET ? oNetworkManager.round_resolved : (global.player_stats.Lifes > 0 || (instance_exists(oGameController) && oGameController.round_ended))) exit;

draw_set_font(set_font("GUI_small"));
var take_prompt = tr("Take") + " - [" + keycode_to_string(global.KeyBinds[| KEY.TakeBot]) + "]";
draw_text_outlined(round(global.GuiW * .5 - string_width(take_prompt) * .5),
	round(global.GuiH * .9), take_prompt, c_white, c_black, 1);
