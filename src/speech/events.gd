extends Node
## Hears of things from outside: commits, merges and pushes in your Git projects, and words left by
## tell.cmd or the terminal add-on. Of a Git log only the kind of action is looked at.

signal happened(moment: String)

const EVERY := 1.0
## The words that may be left in the events folder.
const TOLD := ["pass", "fail", "done"]

var folder := "user://events"
var _on := false
var _projects := ""
## How far each project's log had got when it was last read.
var _read := {}
var _found: Array[String] = []
## When he started listening, as the clock has it.
var _since := 0
var _wait := 0.0
var _look := 0.0


func watch(on: bool, projects: String) -> void:
	if projects != _projects or not on:
		_read = {}
		_found = []
		_look = 0.0
		_since = int(Time.get_unix_time_from_system()) - 1
	if on and not _on:
		DirAccess.make_dir_recursive_absolute(folder)
		_take(false)  # whatever was left while he was not listening
	_on = on
	_projects = projects


func _process(delta: float) -> void:
	if not _on:
		return
	_wait -= delta
	_look -= delta
	if _wait > 0.0:
		return
	_wait = EVERY
	_take(true)
	if _look <= 0.0:  # new projects appear rarely
		_look = 60.0
		_find()
	for project in _found:
		_find_push_log(project)
	for log_file: String in _read:
		_follow(log_file)


func _take(tell: bool) -> void:
	for file_name in DirAccess.get_files_at(folder):
		var path := folder.path_join(file_name)
		var word := FileAccess.get_file_as_string(path).strip_edges().to_lower()
		if DirAccess.remove_absolute(path) == OK and tell and word in TOLD:
			happened.emit(word)


func _find() -> void:
	if not _projects:
		return
	var folders := [_projects]
	for inner in DirAccess.get_directories_at(_projects):
		folders.append(_projects.path_join(inner))
	for project: String in folders:
		var log_file := project.path_join(".git/logs/HEAD")
		if log_file not in _read and FileAccess.file_exists(log_file):
			_read[log_file] = _length(log_file)  # only what happens from now on
			_found.append(project)
			_find_push_log(project)


## Git records a push in a log of the branch as the other end has it. Only the branch in
## use is looked at.
func _find_push_log(project: String) -> void:
	var head := FileAccess.get_file_as_string(project.path_join(".git/HEAD")).strip_edges()
	if not head.begins_with("ref: refs/heads/"):
		return
	var branch := head.trim_prefix("ref: refs/heads/")
	var remotes := project.path_join(".git/logs/refs/remotes")
	if not DirAccess.dir_exists_absolute(remotes):
		return
	for remote in DirAccess.get_directories_at(remotes):
		var log_file := remotes.path_join(remote).path_join(branch)
		if log_file not in _read and FileAccess.file_exists(log_file):
			# One that has only just appeared holds a first push; an older one, old news.
			var new := FileAccess.get_modified_time(log_file) >= _since
			_read[log_file] = 0 if new else _length(log_file)


func _length(path: String) -> int:
	var file := FileAccess.open(path, FileAccess.READ)
	return file.get_length() if file else 0


func _follow(log_file: String) -> void:
	var file := FileAccess.open(log_file, FileAccess.READ)
	if not file:
		return
	var length := file.get_length()
	if length > _read[log_file]:
		file.seek(_read[log_file])
		var added := file.get_buffer(mini(length - _read[log_file], 65536)).get_string_from_utf8()
		var moment := ""
		for line in added.split("\n", false):
			var kind := kind_of(line)
			if kind:
				moment = kind
		if moment:
			happened.emit(moment)
	_read[log_file] = length


## What a line of Git's log of HEAD records, if it is worth a remark.
static func kind_of(line: String) -> String:
	var tab := line.find("\t")
	if tab < 0:
		return ""
	var action := line.substr(tab + 1).get_slice(":", 0)
	if action == "update by push":
		return "push"
	if action.begins_with("revert"):
		return "revert"
	if action.begins_with("merge") or action == "commit (merge)":
		return "merge"
	return "commit" if action.begins_with("commit") else ""
