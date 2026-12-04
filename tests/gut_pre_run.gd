# ABOUTME: GUT pre-run hook: points the Progress autoload at a throwaway save file before any test runs,
# ABOUTME: so tests that clear levels never touch the player's real progress.
extends GutHookScript

const TEST_SAVE := "user://test_progress.cfg"


func run() -> void:
	Progress.use_file(TEST_SAVE, true)
