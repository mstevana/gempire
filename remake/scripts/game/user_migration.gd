class_name UserMigration
extends RefCounted
## One-time move of the user files written before the app held more than one game (user file layout 1:
## everything in user://) into the per-game layout 2 (user://<game>/ for saves and per-game settings).
## Run by the Game autoload at start, before anything reads a save:
##   - save_NN.json and autosave_N.json in the root move to <root>ge/ (a rename: the bytes are kept as
##     they are; a save without a "game" field is a GE save, SaveGame.read). A file whose target already
##     exists stays where it is (never overwritten, reported).
##   - GE's per-game settings ([game] language / data_version, [display] cockpit, [assist] hints) are copied
##     from the shared settings.cfg into <root>ge/settings.cfg, unless that file exists. The shared file
##     keeps them (an older build still reads them there).
##   - The shared settings.cfg records [app] user_files = 2, so the move runs once.
## A root with no legacy files (a new install, every test run) is left untouched.

const LAYOUT := 2
const LEGACY_GAME := "ge"


## Migrates `root` (default: UserPaths.root()). Returns a report {"moved": [...], "kept": [...],
## "settings": bool, "skipped": bool}.
static func run(root := "", legacy_settings := {}) -> Dictionary:
	if root == "":
		root = UserPaths.root()
	var report := {"moved": [], "kept": [], "settings": false, "skipped": false}
	var shared := ConfigFile.new()
	var has_shared := shared.load(root + "settings.cfg") == OK
	if has_shared and int(shared.get_value("app", "user_files", 1)) >= LAYOUT:
		report.skipped = true
		return report
	var legacy := legacy_files(root)
	if legacy.is_empty() and not has_shared:
		report.skipped = true  # nothing written yet: nothing to migrate, no marker needed
		return report
	var dir := root + LEGACY_GAME + "/"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(dir))
	for f: String in legacy:
		if FileAccess.file_exists(dir + f):
			report.kept.append(f)
			push_warning("UserMigration: %s%s kept (%s%s already exists)" % [root, f, dir, f])
			continue
		if DirAccess.rename_absolute(ProjectSettings.globalize_path(root + f), ProjectSettings.globalize_path(dir + f)) == OK:
			report.moved.append(f)
		else:
			report.kept.append(f)
			push_warning("UserMigration: could not move %s%s" % [root, f])
	if has_shared and not FileAccess.file_exists(dir + "settings.cfg"):
		var own := ConfigFile.new()
		for section: String in legacy_settings:
			for key: String in legacy_settings[section]:
				if shared.has_section_key(section, key):
					own.set_value(section, key, shared.get_value(section, key))
					report.settings = true
		if report.settings:
			own.save(dir + "settings.cfg")
	if has_shared or not legacy.is_empty():
		shared.set_value("app", "user_files", LAYOUT)
		shared.save(root + "settings.cfg")
	return report


## The layout-1 save files directly in `root`.
static func legacy_files(root: String) -> Array:
	var out := []
	var abs_root := ProjectSettings.globalize_path(root)
	if not DirAccess.dir_exists_absolute(abs_root):
		return out
	var re := RegEx.create_from_string("^(save_\\d\\d|autosave_\\d+)\\.json$")
	for f in DirAccess.get_files_at(abs_root):
		if re.search(f):
			out.append(f)
	out.sort()
	return out
