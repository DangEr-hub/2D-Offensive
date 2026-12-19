function rd_weight(rd){
	return 1 / (1 + rd);
}

function eggy_weight(ep_diff, rd_player, rd_enemy) {
    var alpha = 1 / (1 + exp(-ep_diff / 10));
    return alpha * rd_weight(rd_player) + (1 - alpha) * rd_weight(rd_enemy);
}

function calculate_probability(player_ep, enemy_ep, rd_player, rd_enemy) {
	var ep_diff = player_ep - enemy_ep;
    var weight = -eggy_weight(ep_diff, rd_player, rd_enemy);
    var rd_diff = rd_player - rd_enemy;
    var offset = RD_OFFSET;
    var scale = 1;

    if ((abs(rd_diff) <= offset && rd_player < offset) || rd_enemy < offset) {
        scale = (ep_diff > 0) ? 0.75 : 1.0;
    } else if (rd_diff < 0) {
        scale = (ep_diff > 0) ? 1.5 : 1.0;
    }

    return 1 / (1 + power(exp(1), weight * ep_diff * scale));
}

function calculate_games_information(rd_enemy, expected_results){
	var information_sum = 0;
	for(var i = 0; i < TRACKING_PERIOD; i ++){
		var prob_win = expected_results[i];
		if (prob_win < 0) continue;
		information_sum += rd_weight(rd_enemy[i]) * prob_win * (1 - prob_win);
	}
	
	return information_sum;
}

function set_current_enemy(){
	for(var i = 0; i < TRACKING_PERIOD; i++){
		if(global.game_struct.Enemy_ep[i] == -1){
			global.game_struct.Enemy_ep[i] = get_enemy_ep(global.game_struct.Single_ep, global.game_struct.Single_rd);
			global.game_struct.Enemy_rd[i] = get_enemy_rd(global.game_struct.Single_rd);
		}else if(global.game_struct.Enemy_rd[i] < 0){
			global.game_struct.Enemy_rd[i] = get_enemy_rd(global.game_struct.Single_rd);
		}
	}
}

function game_struct_create(){
	var return_struct = {
		"Previous_ep": convert_to_eggy_scale(MIN_EP),
		"Playing_time_per_round": array_create(MAX_ROUNDS + 1, 0),
		"Predictive_volatility": PLAYER_STARTING_VOLATILITY,
		"Game_volatility": array_create(TRACKING_PERIOD, PLAYER_STARTING_VOLATILITY),
		"Single_ep": convert_to_eggy_scale(MIN_EP), // Eggy scale
		"Current_game": 1,
		"Current_round": 1,
		"Rounds_win": 0,
		"Rounds_lost": 0,
		"Match_kills": 0,
		"Match_assists": 0,
		"Match_deaths": 0,
		"Played_games": 0,
		"Winned_rounds": array_create(TRACKING_PERIOD, 0),
		"Lost_rounds": array_create(TRACKING_PERIOD, 0),
		"Won_games": 0,
		"Lost_games": 0,
		"Tied_games": 0,
		"Single_rd": convert_to_eggy_scale(RD_START, true), // Eggy scale
		"Kills_per_round": array_create(MAX_ROUNDS + 1, 0),
		"Headshots_per_round": array_create(MAX_ROUNDS + 1, 0),
		"Recent_results": array_create(TRACKING_PERIOD, -1),
		"Expected_results_single": array_create(TRACKING_PERIOD, -1),
		"Enemy_ep": array_create(TRACKING_PERIOD, -1),
		"Enemy_rd": array_create(TRACKING_PERIOD, 0),
		"Multi_ep": convert_to_eggy_scale(MIN_EP),
		"Multi_rd": convert_to_eggy_scale(RD_START, true),
		"Enemy_player_ep": array_create(TRACKING_PERIOD, -1),
		"Enemy_player_rd": array_create(TRACKING_PERIOD, -1),
		"Expected_results_multi": array_create(TRACKING_PERIOD, -1),
		"Multi_history": {
			Previous_ep: convert_to_eggy_scale(MIN_EP),
			Current_game: 0,
			Played_games: 0,
			Won_games: 0,
			Lost_games: 0,
			Tied_games: 0,
			Predictive_volatility: PLAYER_STARTING_VOLATILITY,
			Recent_results: array_create(TRACKING_PERIOD, -1),
			Game_volatility: array_create(TRACKING_PERIOD, PLAYER_STARTING_VOLATILITY),
			Winned_rounds: array_create(TRACKING_PERIOD, 0),
			Lost_rounds: array_create(TRACKING_PERIOD, 0)
		},
		"Win_streak": array_create(2, 0),
		"Loss_streak": array_create(2, 0)
	}

	for(var i = 0; i < TRACKING_PERIOD; i++){
		return_struct.Enemy_ep[i] = get_enemy_ep(return_struct.Single_ep, return_struct.Single_rd);
		return_struct.Enemy_rd[i] = get_enemy_rd(return_struct.Single_rd);
	}
	
	return return_struct;
}

function map_init(Map){
	global.healing = !IS_NET;
	// Nový zápas počká na výběr týmu hráčem.
	global.game_struct.Match_kills = 0;
	global.game_struct.Match_assists = 0;
	global.game_struct.Match_deaths = 0;
	global.MapID = Map;
	if(global.player_stats.Player_team != TEAM.NONE) init_bot_db(Map);
	if(global.map_rounds[Map][2] == -1){
		global.map_rounds[Map][2] = global.game_struct.Enemy_ep[global.game_struct.Current_game];
	}
	if(global.map_rounds[Map][0] != -1){
		global.game_struct.Rounds_win = global.map_rounds[Map][0];
		global.game_struct.Rounds_lost = global.map_rounds[Map][1];
	}
}

function clear_player_statistics(total_rounds){
	global.player_stats.Money = ROUND_STARTING_MONEY;
	global.map_rounds[global.MapID][0] = -1;
	global.map_rounds[global.MapID][1] = -1;
	global.game_struct.Rounds_win = 0;
	global.game_struct.Rounds_lost = 0;
	global.game_struct.Current_round = 1;
	global.game_struct.Win_streak = array_create(2, 0);
	global.game_struct.Loss_streak = array_create(2, 0);
	global.player_stats.Player_team = TEAM.NONE;
	global.player_character_seed = irandom(2147483646);
	global.BotMatchStats = [];
	for(var i=0;i<total_rounds;i++){
		global.game_struct.Headshots_per_round[i] = 0;
		global.game_struct.Kills_per_round[i] = 0;
		global.game_struct.Playing_time_per_round[i] = 0;
	}
}

function reset_player_door_keys(){
	global.player_stats.Gold = false;
	global.player_stats.Magenta = false;
	global.player_stats.Red = false;
	global.player_stats.Aqua = false;
	global.player_stats.Green = false;
	global.player_stats.Gray = false;
	global.player_stats.White = false;
}

function reset_singleplayer_game(){
	global.game_struct.Rounds_win = 0;
	global.game_struct.Rounds_lost = 0;
	global.game_struct.Current_round = 1;
	global.game_struct.Match_kills = 0;
	global.game_struct.Match_assists = 0;
	global.game_struct.Match_deaths = 0;
	global.player_stats.Player_team = TEAM.NONE;
	global.player_character_seed = irandom(2147483646);
	global.player_stats.Money = ROUND_STARTING_MONEY;
	ds_grid_clear(global.Inventory, 0);
	ds_grid_clear(global.MouseSlot, 0);

	reset_player_door_keys();

	for(var i = 0; i < MAX_ROUNDS + 1; i++){
		global.game_struct.Headshots_per_round[i] = 0;
		global.game_struct.Kills_per_round[i] = 0;
		global.game_struct.Playing_time_per_round[i] = 0;
	}

	for(var map = 0; map < MAP.Total; map++){
		for(var value = 0; value < array_length(global.map_rounds[map]); value++){
			global.map_rounds[map][value] = -1;
		}
	}

	global.game_struct.Loss_streak = array_create(2, 0);
	global.game_struct.Win_streak = array_create(2, 0);
	global.BotMatchStats = [];
	global.bomb_planted = false;
	global.bomb_timer = 0;
	global.bomb_planter_pid = -1;
	global.ranked_game = false;

	save_game();
}

function clear_tracking_period(is_net = false){
	var game = global.game_struct;
	var history = is_net ? game.Multi_history : game;
	history.Recent_results = array_create(TRACKING_PERIOD, -1);
	if (is_net) {
		game.Expected_results_multi = array_create(TRACKING_PERIOD, -1);
	} else {
		game.Expected_results_single = array_create(TRACKING_PERIOD, -1);
		game.Enemy_ep = array_create(TRACKING_PERIOD, -1);
		game.Enemy_rd = array_create(TRACKING_PERIOD, -1);
	}
}

function calculate_volatility(local_volatility_array, predictive_volatility, local_volatility_weights_array){	
	local_volatility = average(local_volatility_array, true, true, local_volatility_weights_array);
	return sqrt(local_volatility + power(predictive_volatility, 2));
}

function update_eggy_rating_system(game_result, map, is_net = false, roster = []){
	var game = global.game_struct;
	var history = is_net ? game.Multi_history : game;
	var own_ep = is_net ? game.Multi_ep : game.Single_ep;
	var own_rd = is_net ? game.Multi_rd : game.Single_rd;
	var probability_ep = own_ep;
	var probability_rd = own_rd;
	var opponent_ep = 0;
	var opponent_rd = 0;
	var expected_results = is_net ? game.Expected_results_multi : game.Expected_results_single;
	var won_rounds = game.Rounds_win;
	var lost_rounds = game.Rounds_lost;
	var kills_by_round = game.Kills_per_round;
	var headshots_by_round = game.Headshots_per_round;
	var match_kills = -1;
	var match_headshots = -1;

	if (is_net) {
		var local_record = undefined;
		for (var i = 0; i < array_length(roster); i++) {
			if (roster[i].pid == oNetworkManager.my_pid) local_record = roster[i];
		}
		if (is_undefined(local_record)) return false;
		var own_weight = 0;
		var own_team_weight = 0;
		won_rounds = 0;
		lost_rounds = 0;
		kills_by_round = array_create(MAX_ROUNDS + 1, 0);
		headshots_by_round = array_create(MAX_ROUNDS + 1, 0);
		for (var i = 0; i < array_length(roster); i++) {
			var record = roster[i];
			if (record.pid != oNetworkManager.my_pid) continue;
			own_weight += record.weight;
			if (record.team == local_record.team) own_team_weight += record.weight;
			won_rounds += record.weight * oNetworkManager.team_round_wins[record.team];
			lost_rounds += record.weight * oNetworkManager.team_round_wins[record.team == TEAM.POLICE ? TEAM.TERRORIST : TEAM.POLICE];
			for (var round_index = 0; round_index < array_length(record.kills); round_index++) {
				kills_by_round[round_index] += record.kills[round_index];
				headshots_by_round[round_index] += record.headshots[round_index];
			}
		}
		if (own_weight <= 0) return false;
		won_rounds /= own_weight;
		lost_rounds /= own_weight;
		var team_share = own_team_weight / own_weight;
		game_result = calculate_game_result(won_rounds, lost_rounds);
		if (abs(game_result - 0.5) < 0.000001) game_result = 0.5;
	}

	// Výsledek patří do statistik i bez soupeřícího hráče pro výpočet ratingu.
	history.Played_games++;
	if (game_result < 0.5) history.Lost_games++;
	else if (game_result == 0.5) history.Tied_games++;
	else history.Won_games++;

	if (is_net) {
		var ally_ep = [];
		var ally_rd = [];
		var ally_weights = [];
		var enemy_ep = [];
		var enemy_rd = [];
		var enemy_weights = [];
		var participant_kills = array_create(array_length(roster), -1);
		var participant_headshots = array_create(array_length(roster), 0);
		match_kills = [];
		match_headshots = [];
		for (var i = 0; i < array_length(roster); i++) {
			var record = roster[i];
			if (record.weight <= 0) continue;
			if (record.team == local_record.team) {
				array_push(ally_ep, record.ep * record.weight);
				array_push(ally_rd, record.rd);
				array_push(ally_weights, record.weight);
			} else {
				array_push(enemy_ep, record.ep * record.weight);
				array_push(enemy_rd, record.rd);
				array_push(enemy_weights, record.weight);
			}
			participant_kills[record.participant] = max(0, participant_kills[record.participant]) + sum(record.kills);
			participant_headshots[record.participant] += sum(record.headshots);
		}
		for (var i = 0; i < array_length(participant_kills); i++) {
			if (participant_kills[i] < 0) continue;
			array_push(match_kills, participant_kills[i]);
			array_push(match_headshots, participant_headshots[i]);
		}
		if (array_length(enemy_ep) == 0 || array_length(ally_ep) == 0) return false;
		var ally_strength = sum(ally_ep);
		var enemy_strength = sum(enemy_ep);
		var ally_uncertainty = calculate_team_rd(ally_rd, ally_weights);
		var enemy_uncertainty = calculate_team_rd(enemy_rd, enemy_weights);
		probability_ep = ally_strength * team_share + enemy_strength * (1 - team_share);
		opponent_ep = enemy_strength * team_share + ally_strength * (1 - team_share);
		probability_rd = ally_uncertainty * team_share + enemy_uncertainty * (1 - team_share);
		opponent_rd = enemy_uncertainty * team_share + ally_uncertainty * (1 - team_share);
		game.Enemy_player_ep = array_shift_left(game.Enemy_player_ep, opponent_ep);
		game.Enemy_player_rd = array_shift_left(game.Enemy_player_rd, opponent_rd);
	} else {
		opponent_ep = game.Enemy_ep[game.Current_game];
		opponent_rd = game.Enemy_rd[game.Current_game];
	}

	var expected_result = calculate_probability(probability_ep, opponent_ep, probability_rd, opponent_rd);
	var game_volatility = calculate_game_volatility(headshots_by_round, kills_by_round, round(won_rounds + lost_rounds));
	history.Recent_results = array_shift_left(history.Recent_results, game_result);
	expected_results = array_shift_left(expected_results, expected_result);
	if (is_net) game.Expected_results_multi = expected_results;
	else game.Expected_results_single = expected_results;
	history.Game_volatility = array_shift_left(history.Game_volatility, game_volatility);
	history.Winned_rounds = array_shift_left(history.Winned_rounds, won_rounds);
	history.Lost_rounds = array_shift_left(history.Lost_rounds, lost_rounds);

	var period_completed = history.Current_game + 1 >= TRACKING_PERIOD;
	if (period_completed) {
		history.Predictive_volatility = calculate_predictive_volatility(history.Recent_results, expected_results);
		var played_rounds = array_create(TRACKING_PERIOD, 0);
		for (var i = 0; i < TRACKING_PERIOD; i++) {
			played_rounds[i] = history.Winned_rounds[i] + history.Lost_rounds[i];
		}
		var volatility = calculate_volatility(history.Game_volatility, history.Predictive_volatility, played_rounds);
		own_rd = calculate_new_rd(own_rd, volatility, is_net ? game.Enemy_player_rd : game.Enemy_rd, expected_results);
		history.Current_game = 0;
		clear_tracking_period(is_net);
	} else {
		history.Current_game++;
	}

	var ep_change = calculate_ep_change(expected_result, game_result, sum(kills_by_round), sum(headshots_by_round),
		is_net ? probability_ep : own_ep, own_rd, opponent_ep, opponent_rd, map, match_kills, match_headshots);
	history.Previous_ep = own_ep;
	if (is_net) {
		game.Multi_ep = max(0, own_ep + ep_change);
		game.Multi_rd = own_rd;
	} else {
		game.Single_ep = max(0, own_ep + ep_change);
		game.Single_rd = own_rd;
		if (period_completed) set_current_enemy();
	}
	return true;
}

function ers_player_rank(is_net = undefined){
	is_net = is_net ?? IS_NET;
	var game = global.game_struct;
	var played_games = is_net ? game.Multi_history.Played_games : game.Played_games;
	return played_games >= TRACKING_PERIOD / 2 ? get_rank(is_net ? game.Multi_ep : game.Single_ep) : RankType.Unranked;
}

function get_enemy_ep(player_ep, player_rd){
	return max(random_range(max(player_ep - player_rd*2, 0), player_ep + player_rd*2), 0);	
}

function get_enemy_rd(player_rd){
	return max(random_range(player_rd * .5, (player_rd * 2.0)), 0);	
}

function convert_to_eggy_scale(ep, rd = false) {
	if(rd == false){
		return (ep - MIN_EP) / ES_MODIFIER;
	}
	
	return (ep / ES_MODIFIER);
}

function convert_back(eggy_ep, rd = false) {
	if(rd == false){
		return (eggy_ep * ES_MODIFIER + MIN_EP);
	}
	
	return (eggy_ep * ES_MODIFIER);
}

function std(array){
	var avg = average(array);
	var sum_array = 0;
	var n = array_length(array);
	if (n <= 1) return 0;
	
	for(var i = 0;i<n;i++){
		sum_array += power(array[i] - avg, 2);
	}
	
	return sqrt(sum_array/(n-1));
}

function calculate_new_rd(old_rd, volatility, enemy_rds, expected_results){
	var _rd = sqrt(power(old_rd, 2) + power(volatility, 2));
	var games_information = calculate_games_information(enemy_rds, expected_results);
	
	var new_rd = 1/sqrt(1/power(_rd, 2) + games_information);
	
	return new_rd;
}

function calculate_team_ep(enemy_ep, enemy_rd){
	var ep_sum = 0;
	var rd_sum = 0
	
	for(var i = 0; i < array_length(enemy_ep); i ++){
		ep_sum += (enemy_ep[i]/power(max(enemy_rd[i], .001), 2));
		rd_sum += (1/power(max(enemy_rd[i], .001), 2));
	}
	
	var ep_opponent = ep_sum/rd_sum;
	return ep_opponent;
}

function ep_diff_modifier(rd, ep_diff) {
    var uncertainty_factor = rd_weight(rd);
    var sigmoid_component = 1 / (1 + exp(-ep_diff * 0.5));
    return sigmoid_component * uncertainty_factor * 0.5;
}

function calculate_team_rd(rd, weights = undefined){
	if (is_array(weights)) {
		var total_weight = sum(weights);
		var mean_rd = 0;
		for (var i = 0; i < array_length(rd); i++) mean_rd += rd[i] * weights[i];
		mean_rd /= total_weight;
		var variance = 0;
		for (var i = 0; i < array_length(rd); i++) variance += sqr(rd[i] - mean_rd) * weights[i];
		return mean_rd + .5 * sqrt(variance / total_weight);
	}
	return average(rd) + 0.5 * std(rd);
}

function calculate_ep_change(prob_win, game_result, your_kills, your_hs, A_ep, A_rd, B_ep, B_rd, map, team_kills = -1, team_hs = -1) {
	// Remíza nemá automaticky udělovat kladnou odměnu jako výhra.
	if (game_result == 0.5) return 0;
	
   #region Statistics modifier
	var kill_weight = 0.05;
    var headshot_weight = 0.1;	
	
	var average_kills = is_array(team_kills) ? average(team_kills) : get_average_kills(map);
	var average_hs = is_array(team_hs) ? average(team_hs)
		: get_average_headshots(A_ep, average_kills * .1, average_kills, convert_to_eggy_scale(GLOBAL_MASTER_EP));

	var kill_ratio = get_performance_ratio(your_kills, average_kills);
	var headshot_ratio = get_performance_ratio(your_hs, average_hs);
    var kill_modifier = kill_ratio * kill_weight;
    var headshot_modifier = headshot_ratio * headshot_weight;
    var statistics_modifier = kill_modifier + headshot_modifier;
	#endregion
	
	#region EP difference modifier
	var B_eggy_points = B_ep;
	var B_rating_d = B_rd;
	var A_eggy_points = A_ep;
	var A_rating_d = A_rd;
	
	// Pokud je A stats.Team, vypočti jejich EP na základě jejich RD
	if(is_array(A_ep) && is_array(A_rd)){
		A_eggy_points = calculate_team_ep(A_ep, A_rd);
	}
	
	// Pokud je B stats.Team, vypočti jejich EP na základě jejich RD
	if(is_array(B_ep) && is_array(B_rd)){
		B_eggy_points = calculate_team_ep(B_ep, B_rd);
		B_rating_d = calculate_team_rd(B_rd);
	}
	
	var ep_difference = B_eggy_points - A_eggy_points;
	var ep_modifier_diff = ep_diff_modifier(B_rating_d, ep_difference);
	#endregion
	
	#region Game result modifier	
	var result_sign = (game_result >= 0.5) ? 1 : -1;
	var result_effect = (game_result < 0.5)
	    ? prob_win       // čím větší šance byla → tím větší trest za prohru
	    : (1 - prob_win); // čím menší šance → tím větší odměna za výhru
	var game_result_change = result_sign * result_effect;
	#endregion
	
	#region RD modifier
	// Čím větší RD, tím větší odměna/penalizace, protože systém nemá tušení, kde hráč patří
	var rd_modifier = A_rating_d;
	#endregion
	
	var base_modifier = 1 + ep_modifier_diff + statistics_modifier;
	if(game_result < 0.5){
		base_modifier = 1 / (1 + ep_modifier_diff + statistics_modifier);
	}

if(!is_real(rd_modifier)){
    show_debug_message("rd_modifier is invalid: " + string(rd_modifier));
    show_debug_message("A_rd: " + string(A_rd));
    return 0;
}

    return game_result_change * base_modifier * rd_modifier;
}

function calculate_predictive_volatility(player_recent_results, player_recent_expected) {
	var valid_entries = 0;
    var sum_abs_diff = 0;
    var n = array_length(player_recent_results);
    
    for (var i = 0; i < n; i++) {
        if (player_recent_results[i] == -1 || player_recent_expected[i] == -1) {
            continue;
        }
        var diff = player_recent_results[i] - player_recent_expected[i];
        sum_abs_diff += power(diff, 2);
        valid_entries++;
    }
	
    var volatility = valid_entries > 0 ? sqrt(sum_abs_diff / valid_entries) : PLAYER_STARTING_VOLATILITY;
    return volatility;
}

/// @desc Calculate the performance ratio of a player compared to the average
function get_performance_ratio(player_stat, average_stat) {
    if (average_stat > 0) {
        return player_stat / average_stat;
    } else {
        return 1;
    }
}

/// @desc Get average kills based on the map
function get_average_kills(map) {
    var average_kills;
    if (map == MAP.Desert || map == MAP.DesertMP) {
        average_kills = 10 * MAX_ROUNDS;
    } else if (map == MAP.RainForest) {
        average_kills = 17 * MAX_ROUNDS;
    } else {
        average_kills = 10 * MAX_ROUNDS;
    }
    return average_kills;
}

/// @desc Estimate the average number of headshots for a given Ep using an exponential model
function get_average_headshots(player_ep, base_headshots, max_headshots, max_ep) {
    var normalized_ep = player_ep / max_ep;
    var growth_factor = (exp(normalized_ep * 10) - 1) / (exp(10) - 1);
    var average_headshots = base_headshots + growth_factor * (max_headshots - base_headshots);
    return average_headshots;
}

/// @desc Calculate local volatility
function calculate_game_volatility(headshots_per_round, kills_per_round, played_rounds) {
    var sum_headshot_variances = 0;
    var sum_kill_variances = 0;
    var valid_headshots = 0;
    var valid_kills = 0;

    // Calculate variance for headshots
	var hs = array_create(played_rounds, 0);
	array_copy(hs, 0, headshots_per_round, 0, played_rounds);
	var avg_hs = average(hs);
    for (var i = 0; i < array_length(headshots_per_round); i++) {
        if (i < played_rounds) {
            var diff_headshots = headshots_per_round[i] - avg_hs;
            sum_headshot_variances += power(diff_headshots, 2);
            valid_headshots++;
        }
    }

    // Calculate variance for kills
	var kills = array_create(played_rounds, 0);
	array_copy(kills, 0, kills_per_round, 0, played_rounds);
	var avg_kills = average(kills);
    for (var i = 0; i < array_length(kills_per_round); i++) {
        if (i < played_rounds) {
            var diff_kills = kills_per_round[i] - avg_kills;
            sum_kill_variances += power(diff_kills, 2);
            valid_kills++;
        }
    }

    // Calculate volatilities
    var headshot_volatility = valid_headshots > 1 ? sqrt(sum_headshot_variances / (valid_headshots - 1)) : PLAYER_STARTING_VOLATILITY;
    var kill_volatility = valid_kills > 1 ? sqrt(sum_kill_variances / (valid_kills - 1)) : PLAYER_STARTING_VOLATILITY;

    return (headshot_volatility + kill_volatility) / 2;
}

/// @desc Calculate the game result from 0 to 1 based on scores
function calculate_game_result(player_win_rounds, enemy_win_rounds) {
    var rounds_difference = player_win_rounds - enemy_win_rounds;	
	var game_result = 0.5 + (rounds_difference/(MAX_ROUNDS + 2));
	return game_result;
}

function round_end(round_result, winning_team = -1){
	with(oMortarMenu){
		zui_destroy();
	}

	var local_player = global.local_player;
	if ((winning_team != TEAM.POLICE && winning_team != TEAM.TERRORIST) && instance_exists(local_player)) {
		winning_team = round_result == "Win"
			? local_player.stats.Team
			: (local_player.stats.Team == TEAM.POLICE ? TEAM.TERRORIST : TEAM.POLICE);
	}

	if (IS_NET) {
		if (!oNetworkManager.is_server) return false;
		if (winning_team != TEAM.POLICE && winning_team != TEAM.TERRORIST) return false;
		if (oNetworkManager.round_resolved) return false;

		reset_player_door_keys();
		oNetworkManager.round_resolved = true;
		oNetworkManager.team_round_wins[winning_team]++;
		oNetworkManager.last_round_winner = winning_team;
		var completed_rounds = oNetworkManager.team_round_wins[TEAM.POLICE] + oNetworkManager.team_round_wins[TEAM.TERRORIST];
		var game_ended = oNetworkManager.team_round_wins[winning_team] >= (MAX_ROUNDS / 2 + 1);
		oNetworkManager.next_round_at = game_ended ? -1 : current_time + 10000;
		global.game_struct.Current_round = completed_rounds + (game_ended ? 0 : 1);

		if (instance_exists(local_player) && local_player.stats.Team != TEAM.NONE) {
			global.game_struct.Rounds_win = oNetworkManager.team_round_wins[local_player.stats.Team];
			var local_enemy_team = local_player.stats.Team == TEAM.POLICE ? TEAM.TERRORIST : TEAM.POLICE;
			global.game_struct.Rounds_lost = oNetworkManager.team_round_wins[local_enemy_team];
		}

		if (instance_exists(oGameController)) {
			oGameController.resolve_round(winning_team);
		}
		if (game_ended) server_finish_multiplayer_rating();

		if (instance_exists(oGameController) && instance_exists(local_player)) {
			oGameController.player_win = winning_team == local_player.stats.Team;
		}
		if (instance_exists(oDraw)) {
			oDraw.spectating = false;
			oDraw.spectate_target = noone;
			oDraw.GameEndMenu = game_ended;
			oDraw.RespawnMenu = true;
			reset_gui();

			if (game_ended && !oNetworkManager.game_win_diamond_granted) {
				if (instance_exists(local_player) && local_player.stats.Team == winning_team) {
					global.player_stats.Diamonds += global.game_struct.Rounds_win*2;
				}
				oNetworkManager.game_win_diamond_granted = true;
			}
		}

		server_send_interest_hostages();
		// Finální MATCH_STATE nese i data pro výpočet ratingu před otevřením menu.
		if (game_ended) save_game();
		else server_round_end_broadcast(winning_team);
		server_broadcast_match_state();
		camera_set_view_angle(CAM, 0);
		return true;
	}

	reset_player_door_keys();

	if (instance_exists(oGameController)) {
		oGameController.resolve_round(winning_team);
	}

	oGameController.round_ended = true;
	oGameController.player_win = round_result == "Win";
	camera_set_view_angle(CAM, 0);
	return true;
}

function RankStats(RankID, LessMod, BoostMod, RankName, MinElo){
	global.RankIndex[#RankID, RankStat.LessModifier] = LessMod;
	global.RankIndex[#RankID, RankStat.BoostModifier] = BoostMod;
	global.RankIndex[#RankID, RankStat.Name] = RankName;
	global.RankIndex[#RankID, RankStat.Ep] = MinElo;
}

function rank_database(){
	enum RankType{
		Unranked, 
		SilverI, SilverII, SilverIII, SilverIV, SilverMaster,
		GoldI, GoldII, GoldIII, GoldMaster,
		DiamondI, DiamondII, DiamondMaster,
		AssaultElite, AssaultMaster,
		VersatileMaster, SupremeMaster, GlobalMaster, Total
	}
	enum RankStat{
		LessModifier, BoostModifier, Name, Ep, Total
	}
	
	global.RankIndex = ds_grid_create(RankType.Total, RankStat.Total);
	ds_grid_clear(global.RankIndex, 0);

	RankStats(RankType.Unranked, 1.5, 0.7, "Unranked", SILVERI_EP);	
	RankStats(RankType.SilverI, 1.5, 0.7, "Silver_I", SILVERI_EP);	
	RankStats(RankType.SilverII, 1.45, 0.73, "Silver_II", SILVERII_EP);
	RankStats(RankType.SilverIII, 1.4, 0.75, "Silver_III", SILVERIII_EP);
	RankStats(RankType.SilverIV, 1.35, 0.78, "Silver_IV", SILVERIV_EP);
	RankStats(RankType.SilverMaster, 1.25, 0.83, "Silver_master", SILVER_MASTER_EP);
	
	RankStats(RankType.GoldI, 1.2, 0.85, "Gold_I", GOLDI_EP);
	RankStats(RankType.GoldII, 1.1, 0.89, "Gold_II", GOLDII_EP);
	RankStats(RankType.GoldIII, 1.05, 0.9, "Gold_III", GOLDIII_EP);
	RankStats(RankType.GoldMaster, 0.95, 0.95, "Gold_master", GOLD_MASTER_EP);
	
	RankStats(RankType.DiamondI, 0.85, 0.98, "Diamond_I", DIAMONDI_EP);
	RankStats(RankType.DiamondII, 0.8, 1.02, "Diamond_II", DIAMONDII_EP);
	RankStats(RankType.DiamondMaster, 0.7, 1.08, "Diamond_master", DIAMOND_MASTER_EP);
	
	RankStats(RankType.AssaultElite, 0.65, 1.1, "Assault_elite", ASSAULT_ELITE_EP);
	RankStats(RankType.AssaultMaster, 0.57, 1.15, "Assault_master", ASSAULT_MASTER_EP);
	
	RankStats(RankType.VersatileMaster, 0.53, 1.18, "Versatile_master", VERSATILE_MASTER_EP);
	RankStats(RankType.SupremeMaster, 0.5, 1.25, "Supreme_master", SUPREME_MASTER_EP);
	RankStats(RankType.GlobalMaster, 0.4, 1.35, "Global_master", GLOBAL_MASTER_EP);
}

function get_rank(ep){
	var highest_rank = -1;	
    for(var i = 0; i < RankType.Total; i++){
        if(convert_back(ep) >= global.RankIndex[#i, RankStat.Ep]){
            highest_rank = i;
        }
    }
    
    return highest_rank;
}

function get_rank_boost(ep){
	var highest_rank = -1;
	for(var i = 0; i < RankType.Total; i++){
        if(convert_back(ep) >= global.RankIndex[#i, RankStat.Ep]){
            highest_rank = i;
        }
    }
    
    return global.RankIndex[#highest_rank, RankStat.BoostModifier];
}

function get_rank_less(ep){
	var highest_rank = -1;
	for(var i = 0; i < RankType.Total; i++){
        if(convert_back(ep) >= global.RankIndex[#i, RankStat.Ep]){
            highest_rank = i;
        }
    }
    
    return global.RankIndex[#highest_rank, RankStat.LessModifier];
}
