class_name QuizDocuments
extends RefCounted

static func load_quiz(path: String) -> Array:
	if path.get_extension().to_lower() == "docx":
		var zip := ZIPReader.new()
		if zip.open(path) != OK:
			return []
		var result := word(zip.read_file("word/document.xml"))
		zip.close()
		return result
	return markdown(FileAccess.get_file_as_string(path))

static func markdown(content: String) -> Array:
	var rows: Array = []
	var marker := RegEx.create_from_string("^(?:[-*+] |[0-9]+\\. )\\s*")
	for raw in content.trim_prefix("\ufeff").split("\n"):
		var line := raw.strip_edges().lstrip("#").strip_edges()
		if line.is_empty() or line.begins_with("```"):
			continue
		var match_marker := marker.search(line)
		if match_marker:
			var answer := line.substr(match_marker.get_end())
			rows.append([answer.replace("**", "").replace("__", "").strip_edges(), true,
				answer.contains("**") or answer.contains("__")])
		else:
			rows.append([line, false, false])
	return collect(rows)

static func word(xml: PackedByteArray) -> Array:
	var parser := XMLParser.new()
	if parser.open_buffer(xml) != OK:
		return []
	var rows: Array = []
	var paragraph := false
	var text_node := false
	var run_bold := false
	var bold := false
	var listed := false
	var line := ""
	while parser.read() == OK:
		var kind := parser.get_node_type()
		if kind == XMLParser.NODE_ELEMENT:
			match parser.get_node_name().get_slice(":", 1):
				"p":
					paragraph = not parser.is_empty()
					line = ""
					bold = false
					listed = false
				"numPr":
					listed = true
				"pStyle":
					var style := parser.get_named_attribute_value_safe("w:val").to_lower().replace(" ", "")
					listed = listed or style.contains("listbullet") or style.contains("listnumber")
				"r":
					run_bold = false
				"b":
					run_bold = parser.get_named_attribute_value_safe("w:val") not in ["0", "false", "off"]
				"tab", "br":
					line += " "
				"t":
					text_node = not parser.is_empty()
		elif kind == XMLParser.NODE_TEXT and paragraph and text_node:
			line += parser.get_node_data()
			bold = bold or run_bold
		elif kind == XMLParser.NODE_ELEMENT_END:
			match parser.get_node_name().get_slice(":", 1):
				"p":
					if paragraph and not line.strip_edges().is_empty():
						rows.append([line.strip_edges(), listed, bold])
					paragraph = false
				"t":
					text_node = false
	return collect(rows)

static func collect(rows: Array) -> Array:
	var questions: Array = []
	var prompt := ""
	var answers: Array = []
	var has_correct := false
	for row in rows:
		if row[1]:
			if not prompt.is_empty() and not row[0].is_empty():
				answers.append({"text": row[0], "correct": row[2]})
				has_correct = has_correct or row[2]
		else:
			if has_correct:
				questions.append({"prompt": prompt, "answers": answers})
			prompt = row[0]
			answers = []
			has_correct = false
	if has_correct:
		questions.append({"prompt": prompt, "answers": answers})
	return questions
