class_name PixeloramaTestRunner
extends SceneTree
## Main loop that runs the gdUnit4 suites inside the running editor, so that they can use its
## autoloads, canvas and UI. test/run_tests.sh selects it through override.cfg, because passing
## --script or --main-loop would reach Pixelorama's own command line handling.

var _runner: GdUnitTestCIRunner


func _initialize() -> void:
	_runner = GdUnitTestCIRunner.new()
	# The options come from the environment: Pixelorama quits on command line options it does not
	# know. The parser skips everything up to the first argument that names its tool.
	var options := OS.get_environment("GDUNIT_ARGS").split(" ", false)
	_runner._debug_cmd_args = PackedStringArray(["GdUnitCmdTool.gd"]) + options
	root.add_child.call_deferred(_runner)


func _finalize() -> void:
	queue_delete(_runner)
