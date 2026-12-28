extends RefCounted

const FILE_PATH := "user://quiz_statistics.csv"
const HEADERS := [
	"completed_at", "quiz", "mode", "player", "enemy", "outcome",
	"questions", "answered", "correct", "incorrect", "unanswered",
	"score_percent", "elapsed_seconds", "best_correct_streak", "rewinds"
]

static func save(summary: Dictionary) -> Error:
	var exists := FileAccess.file_exists(FILE_PATH)
	var file := FileAccess.open(FILE_PATH, FileAccess.READ_WRITE if exists else FileAccess.WRITE)
	if file == null:
		return FileAccess.get_open_error()
	if file.get_length() == 0:
		file.store_csv_line(HEADERS)
	else:
		file.seek_end()
	var row := PackedStringArray()
	for key in HEADERS:
		row.append(str(summary[key]))
	file.store_csv_line(row)
	file.flush()
	var error := file.get_error()
	file.close()
	return error

static func safe_name(value: String) -> String:
	# Prevent spreadsheet applications from treating a filename as a formula.
	if value.strip_edges().left(1) in ["=", "+", "-", "@"]:
		return "'" + value
	return value

static func read_history() -> Dictionary:
	var history := {"rounds": [], "error": OK, "skipped": 0}
	if not FileAccess.file_exists(FILE_PATH):
		return history
	var file := FileAccess.open(FILE_PATH, FileAccess.READ)
	if file == null:
		history.error = FileAccess.get_open_error()
		return history
	var header := file.get_csv_line()
	if header != PackedStringArray(HEADERS):
		history.error = ERR_FILE_CORRUPT
		file.close()
		return history
	while file.get_position() < file.get_length():
		var cells := file.get_csv_line()
		if cells.size() == 1 and cells[0].is_empty():
			continue
		if cells.size() != HEADERS.size():
			history.skipped += 1
			continue
		var row := {}
		for i in HEADERS.size():
			row[HEADERS[i]] = cells[i]
		var valid: bool = row.outcome in ["Victory", "Defeat", "Knockout"]
		for key in ["questions", "answered", "correct", "incorrect", "unanswered",
				"elapsed_seconds", "best_correct_streak", "rewinds"]:
			if not row[key].is_valid_int() or int(row[key]) < 0:
				valid = false
				break
			row[key] = int(row[key])
		if not valid or row.questions == 0 or row.correct + row.incorrect != row.answered 				or row.answered + row.unanswered != row.questions:
			history.skipped += 1
			continue
		# Undo only the spreadsheet escape added by safe_name().
		if row.quiz.begins_with("'") and safe_name(row.quiz.substr(1)) == row.quiz:
			row.quiz = row.quiz.substr(1)
		history.rounds.append(row)
	file.close()
	history.rounds.reverse()
	return history

static func totals(rounds: Array) -> Dictionary:
	var result := {"wins": 0, "questions": 0, "correct": 0, "best": 0, "seconds": 0, "rewinds": 0}
	for row in rounds:
		result.wins += int(row.outcome == "Victory")
		result.questions += row.questions
		result.correct += row.correct
		result.best = maxi(result.best, row.best_correct_streak)
		result.seconds += row.elapsed_seconds
		result.rewinds += row.rewinds
	return result

static func duration(seconds: int) -> String:
	return "%d:%02d:%02d" % [floori(seconds / 3600.0), floori(seconds / 60.0) % 60, seconds % 60]

