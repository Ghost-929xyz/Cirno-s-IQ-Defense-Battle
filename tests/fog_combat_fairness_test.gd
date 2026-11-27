extends SceneTree
const Sim = preload("res://scripts/game/rts_simulation.gd")
var checks := 0
var failures := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, description: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(description)

func fresh():
	var sim = Sim.new()
	sim.configure_terrain([])
	sim.phase = "prep"
	for kind in sim.catalog: sim.catalog[kind].crit_chance = 0.0
	return sim

func run() -> void:
	var sim = fresh()
	var home: Dictionary = sim.add_building("base", 0, Vector2(40, 25))
	var attacker: Dictionary = sim.add_unit("sniper", 1, Vector2(50, 25))
	sim.update_visibility()
	check(sim.is_visible(sim.point(attacker)), "A base sees ranged attackers near its maximum attack reach")
	sim = fresh()
	var victim: Dictionary = sim.add_unit("archer", 0, Vector2(10, 10))
	attacker = sim.add_unit("sniper", 1, Vector2(19, 10))
	sim.update_visibility()
	check(not sim.is_visible(sim.point(attacker)), "A distant sniper begins outside ordinary troop vision")
	sim.step_unit(attacker, 0.05)
	check(victim.hp < victim.max_hp and sim.is_visible(sim.point(attacker)), "Firing out of fog immediately reveals the actual attacker")
	check(sim.attack_reveals.size() == 1 and sim.is_explored(sim.point(attacker)), "Attacker reveal creates temporary vision and permanent exploration memory")
	sim.hit(attacker, victim, 1.0, true)
	check(sim.attack_reveals.size() == 1, "Repeated fire refreshes one reveal instead of accumulating unbounded markers")
	sim.elapsed = 7.0
	sim.update_visibility()
	check(not sim.is_visible(sim.point(attacker)) and sim.is_explored(sim.point(attacker)), "After firing stops the reveal expires while explored terrain remains known")
	sim.hit(attacker, victim, 1.0, true)
	var saved: Dictionary = sim.snapshot()
	check(not saved.has("attack_reveals"), "Transient combat vision is excluded from saves")
	check(sim.restore(saved) and sim.attack_reveals.is_empty(), "Loading cannot keep stale combat reveal markers")
	sim = fresh()
	home = sim.add_building("house", 0, Vector2(10, 10))
	attacker = sim.add_unit("swordsman", 1, Vector2(60, 10))
	victim = sim.add_unit("archer", 0, Vector2(60, 22))
	check(sim.raid_target(attacker, false).id == home.id and sim.nearest_target(attacker, 100.0, false).id == home.id, "Enemy knows the remote house but cannot select a closer hidden soldier")
	var before: Vector2 = sim.point(attacker)
	sim.step_unit(attacker, 0.1)
	check(sim.point(attacker).x < before.x and attacker.raid_target == home.id, "Enemy marches toward a known remote building instead of losing the base")
	home.hp = 0
	sim.rebuild_navigation()
	check(sim.raid_target(attacker, false).is_empty(), "Destroying known buildings does not grant sight of hidden soldiers")
	sim.set_point(victim, Vector2(60, 16))
	attacker.raid_clock = 0
	check(sim.raid_target(attacker, false).id == victim.id, "Enemy acquires a soldier only after it enters local sight")
	sim.set_point(victim, Vector2(5, 40))
	check(sim.raid_target(attacker, false).is_empty(), "A cached troop target is released if it leaves vision")
	var remote_house: Dictionary = sim.add_building("house", 0, Vector2(5, 35))
	check(sim.raid_target(attacker, false).id == remote_house.id, "Enemy still knows the surviving remote building after the original target is destroyed")
	for level in ["hard", "baka"]:
		for team in [0, 1]:
			sim = fresh()
			sim.difficulty = level
			attacker = sim.add_unit("swordsman", team, Vector2(10, 10))
			victim = sim.add_unit("swordsman", 1 - team, Vector2(10.9, 10))
			victim.hp = 1000.0
			victim.max_hp = 1000.0
			sim.update_visibility()
			var damage: float = attacker.attack
			sim.step_unit(attacker, 0.05)
			check(victim.hp == 1000.0 - damage, "First strike keeps %s damage for team %d" % [level, team])
			check(is_equal_approx(attacker.cooldown, 0.25 if level == "hard" else 1.0), "%s sets the correct sword interval for team %d" % [level, team])
			for tick in (3 if level == "hard" else 17): sim.step_unit(attacker, 0.05)
			check(victim.hp == 1000.0 - damage, "No extra sword hit before %s cooldown expires" % level)
			for tick in 4: sim.step_unit(attacker, 0.05)
			check(victim.hp == 1000.0 - 2.0 * damage, "Second sword hit follows %s timing" % level)
		for team in [0, 1]:
			sim = fresh()
			sim.difficulty = level
			home = sim.add_building("house", team, Vector2(10, 10))
			var archer: Dictionary = sim.add_unit("archer", team, Vector2(8, 10))
			sim.garrison(archer, home)
			victim = sim.add_unit("swordsman", 1 - team, Vector2(13, 10))
			victim.hp = 1000
			sim.update_visibility()
			var damage: float = archer.attack
			sim.step_building(home, 0.05)
			check(victim.hp == 1000.0 - damage and is_equal_approx(home.cooldown, 0.5 if level == "hard" else 2.0), "%s garrison uses its difficulty interval for team %d" % [level, team])
			for tick in (8 if level == "hard" else 35): sim.step_building(home, 0.05)
			check(victim.hp == 1000.0 - damage, "%s garrison cannot fire early" % level)
			for tick in (3 if level == "hard" else 6): sim.step_building(home, 0.05)
			check(victim.hp == 1000.0 - 2.0 * damage, "%s garrison fires after its cooldown" % level)
	# Structure knowledge supplies a destination, never an out-of-range attack.
	sim = fresh()
	home = sim.add_building("base", 0, Vector2(40, 25))
	attacker = sim.add_unit("swordsman", 1, Vector2(76, 25))
	check(sim.raid_target(attacker, false).id == home.id and home.hp == home.max_hp, "Raid knows the central base from spawn without damaging it remotely")
	for tick in 600:
		sim.step_unit(attacker, 0.05)
		if home.hp < home.max_hp: break
	check(home.hp < home.max_hp and sim.target_distance(sim.point(attacker), home) <= 1.7, "Raid walks to the central base before dealing melee damage")
	sim = fresh()
	attacker = sim.add_unit("swordsman", 1, Vector2(40, 25))
	sim.step_unit(attacker, 0.05)
	check(int(attacker.get("raid_waypoint", 0)) == 1 and sim.point(attacker) != Vector2(40, 25), "An empty central base area sends the enemy onward on patrol")
	print("FOG_COMBAT_FAIRNESS_TEST checks=%d failures=%d" % [checks, failures])
	quit(1 if failures else 0)
