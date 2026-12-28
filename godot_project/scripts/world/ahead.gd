extends RefCounted
## Work that is done before it is needed, on a second thread, one job after the other. A job is made of pure calculation: it gets
## its data, touches nothing that is shared, and gives back what it found. `step()` hands that over in the main thread.
## Used by breakage.gd (shapes of what breaks often) and wreck.gd (sheets of vehicles).

var jobs := []  # [what to do -> Variant, what to do with the result]
var task := -1
var box := []  # Where the thread puts its result.

func add(job: Callable, then: Callable) -> void:
	jobs.append([job, then])

func busy() -> bool:
	return task >= 0 or not jobs.is_empty()

func step() -> void:
	if task >= 0:
		if not WorkerThreadPool.is_task_completed(task):
			return
		WorkerThreadPool.wait_for_task_completion(task)
		task = -1
		var then: Callable = jobs.pop_front()[1]
		if then.is_valid():
			then.call(box[0])
		return  # The next one in the next picture.
	if jobs.is_empty():
		return
	box = [null]
	var out := box
	var job: Callable = jobs[0][0]
	if DisplayServer.get_name() == "headless":  # There meshes may be touched by one thread only.
		out[0] = job.call()
		var then: Callable = jobs.pop_front()[1]
		if then.is_valid():
			then.call(out[0])
		return
	task = WorkerThreadPool.add_task(func() -> void: out[0] = job.call(), false, "ahead")

## Before the game goes: the thread may be waiting for the graphics server, whose work the main thread does. See Kit.take().
func finish() -> void:
	if task >= 0:
		while not WorkerThreadPool.is_task_completed(task):
			RenderingServer.force_sync()
			OS.delay_usec(200)
		WorkerThreadPool.wait_for_task_completion(task)
		task = -1
	jobs.clear()
