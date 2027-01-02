# OpenECS-examples

Examples for writing [OpenECS](https://github.com/omerfuyar/OpenECS) plugins, one at a time. Read them in the order. `c` ones first, about core features of OpenECS. Then `s`, about [std plugins](https://github.com/omerfuyar/OpenECS-std) of OpenECS.

- `c1_hello`: a preset and a panel in Lua.
- `c2_native`: the same panel in C, a native plugin.
- `c3_ui`: ui's controls, among them one toggle, number and slider of two things that differ, a slider that stands and shows a level, a field of several lines, a tree whose nodes are renamed in their rows, a table and a tree of which several rows or nodes are chosen, a graph whose bars stack numbers, a scroll element that scrolls sideways, a popup of ui's elements whose rows show tooltips and drag onto the panel, and menus of the panel that the core shows, in Lua and in C, on the GPU; `preset_tiles.lua` shows lists with columns, a shelf and a long palette of colours, `preset_pixels.lua` draws them into pixels, `preset_narrow.lua` shows them in narrow panels, where a row without the room goes on to a next line, and `preset_keys.lua` binds Escape, which still ends a drag of a value alone.
- `c4_settings`: settings, from Lua and from C, their layers, for every tool or for one, their limits and checks of their own, and the warning for a value that a setting does not take.
- `c5_services`: services, functions that plugins share, and functions that a plugin gives another to call later, which run nothing once their plugin is disabled.
- `c6_keys`: keys that a plugin binds, for its panels, after the prefix and for the whole tool, the same key from two plugins, which neither runs until the preset binds it, a panel that asks for the next key press and says what the key runs, in Lua and in C, a panel type's items in its menu, and texts that name functions in braces and show the keys that run them now, as the user's keyboard labels them.
- `c7_events`: events, from Lua and from C.
- `c8_state`: a panel's saved state, which the session keeps. `preset_opened.lua` shows a panel of the tools that you opened, in Lua and in C.
- `c9_drag_drop`: drag and drop between panels, and files from a file manager.
- `c10_text_input`: typed text and input methods.
- `c11_popups`: popups, a menu and its submenu, and a finder that a field in the title bar opens, that takes typing and that asks with a message dialog before it forgets a colour, in Lua and in C; the title bar's menus that the preset names, filled by the plugin's items in groups, with a submenu made when it opens and a label and a state that functions give; and a colour that the user picks from the screen.
- `c12_sketch`: a whole tool, `sketch_c` in C and `sketch_lua` in Lua, which do the same things.
- `c13_workers`: workers, Lua scripts on threads of their own, here four that count primes at once while the panel stays free.
- `c14_structs`: structs, plain data of a C plugin that Lua uses as cdata of its own type, with fields, methods and operators.
- `c15_board`: a board of blocks and wires, built with ui's board in Lua and in C: choosing, moving, wiring and zooming, a frame that moves with the blocks inside it, and a refused wire that says why by the pointer.
- `c16_components`: a component of ui's elements shown three times, in Lua and in C: ids kept apart by a scope, each counter's state kept by ui, also while a closed section hides it, a section that builds its body only while open, a tree in a component, `disabled` passed down, a drop on a property, and a panel type's `afterShow` and `beforeEvent`; `preset_looks.lua` shows one whose controls open a menu, a popup and a colour picker, in a panel and in a popup, and whose callbacks find their panel there too; `preset_careless.lua` adds a panel that does not tell ui that it closes.
- `c17_misuses`: mistakes in what a plugin gives the core, from Lua and from C, and what the core says of each; a panel that fails, with the card in its place; and a panel and a function that make a mistake as another plugin opens or calls them.
- `c18_pointer_lock`: a view that the mouse turns while the pointer is locked to its panel, in Lua and in C, and everything that gives the pointer back; keys that turn it by their places, on every keyboard layout, and a pointer of its own in place of the system's.
- `c19_headless`: a tool that counts the words of files, in a panel, and without windows, where a script gets them on standard output, in Lua and in C; and what says why it does not open without windows.
- `c20_outside`: a to-do list whose functions are offered outside the tool, in Lua and in C: a script calls them from the command line, and a panel, as a server for another program would.
- `c21_gpu`: a triangle and a picture that a C plugin draws with OpenECS's own GPU functions, from buffers, textures and compiled shaders, which plugins such as gpu stand on.
- `c22_states`: a door's states as boxes with arrows between them, built with ui's board in Lua and in C: a drag from a box's edge makes an arrow, a loop or a new box.
- `c23_timeline`: a song on ui's strip of time, in Lua and in C: a ruler that moves and zooms, marks that drag, and bars of its loudness that the plugin draws itself.
- `c24_canvas`: a picture of a few pixels on ui's canvas, in Lua and in C: the wheel zooms it, the middle button moves it, and a click paints a pixel.
- `s1_terminal`: textgrid.
- `s2_media`: the loaders image, whose files with frames are GIF and Aseprite's, and audio, with draw and mixer; and small pictures of files read in the background, from Lua and from C.
- `s3_network`: net, over TCP and UDP, a connection watched so its answer is taken as it arrives, which closes with its plugin, and what net says of connections that fail.
- `s4_model`: gltf, with draw's lines.
- `s5_files`: the files panel, where names are typed in a file's tile, and what a tool does with its files, from Lua and from C; fs's files and folders, and its recursive watch from Lua and from C; fs's kinds of file, registered and extended from Lua and from C, and the panel's pictures and New from them.
- `s6_web`: web's HTTP and HTTPS requests, with a certificate that it is told to trust, its redirects, and its WebSocket connections, against servers it serves itself with net.
- `s7_first_party`: the first-party plugins: the settings window, also a table and a list with a row for each entry, the panel list, the plugin list, the themes and the launcher, also at a first start, without a tool, and with tools opened from other folders.
- `s8_gpu`: GPU panels with gpu, in Lua and in C: shapes, clips, sharp and smooth textures, styled text, and an icon of ui's; `preset_words.lua` shows the same styled text, and the signs of a font with colours, drawn by gpu and by draw, which look the same, and `preset_wave.lua` a text on a wave, which a plugin in C draws itself from draw's glyphs.
- `s9_gpu_model`: a glTF model on the GPU with its own shaders. Drag to turn it.
- `s10_cglm`: cglm's vectors, matrices and quaternions, in Lua and in C. Drag to turn the cube.
- `s11_parse`: parse's JSON, TOML, INI, .env, CSV and XML, written and read back, and base64.
- `s12_compress`: gzip, zlib, deflate, zstd and zip archives.
- `s13_process`: running programs, found on the `PATH` or by a path, with their input, output and errors, a script, `my programs/greet`, and OpenECS itself, on a test that fails; opening and showing a path that is not there; the user's programs for the endings of files.
- `s14_gamepad`: gamepads, and a virtual one that the keyboard drives.
- `s15_hash`: hash's algorithms, on a text and on a file in parts.
- `s16_sqlite`: a database in memory with sqlite.
- `s17_notify`: desktop notifications with buttons, and a tray icon with a menu.
- `s18_regex`: patterns that filter, read, find, replace and split text.
- `s19_markdown`: a Markdown file as a help panel, and its headings.
- `s20_syntax`: C, Lua, JSON and GLSL with their syntax highlighted.
- `s21_video`: a video with its sound.
- `s22_viewer`: an image, a GIF that plays, a sound with its wave and a text in the viewer, each shown as its kind of file says; views of their own, a palette registered from Lua and a dump from C, with `UI_DESCRIBE`, which go when their plugin stops; image files that change while they are shown; and the plugin's buttons in the title bar.
- `s23_console`: the console, with a program's output, links that a plugin gives an entry, from Lua and from C, and a command that opens files.
- `s24_profiler`: the profiler, which measures each plugin, panel and step of the frames.
- `s25_keys`: the key list, by the plugin that each key belongs to, which changes, removes and adds keys, as the user's keyboard labels them, asks before it takes a key that runs something already, and resolves two plugins' clash with Use this one.
- `s26_history`: history's undo and redo, and the History panel.
- `s27_git`: the Git panel on a repository that its test makes: the changes as a tree, commits, pushes, pulls, branches and conflicts, `.gitignore`, the repository's settings and submodules, the files panel's marks, a tool's handlers in C, and a computer without git.
- `s28_mcp`: a picture that an AI agent paints and looks at: functions, in Lua and in C, and files, which mcp serves; its tests talk to it as an agent does.

Each example holds a preset, `preset.lua`, its plugins and its tests. The examples are the tests of OpenECS and its standard plugins too: each test checks what its example shows. OpenECS ships the examples in `examples/`, next to the program. Run one with `--fresh`, so it starts from its preset directly:

``` shell
./OpenECS --fresh --preset examples/c1_hello/preset.lua
```

`c12_sketch` shows two plugins that do the same things, `sketch_c` in C and `sketch_lua` in Lua, so their code can be compared: workspace 1 holds the C canvas, workspace 2 the Lua canvas, and workspace 3 both. Draw with the mouse; the wheel changes the brush size. On a canvas, Ctrl+C and Ctrl+V copy and paste strokes, also between the two plugins, Ctrl+B opens a canvas beside, Ctrl+G gathers every canvas, Ctrl+E exports an image, Ctrl+O imports strokes with a dialog that starts where the last export went, and Delete clears. Shift and a drag carry a canvas's strokes to another canvas, and a canvas takes strokes files dropped from a file manager. Ctrl+Tab switches workspace.

Each example's plugins declare their names without the plugin's own name: `name = "greeting"` in the plugin `hello` registers `hello.greeting`. The build writes a `.luarc.json` here, so an editor with LuaLS completes `require("ui")` and the other plugins' functions.

## See also

[Testing](https://github.com/omerfuyar/OpenECS#testing) section of OpenECS README.md
