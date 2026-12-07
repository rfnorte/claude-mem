extends GutTest
## PathRequestQueue: FIFO, deduplication, count budget.


func test_fifo_dedup_and_batches() -> void:
	var queue: PathRequestQueue = PathRequestQueue.new()
	for entity_id: int in [5, 3, 5, 9, 1]:
		queue.push(entity_id)
	assert_eq(queue.size(), 4)
	assert_true(queue.has(9))
	assert_eq(queue.pop_batch(2), [5, 3] as Array[int])
	assert_false(queue.has(5))
	queue.push(5)
	assert_eq(queue.pop_batch(10), [9, 1, 5] as Array[int])
	assert_eq(queue.size(), 0)
	queue.push(2)
	queue.clear()
	assert_eq(queue.pop_batch(1), [] as Array[int])
