# Story slideshows (THE STORY SO FAR)

Main menu entry THE STORY SO FAR plays the prologue: one page per storyboard textbox, scene
art full screen (cover-fit, slow calm Ken Burns drift, cross-fade between scenes), text typed
into a green holo lower third in the owner's exact wording (mixed case). Any key/click reveals
the whole text, then advances; ESC skips everything; the menu comes back at the end.

## Sources
- Text: `art_source/story/OMF2100_Historical_Prologue.odt`. Parsed structure:
  level-1 heading `Chapter ...` = chapter label, level-2 heading `NN. Title` = scene NN,
  paragraph `Textbox NN | text` = one page. Asset/illustration notes are ignored; a heading
  starting with `Note` ends the story.
- Images: `art_source/story/<NN>.png` (`1.png`, `01.png`, or the `Asset:` file name), one per
  scene. A scene without an image keeps the previous scene's image; with none at all the
  player shows a dark holo grid.

## Rebuild after adding images or editing text
```
env -u PYTHONPATH -u VIRTUAL_ENV uv run -q --no-project --with pillow \
    python tools/conversion/build_story.py prologue
```
Writes `data/story/prologue.json` (`pages`: scene, chapter, title, image, text) and
`assets/ui/story/prologue_NN.webp` (<=1920 wide, WebP q82). New stories: add the ODT to
`SOURCES` in the script (or name it `<id>.odt`).

## Playing a story from code
```
StoryPlayer.play(parent, "prologue", func() -> void: get_tree().change_scene_to_file(...))
```
`scenes/ui/story_player.gd` (CanvasLayer 50, eats all input while open, emits `finished`).
Dev: `-- --story=prologue --story-page=N` (1-based, text fully shown) from the main menu scene.

## Music
OMF:2097 cutscenes play END.PSM (upstream `src/game/scenes/cutscene.c`:
`music_tracker_play(PSM_END)`). The player stops the current track, plays
`assets/audio/story_theme.ogg` if an own track exists, else the local original rip
`assets/audio/unlicensed/original/end.ogg` (git-ignored, temporary), and restores the
previous (menu) track when the story ends.

## Image placement
`art_source/story/images.json` maps each image number to the first page (1-based) it appears on; the image stays until the next mapped one. Images follow the text content, not the ODT scene numbers. Re-run `tools/conversion/build_story.py` after editing it.
