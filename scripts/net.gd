extends Node
## Co-op multiplayer for up to 8 players over ENet (same network, VPN like
## Radmin VPN / ZeroTier / Tailscale, or port forwarding UDP 24680).
##
## The host is the authority for animals, time and weather and keeps the
## progress of every guest in its save. Changes to the world (trees, pickups,
## buildings, containers, doors) are sent as small events to everyone; each
## event is applied with `applying = true` so it is never sent back.

signal changed

const PORT := 24680
const MAX_CLIENTS := 7
const PROTOCOL := 1
const CFG := "user://net.cfg"
const COLORS := [Color(0.95, 0.45, 0.12), Color(0.2, 0.5, 0.95), Color(0.25, 0.7, 0.3), Color(0.85, 0.2, 0.25),
	Color(0.95, 0.8, 0.2), Color(0.6, 0.3, 0.85), Color(0.15, 0.75, 0.75), Color(0.9, 0.9, 0.9)]
const SPECIES := ["deer", "rabbit", "wolf", "bear", "creature"]
const STATES := ["idle", "wander", "flee", "chase", "attack", "return", "dead", ""]

var active := false
var is_host := false
var world_ready := false
var applying := false
var player_name := "Spieler"
var last_ip := "127.0.0.1"
var port := PORT
var names := {}          # peer id -> name (everyone, including this peer)
var avatars := {}        # peer id -> RemoteAvatar
var guests := {}         # host: guest name -> player data (saved with the world)
var main: Node = null    # main.gd, set at boot
var _pending: Array = []
var _pos_t := 0.0
var _clock_t := 0.0
var _animal_t := 0.0
var _guest_t := 0.0
var _uid_n := 0
var _next_cid := 1
var _puppets := {}       # client: creature net id -> Creature

func _ready() -> void:
	multiplayer.peer_connected.connect(_on_peer_connected)
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)
	multiplayer.connected_to_server.connect(_on_connected)
	multiplayer.connection_failed.connect(_on_failed)
	multiplayer.server_disconnected.connect(_on_server_lost)
	var cf := ConfigFile.new()
	if cf.load(CFG) == OK:
		player_name = cf.get_value("net", "name", player_name)
		last_ip = cf.get_value("net", "ip", last_ip)

func save_cfg() -> void:
	var cf := ConfigFile.new()
	cf.set_value("net", "name", player_name)
	cf.set_value("net", "ip", last_ip)
	cf.save(CFG)

func is_client() -> bool:
	return active and not is_host

## true when this game simulates animals, time and weather (offline or host)
func authority() -> bool:
	return not active or is_host

func my_id() -> int:
	return multiplayer.get_unique_id() if active else 1

# ------------------------------------------------------------------ connect
func host(p: int = PORT) -> Error:
	leave()
	var peer := ENetMultiplayerPeer.new()
	var err := peer.create_server(p, MAX_CLIENTS)
	if err != OK: return err
	multiplayer.multiplayer_peer = peer
	active = true; is_host = true; world_ready = true; port = p
	names = {1: player_name}
	Game.weather_locked = false
	changed.emit()
	return OK

func join(ip: String, p: int = PORT) -> Error:
	leave()
	var peer := ENetMultiplayerPeer.new()
	var err := peer.create_client(ip, p)
	if err != OK: return err
	multiplayer.multiplayer_peer = peer
	active = true; is_host = false; world_ready = false; port = p
	last_ip = ip
	save_cfg()
	changed.emit()
	return OK

func leave() -> void:
	if active and multiplayer.multiplayer_peer:
		multiplayer.multiplayer_peer.close()
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	for a in avatars.values():
		if is_instance_valid(a): a.queue_free()
	for c in _puppets.values():
		if is_instance_valid(c): c.queue_free()
	avatars.clear(); _puppets.clear(); names.clear(); _pending.clear()
	active = false; is_host = false; world_ready = false
	Game.weather_locked = false
	changed.emit()

## Addresses friends can use, with the adapter name ("WLAN: 10.95.2.178").
## Virtual adapters (WSL, Hyper-V, VirtualBox, VMware, Bluetooth ...) are left
## out; VPNs like Radmin, ZeroTier or Tailscale come after the real network.
func local_ips() -> Array:
	var lan := []
	var vpn := []
	for itf in IP.get_local_interfaces():
		var label := str(itf.get("friendly", itf.get("name", "")))
		var low := label.to_lower()
		var skip := false
		for v in ["vethernet", "virtualbox", "vmware", "hyper-v", "wsl", "loopback", "bluetooth", "docker", "npcap", "vbox", "virbr", "veth", "br-"]:
			if v in low: skip = true
		if skip: continue
		var is_vpn := false
		for v in ["radmin", "zerotier", "tailscale", "hamachi", "wireguard"]:
			if v in low: is_vpn = true
		for a in itf.get("addresses", []):
			var ip := str(a)
			if ip.count(".") != 3 or ip.begins_with("127.") or ip.begins_with("169.254."): continue
			var entry := "%s: %s" % [label, ip] if label != "" else ip
			if is_vpn: vpn.append(entry)
			else: lan.append(entry)
	var out := lan + vpn
	if out.is_empty():
		for a in IP.get_local_addresses():
			if a.count(".") == 3 and not a.begins_with("127.") and not a.begins_with("169.254."): out.append(a)
	return out

func _on_connected() -> void:
	_hello.rpc_id(1, player_name, PROTOCOL)

func _on_failed() -> void:
	leave()
	if main: main.mp_status(L.t("mp_failed"))

func _on_server_lost() -> void:
	var was_ready := world_ready
	leave()
	if main:
		if was_ready: main.mp_lost()
		else: main.mp_status(L.t("mp_failed"))

func _on_peer_connected(_id: int) -> void:
	pass

func _on_peer_disconnected(id: int) -> void:
	var n: String = names.get(id, "?")
	names.erase(id)
	if avatars.has(id):
		if is_instance_valid(avatars[id]): avatars[id].queue_free()
		avatars.erase(id)
	if is_host and n != "?":
		_roster.rpc(names)
	if world_ready and n != "?": Game.toast(L.t("mp_left") % n, "info")
	changed.emit()

@rpc("any_peer", "call_remote", "reliable")
func _hello(pname: String, proto: int) -> void:
	if not is_host: return
	var id := multiplayer.get_remote_sender_id()
	if proto != PROTOCOL:
		_rejected.rpc_id(id, "version")
		return
	if names.size() >= MAX_CLIENTS + 1:
		_rejected.rpc_id(id, "full")
		return
	var base := pname.strip_edges().left(20)
	if base == "": base = "Spieler"
	var nm := base
	var k := 2
	while nm in names.values():
		nm = "%s %d" % [base, k]; k += 1
	names[id] = nm
	var snap: Dictionary = Game.snapshot("host")
	_welcome.rpc_id(id, nm, snap, guests.get(nm, {}), names)
	_roster.rpc(names)
	Game.toast(L.t("mp_joined") % nm, "info")
	changed.emit()

@rpc("authority", "call_remote", "reliable")
func _rejected(why: String) -> void:
	leave()
	if main: main.mp_status(L.t("mp_version") if why == "version" else L.t("mp_full"))

@rpc("authority", "call_remote", "reliable")
func _welcome(my_name: String, snap: Dictionary, guest: Dictionary, roster: Dictionary) -> void:
	player_name = my_name
	names = roster
	Game.weather_locked = true
	if main: await main.join_world(snap, guest)
	world_ready = true
	for e in _pending: _apply(e[0], e[1])
	_pending.clear()
	Game.toast(L.t("mp_welcome") % names.get(1, "Host"), "story")
	changed.emit()

@rpc("authority", "call_remote", "reliable")
func _roster(roster: Dictionary) -> void:
	names = roster
	changed.emit()

# ------------------------------------------------------------------ per-frame sync
func _process(delta: float) -> void:
	if not active or not world_ready or Game.player == null or Game.world == null or Game.in_menu: return
	var p: Player = Game.player
	_pos_t -= delta
	if _pos_t <= 0.0:
		_pos_t = 1.0 / 15.0
		var gp := p.global_position
		_pos.rpc(PackedFloat32Array([gp.x, gp.y, gp.z, p.yaw, 1.0 if p.dead else 0.0, 1.0 if p.crouching else 0.0,
			1.0 if p.swimming else 0.0, 1.0 if Game.world.underground else 0.0, 0.0 if p.visible else 1.0]), p.equipped)
	if is_host:
		_clock_t -= delta
		if _clock_t <= 0.0:
			_clock_t = 2.0
			_clock.rpc(Game.day, Game.time_of_day, Game.world.sky.weather)
		_animal_t -= delta
		if _animal_t <= 0.0:
			_animal_t = 0.1
			_send_animals()
	else:
		_guest_t -= delta
		if _guest_t <= 0.0:
			_guest_t = 20.0
			send_guest_save()

@rpc("any_peer", "call_remote", "unreliable_ordered")
func _pos(d: PackedFloat32Array, equipped: String) -> void:
	if not world_ready or Game.world == null: return
	var id := multiplayer.get_remote_sender_id()
	var a: RemoteAvatar = avatars.get(id)
	if a == null or not is_instance_valid(a):
		a = RemoteAvatar.new()
		var idx := names.keys().find(id)
		a.setup(id, names.get(id, "?"), COLORS[maxi(idx, 0) % COLORS.size()])
		Game.world.add_child(a)
		avatars[id] = a
	a.net_update(d, equipped)

@rpc("authority", "call_remote", "unreliable_ordered")
func _clock(day: int, t: float, weather: String) -> void:
	if not world_ready or Game.world == null: return
	Game.day = day
	if absf(Game.time_of_day - t) > 0.05: Game.time_of_day = t
	if Game.world.sky.weather != weather: Game.world.sky.set_weather(weather)

# ------------------------------------------------------------------ players as targets for animals (host)
func targets() -> Array:
	var out := []
	if Game.player and is_instance_valid(Game.player): out.append(Game.player)
	for a in avatars.values():
		if is_instance_valid(a) and a.has_data: out.append(a)
	return out

func nearest_target(pos: Vector3) -> Node3D:
	var best: Node3D = Game.player
	var bd := 1e18
	for t in targets():
		if t.dead or not t.visible: continue
		var d: float = t.global_position.distance_squared_to(pos)
		if d < bd: bd = d; best = t
	return best

func player_positions() -> Array:
	var out := []
	for t in targets(): out.append(t.global_position)
	return out

func damage_peer(id: int, amount: float, source: String) -> void:
	_damaged.rpc_id(id, amount, source)

@rpc("authority", "call_remote", "reliable")
func _damaged(amount: float, source: String) -> void:
	if Game.player and not Game.player.dead: Game.player.damage(amount, source)

# ------------------------------------------------------------------ animals (host -> clients)
func next_cid() -> int:
	_next_cid += 1
	return _next_cid

func _send_animals() -> void:
	var arr := PackedFloat32Array()
	for c in Game.world.creatures:
		if not is_instance_valid(c) or c.looted: continue
		if c.net_id == 0: c.net_id = next_cid()
		var gp: Vector3 = c.global_position
		arr.append_array([c.net_id, SPECIES.find(c.species), gp.x, gp.y, gp.z, c.rotation.y, STATES.find(c.state), c.hp])
	_animals.rpc(arr)

@rpc("authority", "call_remote", "unreliable_ordered")
func _animals(arr: PackedFloat32Array) -> void:
	if not world_ready or Game.world == null: return
	var seen := {}
	for i in range(0, arr.size() - 7, 8):
		var id := int(arr[i])
		seen[id] = true
		var pos := Vector3(arr[i + 2], arr[i + 3], arr[i + 4])
		var st: String = STATES[clampi(int(arr[i + 6]), 0, STATES.size() - 1)]
		var c: Creature = _puppets.get(id)
		if c == null or not is_instance_valid(c):
			c = Creature.new()
			c.setup(SPECIES[clampi(int(arr[i + 1]), 0, SPECIES.size() - 1)], pos)
			c.puppet = true
			c.net_id = id
			Game.world.add_child(c)
			Game.world.creatures.append(c)
			_puppets[id] = c
		c.net_update(pos, arr[i + 5], st, arr[i + 7])
	for id in _puppets.keys():
		if not seen.has(id):
			var c: Creature = _puppets[id]
			_puppets.erase(id)
			if is_instance_valid(c):
				Game.world.creatures.erase(c)
				c.queue_free()

func creature_by_id(id: int) -> Creature:
	for c in Game.world.creatures:
		if is_instance_valid(c) and c.net_id == id: return c
	return null

func hurt_creature(id: int, dmg: float, from: Vector3) -> void:
	_hurt_creature.rpc_id(1, id, dmg, from)

@rpc("any_peer", "call_remote", "reliable")
func _hurt_creature(id: int, dmg: float, from: Vector3) -> void:
	if not is_host: return
	var c := creature_by_id(id)
	if c: c.hurt(dmg, from)

# ------------------------------------------------------------------ guests' progress (kept by the host)
func send_guest_save() -> void:
	if not is_client() or not world_ready or Game.player == null: return
	var d: Dictionary = Game.player.serialize()
	d["underground"] = Game.world.underground
	_guest_save.rpc_id(1, d)

@rpc("any_peer", "call_remote", "reliable")
func _guest_save(d: Dictionary) -> void:
	if not is_host: return
	var nm: String = names.get(multiplayer.get_remote_sender_id(), "")
	if nm != "": guests[nm] = d

func request_sleep(hours: float) -> void:
	_sleep.rpc_id(1, hours)

@rpc("any_peer", "call_remote", "reliable")
func _sleep(hours: float) -> void:
	if not is_host: return
	Game.world.skip_hours(hours)
	_clock.rpc(Game.day, Game.time_of_day, Game.world.sky.weather)
	Game.toast(L.t("mp_slept") % names.get(multiplayer.get_remote_sender_id(), "?"), "info")

# ------------------------------------------------------------------ world events
func new_uid() -> int:
	_uid_n += 1
	return 1000000 + (my_id() % 997) * 10000 + _uid_n

func new_drop_id() -> String:
	_uid_n += 1
	return "d%d_%d" % [my_id(), _uid_n]

func send(ev: String, args: Array = []) -> void:
	if not active or applying or not world_ready: return
	_event.rpc(ev, args)

func sync_structure(s: Structure) -> void:
	if s == null or not is_instance_valid(s) or s.is_queued_for_deletion(): return
	send("struct_sync", [s.uid, s.remaining, s.built, s.state])

@rpc("any_peer", "call_remote", "reliable")
func _event(ev: String, args: Array) -> void:
	if not world_ready:
		_pending.append([ev, args])
		return
	_apply(ev, args)

func _apply(ev: String, a: Array) -> void:
	var w: World = Game.world
	if w == null: return
	applying = true
	match ev:
		"tree": w.forest.damage_tree(int(a[0]), float(a[1]), a[2])
		"bush": w.forest.harvested[int(a[0])] = Game.day
		"drop": w.forest.spawn_drop(a[0], int(a[1]), a[2], a[3])
		"take": w.net_take(int(a[0]), str(a[1]), str(a[2]), a[3])
		"container": w.landmarks.mark_opened(str(a[0]))
		"panel":
			w.landmarks.panels_taken[str(a[0])] = true
			w.landmarks._apply_panels(w.landmarks)
		"struct_new": w.net_new_structure(a[0])
		"struct_sync": w.net_sync_structure(int(a[0]), a[1], a[2], a[3])
		"struct_del": w.net_delete_structure(int(a[0]))
		"corpse":
			var c := creature_by_id(int(a[0]))
			if c and not c.looted: c.loot()
		"bunker":
			if not Game.flags.get("bunker_open", false):
				Game.flags["bunker_open"] = true
				w.open_bunker_door(true)
		"hangar": w.open_hangar()
	applying = false
