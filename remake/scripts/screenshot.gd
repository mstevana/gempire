class_name Screenshot
extends RefCounted
## Command-line helper: `-- --screenshot=C:/path/out.png` saves a frame after a short delay and quits;
## `--shot-frames=N` waits N frames instead (e.g. to let a transition finish).


static func maybe_capture(node: Node, frames := 10) -> void:
	var path := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--screenshot="):
			path = a.substr(13)
		elif a.begins_with("--shot-frames="):
			frames = int(a.substr(14))
	if path == "":
		return
	for i in frames:
		await node.get_tree().process_frame
	await RenderingServer.frame_post_draw
	node.get_viewport().get_texture().get_image().save_png(path)
	node.get_tree().quit()
