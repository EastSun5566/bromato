# Bromato

Bromato is a small arena survival game made with Godot 4.6.3 and GDScript. Collect XP and buy upgrades between waves, then defeat **The Anchor** before the third wave ends.

## Play locally

Open `project.godot` in the standard edition of Godot 4.6.3 and press **F5**.

- **WASD / arrow keys** move. Your weapon fires automatically.
- **Esc** pauses or resumes combat.
- **Mouse / arrow keys + Enter** select upgrades and shop items.
- **SFX: ON / OFF** in the start and pause menus toggles sound effects for the current session.

Each run starts with the **Pulse Blaster**. Buy the **Arc Ring** for 8 coins at either shop to equip a second weapon that clears up to three nearby enemies at a time.

Orange **Dashers** appear in waves two and three. When you see an orange path, move sideways before the dash, or intercept it with a ready Arc Ring.

**The Anchor** arrives halfway through wave three. Move away from purple circles before they burst. Get within 360 px to make the Pulse Blaster prioritize the boss.

Bright segments show how close an enemy warning is to firing. White marks confirm weapon hits, and an orange outline and health readout show when you take damage. Browser audio starts after you interact with the game.

## Build the Web version

Install the matching export templates in **Editor → Manage Export Templates**, then run these commands from the repository root.

```sh
mkdir -p builds/web
godot --headless --path . --export-release Web builds/web/index.html
python3 -m http.server 3000 --bind 127.0.0.1 --directory builds/web
```

Open [localhost:3000](http://localhost:3000) in a desktop browser with WebGL 2. The export uses single-threaded WebAssembly.

## Run tests

```sh
godot --headless --path . --import
godot --headless --path . --script res://tests/run_tests.gd
```

## Deploy to GitHub Pages

Set **Settings → Pages → Source** to **GitHub Actions**. Run **Deploy Web game to GitHub Pages** from the **Actions** tab to deploy for the first time. Later pushes to `main` run the tests, build the game, and deploy automatically.
