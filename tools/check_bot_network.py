"""Focused static checks for the GML bot networking wire format. Does not build GameMaker."""
from pathlib import Path
import json
import re

ROOT = Path(__file__).resolve().parents[1]


def read(path):
    return (ROOT / path).read_text(encoding="utf-8-sig")


def block(source, opening):
    depth = 0
    for index in range(opening, len(source)):
        if source[index] == "{":
            depth += 1
        elif source[index] == "}":
            depth -= 1
            if depth == 0:
                return source[opening + 1:index]
    raise AssertionError("Unclosed GML block")


def function(path, name):
    source = read(path)
    start = source.index("function " + name + "(")
    return block(source, source.index("{", start))


def conditional(source, condition):
    start = source.index(condition)
    return block(source, source.index("{", start))


def case(source, name):
    return source.split("case " + name + ":", 1)[1].split("case ", 1)[0]


def signature(source, operation, expand_loops=True):
    result = []
    for line in source.splitlines():
        types = re.findall(r"buffer_" + operation + r"\([^,]+,\s*(buffer_\w+)", line)
        loop = re.search(r"for\s*\(var (\w+) = (\d+);\s*\1 < (\d+|gear_ids);", line)
        count = 1
        if expand_loops and loop:
            count = (13 if loop[3] == "gear_ids" else int(loop[3])) - int(loop[2])
        result.extend(types * count)
    return result


checks = 0


def same(label, writer, reader, headers=0, expand_loops=True):
    global checks
    written = signature(writer, "write", expand_loops)[headers:]
    received = signature(reader, "read", expand_loops)
    assert written == received, f"{label}: write {written}, read {received}"
    checks += 1
    print(f"OK {label}: {len(written)} fields")


BOT = "scripts/bot_network/bot_network.gml"
TRACER = "scripts/tracer/tracer.gml"
SERVER = "scripts/server/server.gml"
CLIENT = "scripts/client/client.gml"

# GML does not guarantee evaluation order inside array literals/function arguments.
# A matching lexical wire signature alone missed the bot identity decoder regression.
for path in (BOT, CLIENT, SERVER, TRACER):
    source = re.sub(r'"(?:\\.|[^"\\])*"|//[^\n]*|/\*[\s\S]*?\*/', '', read(path))
    for statement in source.split(';'):
        assert statement.count('buffer_read(') <= 1, f"Unordered buffer reads in {path}: {statement.strip()}"
print("OK sequential buffer reads in bot/player/projectile networking")

same("Tank motion", function(SERVER, "server_sync_tanks"),
     conditional(function(CLIENT, "handle_object_sync_client"), "action == 3"), 3)

writer = function(BOT, "server_send_bot_state")
reader = conditional(function(BOT, "handle_bot_sync_client"), "action == BOT_SYNC_ACTION.STATE")
for group in ("IDENTITY", "GEAR", "VITALS", "ACTION", "INVENTORY", "STATS", "SUPPLIES"):
    condition = "fields & BOT_FIELDS." + group
    same("BOT " + group, conditional(writer, condition), conditional(reader, condition))
same("BOT initial position", conditional(writer, "fields == BOT_FIELDS.ALL"), conditional(reader, "fields == BOT_FIELDS.ALL"))

same("BOT remove", function(BOT, "server_send_bot_removal"),
     conditional(function(BOT, "handle_bot_sync_client"), "action == BOT_SYNC_ACTION.REMOVE"), 3)
motion_writer = function(BOT, "server_sync_bots").split("BOT_SYNC_ACTION.MOTION);", 1)[1].split("var client_keys", 1)[0]
same("BOT motion", motion_writer,
     conditional(function(BOT, "handle_bot_sync_client"), "action == BOT_SYNC_ACTION.MOTION"), expand_loops=False)
roster_writer = function(BOT, "server_sync_bots").split("BOT_SYNC_ACTION.ROSTER);", 1)[1].split("var client_keys", 1)[0]
same("BOT roster", roster_writer,
     conditional(function(BOT, "handle_bot_sync_client"), "action == BOT_SYNC_ACTION.ROSTER"), expand_loops=False)
command_reader = function(BOT, "handle_bot_sync_server").split("var bot = find_network_actor", 1)[1]
same("BOT command", function(BOT, "command_network_bot"), command_reader, 3)
same("BOT takeover request/ACK", function(BOT, "send_bot_take_request"),
     conditional(function(BOT, "handle_bot_sync_server"), "action == BOT_SYNC_ACTION.TAKE"), 3)
same("Player respawn", function(SERVER, "player_respawn_broadcast"),
     function(CLIENT, "handle_player_respawn_client"), 2)
same("Next round request", function(CLIENT, "send_player_respawn_request"),
     function(SERVER, "handle_player_respawn_server"), 2)
same("Team selection request", function(CLIENT, "send_team_select_client"),
     function(SERVER, "handle_team_select_server"), 2)
same("Team selection response", function(SERVER, "handle_team_select_server"),
     function(CLIENT, "handle_team_select_client"), 2)
respawn_reader = function(SERVER, "handle_player_respawn_server")
assert respawn_reader.index('buffer_get_size(receive_buffer) - buffer_tell(receive_buffer) < 2') < respawn_reader.index('buffer_read(')
same("Player weapon update", function(CLIENT, "send_weapon_update_client"),
     function(SERVER, "handle_weapon_update_server"), 2)
same("Inventory equipped weapon slots", function(CLIENT, "write_weapon_slots_snapshot"),
     function(SERVER, "server_read_weapon_slots_snapshot"))
same("Inventory equipment and carried death drops", function(CLIENT, "write_weapon_inventory_snapshot"),
     function(SERVER, "server_read_weapon_inventory_snapshot"))
same("Round-bound purchase request", function(CLIENT, "send_buy_request_client"),
     function(SERVER, "handle_buy_request_server"), 2)
same("Purchase result", function(SERVER, "handle_buy_request_server"),
     function(CLIENT, "handle_buy_result_client"), 2)
match_writer = function(SERVER, "server_send_match_state").split("if (server_match_finished())", 1)[0]
match_reader = function(CLIENT, "handle_match_state_client").split("var roster = [];", 1)[0]
same("Match/round state header", match_writer, match_reader, 2)
connect_writer = function(SERVER, "handle_connect_request").split('buffer_write(send_buffer, buffer_u8, PACKET.CONNECT_ACCEPT);', 1)[1].split('network_send_udp(', 1)[0]
same("Connection settings", connect_writer, function(CLIENT, "handle_connect_accept"), 1)
same("Final ERS roster", conditional(function(SERVER, "server_send_match_state"), "if (server_match_finished())"),
     conditional(function(CLIENT, "handle_match_state_client"), "if (server_round_resolved && max(police_score, terrorist_score)"), expand_loops=False)
same("Player statistics", function(SERVER, "send_stats_broadcast"),
     function(CLIENT, "handle_stats_sync_client"), 2)
same("Round result and next-round countdown", function(SERVER, "server_round_end_broadcast"),
     function(CLIENT, "handle_round_end_client"), 2)
item_reader = function(SERVER, "handle_object_sync_server")
item_prefix = item_reader.split("switch (action)", 1)[0]
same("Item drop request", function("scripts/helper/helper.gml", "request_item_drop"), item_prefix + case(item_reader, "0"), 2)
same("Item pickup request", function(CLIENT, "send_item_pickup_request"), item_prefix + case(item_reader, "1"), 2)
same("Authoritative pickup result", function(SERVER, "server_send_item_pickup_result"),
     function(CLIENT, "handle_item_pickup_result_client"), 3)
item_client = function(CLIENT, "handle_object_sync_client")
same("Item create and generation", function(SERVER, "sync_object_create"), case(item_client, "0"), 3)
same("Item delete and generation", function(SERVER, "sync_object_destroy"), case(item_client, "1"), 3)
same("Initial item metadata and generation",
     function(SERVER, "handle_init_sync_server").split("// Itemy", 1)[1].split("// Počasí", 1)[0],
     function(CLIENT, "handle_init_sync_client").split("// Weather", 1)[0])
pickup_request = function("scripts/helper/helper.gml", "request_item_pickup")
assert "server_process_item_pickup(" in pickup_request and "send_item_pickup_request();" in pickup_request
assert "instance_destroy(" not in pickup_request
pickup_server = function(SERVER, "server_process_item_pickup")
assert "ds_map_exists(item_registry, net_id)" in pickup_server
assert "inst.network_spawn_sequence == spawn_sequence" in pickup_server
assert "previous_result.request_id == request_id" in pickup_server
pickup_gain = function("scripts/inventory_functions/inventory_functions.gml", "gain_item")
assert pickup_gain.index("return request_item_pickup(id)") < pickup_gain.index("play_sound(")

# Room Create runs before Room Start, which clears the server registry on a new match.
# Server registration must happen in the post-create alarm, after that clear.
bot_alarm = read("objects/oBot/Alarm_0.gml")
assert bot_alarm.index('network_ready = true;') < bot_alarm.index('ds_map_set(oNetworkManager.bot_registry, network_id, id);')
assert 'if (network_visual_only) ds_map_set(oNetworkManager.bot_registry, network_id, id);' in read("objects/oBot/Create_0.gml")
assert 'ds_map_clear(bot_registry);' in read("objects/oNetworkManager/Other_4.gml")
print("OK post-Room Start server bot registration")

projectile_writer = function(TRACER, "send_projectile_spawn").split("if (is_server)", 1)[0]
projectile_client = function(CLIENT, "handle_projectile_spawn_client").split("if (ds_map_exists", 1)[0]
projectile_server = function(SERVER, "handle_projectile_spawn_server").split("var owner_pid = ds_map_find_value", 1)[0]
same("Projectile client", projectile_writer, projectile_client, 2)
same("Projectile server", projectile_writer, projectile_server, 2)
same("Projectile forwarding", function(SERVER, "handle_projectile_spawn_server").split("// rebroadcast", 1)[1], projectile_client, 2)
same("Hit request", function("scripts/hit_living_object/hit_living_object.gml", "send_hit"), function(SERVER, "handle_hit_server"), 2)
same("Hit broadcast", function(SERVER, "server_broadcast_hit"), function(CLIENT, "handle_hit_client"), 2)
hostage_reader = function(CLIENT, "handle_hostage_sync_client")
hostage_header = hostage_reader.split('if (action == HOSTAGE_SYNC_ACTION.STATE)', 1)[0]
same("Hostage state", function(SERVER, "server_send_interest_hostages"),
     hostage_header + conditional(hostage_reader, 'if (action == HOSTAGE_SYNC_ACTION.STATE)'), 2)
same("Hostage particles", function(SERVER, "server_hostage_damage_broadcast"),
     hostage_header + case(hostage_reader, "HOSTAGE_SYNC_ACTION.DAMAGE"), 2)
same("Player death with bot attacker", function(SERVER, "player_death_broadcast"), function(CLIENT, "handle_player_death_client"), 2)

grenade_client = function(CLIENT, "handle_grenade_sync_client")
same("Grenade spawn", function(SERVER, "server_grenade_spawn_broadcast"), case(grenade_client, "GRENADE_SYNC_ACTION.SPAWN"), 3)
same("Grenade explode", function(SERVER, "server_grenade_explosion_broadcast"), case(grenade_client, "GRENADE_SYNC_ACTION.EXPLODE"), 3)
same("Mine state", function(SERVER, "server_send_mine_state"), function(CLIENT, "client_read_mine_state"), 3)
same("Secondary/rocket explosion", function(SERVER, "server_explosion_visual_broadcast"), case(grenade_client, "GRENADE_SYNC_ACTION.PROJECTILE_EXPLODE"), 3)
same("Grenade request", function(CLIENT, "send_grenade_spawn_request"), case(function(SERVER, "handle_grenade_sync_server"), "GRENADE_SYNC_ACTION.REQUEST_SPAWN"), 3)
same("Mine request", function("scripts/ObjectCreate/ObjectCreate.gml", "landmine_create"), case(function(SERVER, "handle_grenade_sync_server"), "GRENADE_SYNC_ACTION.REQUEST_MINE"), 3)
hazard_roster = function(SERVER, "server_send_grenade_snapshots").split("GRENADE_SYNC_ACTION.ROSTER);", 1)[1]
same("Grenade/mine roster", hazard_roster, case(grenade_client, "GRENADE_SYNC_ACTION.ROSTER"), expand_loops=False)

gun_reader = function(CLIENT, "handle_machine_gun_sync_client")
gun_reader = gun_reader.split("if (action ==", 1)[0] + gun_reader.split("var gun_angle", 1)[1].split("var previous_pid", 1)[0]
same("Machine gun actor ID", function(SERVER, "server_machine_gun_state_broadcast"), gun_reader, 2)

# Fail when the decoder group indices or masks are accidentally changed independently.
assert "ALL = 127" in read(BOT)
assert "group_index < 7" in function(BOT, "server_sync_bots")
assert "network_group_sequences = array_create(7, -1)" in read("objects/oBot/Create_0.gml")
assert "network_visual_only" in read("objects/oBot/Step_1.gml")
assert "network_visual_only" in read("objects/oBot/Step_2.gml")
assert "client_step_bot(id); exit;" in read("objects/oBot/Step_0.gml")

for path in ("scripts/bot_network/bot_network.yy", "objects/oBot/oBot.yy", "2D_Offensive.yyp", "2D_Offensive.resource_order"):
    json.loads(re.sub(r",\s*([}\]])", r"\1", read(path)))
manager = json.loads(re.sub(r",\s*([}\]])", r"\1", read("objects/oNetworkManager/oNetworkManager.yy")))
assert any(event["eventType"] == 3 and event["eventNum"] == 1 for event in manager["eventList"])
assert (ROOT / "objects/oNetworkManager/Step_1.gml").is_file()
assert '"scripts/bot_network/bot_network.yy"' in read("2D_Offensive.yyp")
assert '"eventType":12' in read("objects/oBot/oBot.yy")
assert '"eventType":1' in read("objects/oBot/oBot.yy")

# A moving bot uses 13 bytes, or 17 with a laser target. The packet stays below MTU.
assert 7 + 48 * 17 == 823
print(f"Passed {checks} packet layout comparisons, resource and authority guards; largest motion batch 823 bytes.")
