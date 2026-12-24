extends SceneTree
## --seed=N: generatory podsystemów z ziarna (powtarzalne porównania). Uruchomienie z --seed=7.
var fails := []
var checks := 0
func _init(): _run.call_deferred()
func _ok(c: bool, m: String) -> void:
	checks += 1
	if not c:
		fails.append(m)
		print("FAIL: ", m)
func _run() -> void:
	var m = load("res://main.tscn").instantiate()
	root.add_child(m)
	for i in 130:
		await process_frame
	for p in ["combat", "magic", "ai", "crime"]:
		var o = m.get(p)
		_ok(o != null and m._seeded.has(o.get_instance_id()), "%s z ziarnem" % p)
	var seqs := []
	for n in 2:
		m._seeded.clear()
		m._seed_rngs()
		seqs.append([m.combat.rng.randi(), m.magic.rng.randi(), m.ai.rng.randi()])
	_ok(seqs[0] == seqs[1], "to samo ziarno – ten sam ciąg %s" % [seqs])
	_ok(seqs[0][0] != seqs[0][1] and seqs[0][1] != seqs[0][2], "podsystemy mają różne ciągi")
	_ok(int(m.state.seed) == 7, "ziarno list poziomowanych")
	print("RESULT ", JSON.stringify({"checks": checks, "failures": fails}))
	m.queue_free()
	await process_frame
	quit(1 if not fails.is_empty() else 0)
