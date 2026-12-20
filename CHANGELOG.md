# Changelog

## 2.2.0

- Turm on the Mac now answers Tab completion and project action requests from the iPhone and iPad app. In the app, Tab (on the key bar or a hardware keyboard) completes the word at the cursor from the Mac: a single match is typed in, and several fill in what they share and are offered as a row to pick from. The grey history suggestion still takes priority when there is one.
- The project bar's actions, such as Build, Test and Run, appear above the composer in the app for a Mac shell in a recognised project, with the rest in a menu.
- The iPhone and iPad app has a new look on iOS and iPadOS 26, with Liquid Glass tabs, buttons and a floating composer that shows how long a running command has taken.
- Find in Session in the app searches every command and its output in a Mac session, or an SSH session showing Turm blocks, and steps through the matches.
- Tapping a block's changes in the app opens the staged and unstaged diff, and the branch chip has a menu to switch branches, show changes or copy the branch name.
- On the iPhone Duo the app uses the whole display in every posture. Open, the sessions sit on one side of the fold and the output runs the full width around the clock. In tabletop the output takes the upper screen and the composer, recent commands and shortcuts sit below the fold. Closed, the session's buttons and tabs sit in the strip under the clock.
- On iPad and the open Duo the session's tab strip lines up with the sidebar's bar, and the sidebar search stays at the top instead of covering the last rows.

## 2.1.8

- The bar above the input shows the Python virtual environment or conda environment your shell has active, such as `.venv` after `source .venv/bin/activate`. Click it to deactivate the environment, copy its path or name, or open its folder. It follows `deactivate` and `conda deactivate`, appears inside SSH sessions, and also shows in the iPhone and iPad app, for both Mac sessions and direct SSH connections.

## 2.1.7

- Tab steps through the grey history suggestion again, one step at a time, as it did before 2.1.6. 2.1.6 made Tab ask the shell for completions before using the suggestion, which broke that.

## 2.1.6

- Output from programs that draw their own full-width lines, such as claude without its full-screen mode, no longer wraps onto an extra line. Symbols the terminal font lacks (the record dot, the corner mark, spinner stars and similar) were drawn in a fallback font wider than a character cell, so a line sized to the exact column count overflowed. Each glyph is now fitted to the cell, or two cells for wide characters.
- Command-C copies output selected in another pane of a split, and in a pane where a command is running, instead of playing the error sound. Selecting output in one pane clears the selection in the others.
- Tab lists what is actually in the folder you have typed, and only steps through the grey history suggestion when there is nothing to complete. The Right Arrow key still takes the whole suggestion.
- Commands typed inside an SSH session are kept in a history of their own for that host, not in your local history. Leaving the session no longer leaves them in the local suggestions and up-arrow list, and suggestions and completions inside the session come from that host's own history.
- Saved sudo passwords are offered for sudo-rs's "[sudo: authenticate] Password:" prompt, and for sudo run after another command, as in "cd /etc && sudo nano hosts" or "time sudo apt update".

## 2.1.5

- Accepting a completion with Tab, Enter or a click no longer adds a space after it, so you can keep typing the next part of a path or word straight away. An open quote is still closed.
- nano and other ncurses programs stay on screen instead of flickering to black. They briefly leave and re-enter the alternate screen to redraw after a resize, and Turm used to treat that as the program finishing, resize it back and start the cycle again.
- Text in full-screen programs is drawn at the screen's resolution again instead of blurry at 1x on Retina displays.
- Zoom: Command-= and Command-- make terminal text larger and smaller, and Command-0 returns to the actual size. A short indicator shows the size, and the setting is remembered.
- Closed tabs and panes no longer leave their shell behind as a zombie process until Turm quits. Enough of them could stop new shells from starting.
- A bash session no longer gets stuck before its first prompt, or with a finished command still shown as running, when the window is resized while Turm is busy. The resize signal interrupted the shell integration's write part way through, losing the marker Turm waits for.

## 2.1.4

- Control+C copies selected output, as in other terminals, and drops the selection so the next Control+C interrupts as usual. It works in block output, while a command runs and in full-screen programs; with nothing selected it still clears the line or interrupts, and it no longer beeps.
- The completion list narrows as you type instead of keeping entries your typing ruled out, and Tab only takes an entry that still fits what is on the line.

## 2.1.3

- Tab completion comes from your own shell, loaded with your configuration: zsh's completion system, bash's programmable completion or fish's completions, with their descriptions. Turm's own completions cover its SSH and shortcut syntax and anything the shell has nothing for.
- The completion list opens by itself while you type. Tab takes the grey suggestion first, then the highlighted item, and Enter still runs the line.
- History suggestions only offer commands that can work where you are: a line whose folder, script, command or file paths do not exist here is skipped, and commands you ran in the current folder come first. History is read from your shell's own history file, and Turm remembers the folder of each command it ran.

## 2.1.2

- Programs that draw their whole window as kitty images, such as terminal-browser and t3-term, show every frame instead of a black pane. A frame sent again under the same image ids now replaces the picture, and so does a frame edited in place.
- Requests for terminal settings (DECRQSS) are answered instead of being mistaken for Sixel images, and the alternate screen modes report whether they are on.
- Colours 16 to 255 use the standard xterm palette everywhere, so a program looks the same in block output and full screen, and colour queries report the colours that are drawn.
- Programs that ask through XTGETTCAP learn that styled and coloured underlines, cursor shapes, synchronized output and clipboard writes are supported.

## 2.1.1

- Full-screen programs such as Claude Code, vim and less draw their text again. Since 2.1.0 the pane stayed black with only the cursor showing, because the full-screen view never redrew its text.

## 2.1.0

- With the sidebar collapsed, a top bar shows the space menu, a chip for each shell and a dock button. The sidebar can also pop out over the card. Appearance settings turn either one off, but not both, and the sidebar has a hide button at its top.
- One graphics engine now draws Kitty images on macOS and iOS, in block output and in full-screen programs. It handles animation, image quotas, cropped Unicode placeholders, every delete mode, and shared memory images sent with an offset or size. Images can sit above or beneath the text, and block output stays complete while a full-screen program is up.
- Sixel images are decoded by Turm, with size limits checked before anything is drawn. Programs that ask about graphics support get an answer, and iTerm2 images accept percent sizes and the option to leave the cursor where it was.
- Pairing a phone asks you to compare the check code on both devices, and the Mac stores the device only after the phone confirms. A device that is already paired is refused before anything is stored, and the plain AES cipher suite is no longer offered.
- Remote access is stricter. Uploads only land in the folders you chose, file reads are bounded, idle connections are cut off after repeated strikes, terminal sizes from a phone are clamped, and links and clipboard writes from remote output ask first.
- The iPhone and iPad app tries every known address of a Mac at once and keeps the first one that answers, and it reconnects sooner after a drop. The Mac retries its listener faster when the port is still busy, and a successful pairing clears earlier failed attempts.
- Saving the workspace happens off the main thread, and output rendering and escape scanning do less work.

## 2.0.2

- A full-screen program such as Claude Code no longer opens as a black pane that only fills in after the pane is resized. The program is told the size the pane really ends up at, even when the pane changes size several times while it opens, and the pane is redrawn once it has its final size.

## 2.0.1

- The search popup opened with Cmd+T stays on screen when the sidebar is collapsed.

## 2.0.0

- Saved spaces are shared across windows, and a space is shown in one window at a time.
- The sidebar slides over the card.
- Images a program sends to the shell are drawn. A full-screen terminal GUI is one picture, sized to the pane, and clicks land where they are drawn.
- Tmp keeps a fresh shell when its last one exits.
- Finder registers the folders on an external disk so the disk keeps its own icon.
- On iPhone and iPad, the session list sits in the app chrome, with back, the keyboard and the session menu in the strip.
- The pairing code closes from Done.

## 1.5.0

- Turm remembers your windows, tiles and shells and brings them back after a quit or a crash, along with recent blocks and each pane's working directory.
- Git changes sit in a menu on the block header. It shows unstaged, staged or single-commit diffs with the changed words picked out inside each line, and it can create a new branch.
- A file sidebar lists the shell's folder, on this Mac or over SSH. Show or hide it from the folder chip.
- Files open in an editor with syntax colours, and images and videos open in a viewer. Saving writes back to the host.
- Copy, move and drag files between the Mac, SSH hosts and the sidebar. A transfer list shows progress and speed and lets you cancel.
- A paired iPhone or iPad can list a Mac shell's folder, read a file, ask for a git diff, and upload into a folder you pick. Uploads are off until you turn them on in Settings, and anything outside that folder is refused.
- The iOS app posts a notification when a command finishes in a Mac shell it is attached to, and remembers the SSH hosts you had open. They come back disconnected.
- Popover menus open again after closing.

## 1.4.1

- iPad sessions can be dragged into another window or out to a new one without closing, and chrome has a right click menu.
- The iOS bars follow the system's vertical bar column and the foldable top inset, sheets keep their bar on top, and menus stay over their own column.
- Pointer wheel scrolling works in full-screen programs, and Shift+Return or the key bar inserts a newline without submitting.
- Keys typed into a program that exits before reading them no longer land on the next prompt.
- The Finder extension can copy the selected paths, toggled in Settings.
- Git status works on external drives that ignore ownership, and unreadable folders say how to grant access.
- CI and releases build on Xcode 27.
