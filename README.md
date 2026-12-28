# ZerdeKviz

**Pre-alpha · 2D pixel-art quiz game built with Godot 4.8**

I built ZerdeKviz to make studying more interesting without losing my focus. I wanted to stay with the material a little longer, so I turned each quiz into a fight. Every correct answer lands a hit. Every mistake costs a heart.

![ZerdeKviz main menu in the campus courtyard](docs/screenshots/menu.png)

The pre-alpha has one playable character, **Penguin**, and one boss, **Koala**. The other roster slots are locked.

## Screenshots

| Choose your fighter | Penguin vs. Koala |
| --- | --- |
| ![Penguin on the character selection screen](docs/screenshots/character.png) | ![Penguin and Koala facing off before battle](docs/screenshots/versus.png) |

![A demo battle with both fighters, remaining hearts and a multiple-choice question](docs/screenshots/battle.png)

## Play a round

1. Import `project.godot` in Godot 4.8 and press **F5** to run the game.
2. Select **Play Demo** for a built-in quiz or **Load Word or Markdown** to study your own material.
3. Choose how many questions to play. With **Shuffle questions** on, the game draws that many unique questions from the whole document. Turn it off to choose a range in the original order. You can shuffle answers separately.
4. Turn on **Make harder** to start with 1–9 hearts. In normal mode, you start with one heart per question. You can also set a time limit for each question.
5. Confirm your fighter and opponent, then select every correct answer before submitting. If time runs out, the answer counts as a miss.

## How to win

Finish with **at least 50% correct and at least one heart left**. Losing your last heart ends the round immediately.

Three correct answers in a row trigger Penguin’s **Red Peck**. Three misses in a row trigger Koala’s **Ground Slam**.

You can randomly pick up a **Timer** after answering a question. Use it to rewind to your most recent mistake. It restores your score, hearts and streak to where they were before that question. You’ll replay the questions from that point onward.

## Bring your own quiz

Write each question as a paragraph, followed by a list of answers. Bold every correct answer. You can use one or several correct answers per question.

For Word (`.docx`), use a bulleted or numbered list. For Markdown (`.md`), follow this example.

```markdown
Which of these animals are birds?

- **Penguin**
- Koala
- **Ostrich**
- Dolphin
```

The file picker remembers the last folder you selected. If that folder disappears, it falls back to Documents.

**Generate Quiz** is optional. It sends your pasted study material to OpenRouter to generate questions in Czech. Enter an OpenRouter API key or set `OPENROUTER_API_KEY` before launching the game. You can save the generated quiz as Markdown.

## Controls

| Key | Action |
| --- | --- |
| 1–9 | Toggle the corresponding answer |
| Enter | Submit an answer or advance |
| E | Open or close your inventory |
| R | Use a Timer if you have one and have made a mistake |
| Enter or Space | Skip the K.O animation |
| F11 | Toggle fullscreen |
| Esc | Close Settings or leave fullscreen |

## Settings and progress

Use the gear icon to choose **Default**, **Dark** or **White**. These themes change the interface colours while the campus keeps its animated weather and day–night cycle.

Choose **Arcade**, **Post-Punk**, **Thrash Metal** or **Power Metal** and adjust music and sound effects independently.

Open **Statistics** from the main menu to review past rounds and overall results. The game saves round history locally in `user://quiz_statistics.csv` and preferences in `user://audio.cfg`. In the Godot editor, select **Project → Open User Data Folder** to find them.
