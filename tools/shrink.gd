extends SceneTree
## Makes the pictures that Bramble loads from the large ones that bake.py renders, so
## that this slow work is not done at every start. Run it after bake.py:
##
## godot --headless --path . --script tools/shrink.gd
## godot --headless --path . --import

const FROM := "res://art/frames"
const TO := "res://art/small"

var _jobs: Array[String] = []
var _scale := 1.0


func _initialize() -> void:
	_scale = load("res://src/bramble/look.gd").ART_SCALE
	var text := FileAccess.get_file_as_string(FROM + "/frames.json")
	var data: Dictionary = JSON.parse_string(text)
	for animation: String in data:
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(TO + "/" + animation))
		for i in int(data[animation].count):
			_jobs.append("%s/%03d.png" % [animation, i])
	var task := WorkerThreadPool.add_group_task(_shrink, _jobs.size())
	WorkerThreadPool.wait_for_group_task_completion(task)
	var file := FileAccess.open(TO + "/frames.json", FileAccess.WRITE)
	file.store_string(text)
	file.close()
	print("shrunk %d pictures" % _jobs.size())
	quit()


func _shrink(job: int) -> void:
	var image := Image.load_from_file(ProjectSettings.globalize_path(FROM + "/" + _jobs[job]))
	image.convert(Image.FORMAT_RGBA8)
	image.fix_alpha_edges()
	image.resize(roundi(image.get_width() * _scale), roundi(image.get_height() * _scale), Image.INTERPOLATE_LANCZOS)
	var error := image.save_png(ProjectSettings.globalize_path(TO + "/" + _jobs[job]))
	if error:
		push_error("could not save %s" % _jobs[job])
