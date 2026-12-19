/* NetworkManager - Create Event */
singleplayer_settings = network_capture_singleplayer_settings();
settings_restored = false;
enum PLAYER_FLAGS {
    GODMODE = 1,  // 0b00000001 1 << 0
    MOVING = 2, // 0b00000010 1 << 1
    RELOADING = 4,   // 0b00000100 1 << 2
	FLASHED = 8,
	PRONE = 16,
	THROWING_GRENADE = 32,
	PLANTING = 64,
	DEFUSING = 128,
	HEALING = 256,
	WALKING = 512,
	RUNNING = 1024,
	LAYING_MINE = 2048,
	EQUIPPING = 4096
}

enum DEFUSE_TARGET {
	NONE,
	BOMB,
	HOSTAGE
}

network_set_config(network_config_use_non_blocking_socket, true);
persistent = true;
network_type = network_socket_udp;
server_port = global.saved_server_port;
server_ip = variable_global_exists("saved_server_ip") ? global.saved_server_ip : "127.0.0.1";
max_clients = 4;
server_max_damage_per_hit = 500;
round_resolved = false;
team_bomb_bought = false;
last_inventory_snapshot = "";
pending_pickup = undefined;
next_round_at = -1; // Cas dalsiho kola v ms; -1 znamena, ze se neodpocitava.
global.healing = false;
global.random_spawn = false;
team_round_wins = array_create(TEAM.TERRORIST + 1, 0);
last_round_winner = TEAM.NONE;
last_round_menu_score = 0;
last_match_state_sequence = -1;
match_number = 0;
match_start_sequence = -1;
new_match_requested = false;
match_init_retry_at = 0;
match_init_pending = false;
last_tick_sequence = -1;
player_life_sequence = array_create(max_clients + 1, -1);

// Network state

is_server = false;
is_connected = false;
server_socket = -1;
client_socket = -1;
my_pid = -1;

// Client tracking (server only)
clients = ds_map_create();
client_timeout = ds_map_create();
timeout_threshold = 5000; // 5 seconds without heartbeat = disconnect
server_timeout_threshold = 5000;
server_response_warning_threshold = 1000;
last_server_packet_time = current_time;
server_disconnect_handled = false;

// Network buffers
send_buffer = buffer_create(1024, buffer_grow, 1);
receive_buffer = buffer_create(1024, buffer_grow, 1);

// tracking
player_states = ds_map_create();
projectiles_seen = ds_map_create(); // key = proj_id, val = true
player_stats = ds_map_create();
career_stat_keys = ["Bot_Kills", "Bot_Assists", "Bot_Deaths", "Bot_Headshots", "Bot_Headshot_hits", "Bot_Hit_shots", "Player_Kills", "Player_Assists", "Player_Deaths", "Player_Headshots", "Player_Headshot_hits", "Player_Hit_shots", "Other_Kills", "Other_Deaths", "Other_Assists"];
career_stat_totals = array_create(15, 0); // Kolik z tohoto zápasu už bylo přičteno do uložených statistik.
item_registry = ds_map_create();
destructible_states = ds_map_create();
bot_registry = ds_map_create();
bot_cleanup_parts = []; // Casti odstraneneho bota, ktere byly pri uklidu deaktivovane.
clear_round_corpses = false;
clear_round_items = false;
round_reset_sequence = 0;
bot_remove_sequences = ds_map_create();
next_bot_id = 256;
bot_roster = [];
bot_roster_sequence = -1;
bot_refresh_at = 0;
bot_request_at = 0;
bird_registry = ds_map_create();
grenade_registry = ds_map_create();
airplane_registry = ds_map_create();
item_pos_buffer = ds_list_create();
free_item_ids = -1;
free_bird_ids = -1;
free_grenade_ids = -1;
free_airplane_ids = -1;


// Packet types
enum PACKET {
    CONNECT_REQUEST,
    CONNECT_ACCEPT,
    DISCONNECT,
    PROJECTILE_SPAWN,
    OBJECT_SYNC,
    HEARTBEAT,
    TICK_UPDATE,
	EQUIP_SYNC,
	HIT,
	WEAPON_SYNC,
	INIT,
	REQUEST_INIT,
	WEATHER_SYNC,
	OBJECT_POS_SYNC,
	PLAYER_DEATH,
	PLAYER_RESPAWN,
	PING,
	BIRD_SYNC,
	GRENADE_SYNC,
	AIRPLANE_SYNC,
	STATS_SYNC,
	ROUND_END,
	BOMB_SYNC,
	ITEM_USE_SYNC,
	HOSTAGE_SYNC,
	ITEM_ACTION_SYNC,
	MACHINE_GUN_SYNC,
	SUDO_SYNC,
	LASER_SYNC,
	BUY_ITEM,
	MATCH_STATE,
	TEAM_SELECT,
	BOT_SYNC,
	RATING,
	MATCH_FINISHED_ACK
}

enum MACHINE_GUN_SYNC_ACTION {
	REQUEST_MOUNT,
	REQUEST_DISMOUNT,
	STATE,
	AMMO
}

enum BOMB_SYNC_ACTION {
	REQUEST_PLANT,
	PLANTED
}

enum HOSTAGE_SYNC_ACTION {
	TAKEN,
	DAMAGE,
	STATE
}

enum GRENADE_SYNC_ACTION {
	REQUEST_SPAWN,
	SPAWN,
	EXPLODE,
	MOLOTOV_STATE,
	MINE_STATE,
	REQUEST_MINE,
	REMOVE,
	PROJECTILE_EXPLODE,
	ROSTER
}

enum AIRPLANE_SYNC_ACTION {
	SPAWN,
	UPDATE,
	DESTROY,
	BOMB_SPAWN,
	BOMB_EXPLODE,
	REQUEST_DAMAGE
}

equipment_sync = false;
weapon_sync = false;
send_rate = 1/30; // Send updates 30 times per second
send_timer = 0;
accum_server = 0;   //  TICK_UPDATE serveru
hb_client    = 0;   // heartbeat of client
projectile_cleanup_timer = 0;
last_item_use_id = -1;
item_use_resync_timer = 0;
item_use_resync_interval = 2;
pending_buy_item = ITEM.None;
pending_buy_id = 0;
next_buy_id = 0;
pending_buy_timer = 0;

/// ping
ping_interval = 1;  // how often to measure latency
ping_timer = 0;
ping_ms = 0;
stats_sync_timer = 0;
stats_sync_interval = .25;
match_state_sync_timer = 0;
game_win_diamond_granted = false;
final_rating_roster = [];
rating_match_started = current_time;
molotov_sync_timer = 0;
molotov_sync_interval = .5;
ping_send_time = 0;

// Sequence numbers for packet ordering
send_sequence = 0;
receive_sequences = ds_map_create();

// Prediction and reconciliation
//client_input_buffer = ds_list_create();
//last_processed_input = 0;
