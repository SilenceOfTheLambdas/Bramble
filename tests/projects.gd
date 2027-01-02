extends "res://tests/case.gd"
## Hearing of commits, in a Git project made for the purpose.

const CASES := ["git"]

var _got: Array[String] = []
var _project := ""


func set_up() -> void:
	pass  # Bramble himself is not needed


func run() -> void:
	var folder := ProjectSettings.globalize_path("user://test_git_%d" % OS.get_process_id())
	_project = folder + "/app"
	DirAccess.make_dir_recursive_absolute(_project)
	OS.execute("git", ["init", "-q", "-b", "main", _project])
	git(["commit", "-q", "--allow-empty", "-m", "first"])
	var events: Node = load("res://src/speech/events.gd").new()
	events.folder = folder + "/events"
	root.add_child(events)
	events.happened.connect(func(moment: String) -> void: _got.append(moment))
	events.watch(true, folder)
	await wait(2.5)
	await expect([], "what happened before does not count")
	git(["commit", "-q", "--allow-empty", "-m", "merge: not really"])
	await expect(["commit"], "a commit")
	git(["switch", "-q", "-c", "side"])
	git(["commit", "-q", "--allow-empty", "-m", "side"])
	git(["switch", "-q", "main"])
	git(["merge", "-q", "--no-ff", "side", "-m", "join"])
	await expect(["merge"], "a merge")
	FileAccess.open(_project + "/a.txt", FileAccess.WRITE).store_string("a")
	git(["add", "a.txt"])
	git(["commit", "-q", "-m", "a"])
	await expect(["commit"], "another commit")
	git(["revert", "--no-edit", "HEAD"])
	await expect(["revert"], "a revert")
	OS.execute("git", ["init", "-q", "--bare", folder + "/far.git"])
	git(["remote", "add", "origin", folder + "/far.git"])
	git(["push", "-q", "-u", "origin", "main"])
	await expect(["push"], "a first push")
	git(["commit", "-q", "--allow-empty", "-m", "more"])
	await expect(["commit"], "a commit after it")
	git(["push", "-q"])
	await expect(["push"], "a later push")
	git(["fetch", "-q"])
	await expect([], "fetching is nothing")
	git(["switch", "-q", "side"])
	await expect([], "switching branch is nothing")
	for word: String in ["DONE ", "rm -rf"]:
		FileAccess.open(events.folder + "/%d.txt" % word.length(), FileAccess.WRITE).store_string(word)
	await expect(["done"], "only words that he knows")
	OS.move_to_trash(folder)


func git(words: Array) -> void:
	OS.execute("git", ["-C", _project, "-c", "user.name=test", "-c", "user.email=test@example.test", "-c", "commit.gpgsign=false"] + words)


func expect(moments: Array, what: String) -> void:
	await wait(2.6)
	check(_got == Array(moments, TYPE_STRING, "", null), "%s: %s" % [what, _got])
	_got.clear()
