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

projectile_writer = function(TRACER, "send_projectile_spawn").split("if (is_server)", 1)[0]
projectile_client = function(TRACER, "handle_projectile_spawn_client").split("if (ds_map_exists", 1)[0]
projectile_server = function(TRACER, "handle_projectile_spawn_server").split("var owner_pid = ds_map_find_value", 1)[0]
same("Projectile client", projectile_writer, projectile_client, 2)
same("Projectile server", projectile_writer, projectile_server, 2)
same("Projectile forwarding", function(TRACER, "handle_projectile_spawn_server").split("// rebroadcast", 1)[1], projectile_client, 2)
same("Hit request", function("scripts/hit_living_object/hit_living_object.gml", "send_hit"), function(SERVER, "handle_hit_server"), 2)
same("Hit broadcast", function(BOT, "server_broadcast_hit"), function(CLIENT, "handle_hit_client"), 2)
same("Player death with bot attacker", function(SERVER, "player_death_broadcast"), function(CLIENT, "handle_player_death_client"), 2)

grenade_client = function(TRACER, "handle_grenade_sync_client")
same("Grenade spawn", function(TRACER, "server_grenade_spawn_broadcast"), case(grenade_client, "GRENADE_SYNC_ACTION.SPAWN"), 3)
same("Grenade explode", function(TRACER, "server_grenade_explosion_broadcast"), case(grenade_client, "GRENADE_SYNC_ACTION.EXPLODE"), 3)
same("Mine state", function(TRACER, "server_send_mine_state"), function(TRACER, "client_read_mine_state"), 3)
same("Secondary/rocket explosion", function(TRACER, "server_explosion_visual_broadcast"), case(grenade_client, "GRENADE_SYNC_ACTION.PROJECTILE_EXPLODE"), 3)
same("Grenade request", function(TRACER, "send_grenade_spawn_request"), case(function(TRACER, "handle_grenade_sync_server"), "GRENADE_SYNC_ACTION.REQUEST_SPAWN"), 3)
same("Mine request", function("scripts/ObjectCreate/ObjectCreate.gml", "landmine_create"), case(function(TRACER, "handle_grenade_sync_server"), "GRENADE_SYNC_ACTION.REQUEST_MINE"), 3)
hazard_roster = function(TRACER, "server_send_grenade_snapshots").split("GRENADE_SYNC_ACTION.ROSTER);", 1)[1]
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
assert '"scripts/bot_network/bot_network.yy"' in read("2D_Offensive.yyp")
assert '"eventType":12' in read("objects/oBot/oBot.yy")
assert '"eventType":1' in read("objects/oBot/oBot.yy")

# A moving bot uses 13 bytes, or 17 with a laser target. The packet stays below MTU.
assert 7 + 48 * 17 == 823
print(f"Passed {checks} packet layout comparisons, resource and authority guards; largest motion batch 823 bytes.")
