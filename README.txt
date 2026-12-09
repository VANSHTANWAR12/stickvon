PONG OVERDRIVE
Godot 4.7.2 • Compatibility renderer

RUN
Open project.godot in Godot 4.7.2. Let the editor import the two WAV files
and the icon, then press F5. Play Solo starts Overdrive against the CPU,
Local Multiplayer starts a two-player match, and Game Modes lists all seven.

DEFAULT CONTROLS
Player 1   W/S move, Q dash while moving, E hold to charge.
Player 2   Up/Down move, Enter dash while moving, / hold to charge.
R         Restart or rematch.
Esc       Pause or resume. Use arrows and Enter to navigate menus.
Touch     The match shows on-screen movement, dash, charge, and pause
          controls on touch-enabled devices. Rematch is available in results.

Charge activates on a sufficiently charged paddle return. Moving during
the return can curve the shot. Classic and Local Multiplayer retain
unmodified Pong rules. Remap keys in Settings. Esc cancels key capture.

MODES
Classic          Play to the configured winning score against the CPU.
Overdrive        Play to the target with charge, curve, and collectible modifiers.
Survival         Score through eight progressively harder waves. The CPU wins
                 if it takes three lives.
Chaos            Random modifiers activate during the match.
Boss Rush        Win three points against each of three opponents. A boss wins
                 the run by scoring three points in its round.
Local Multiplayer  Two-player first-to-target Pong on one device.
Practice         Train against a configurable CPU and starting speed.
                 Goal crossings reset the ball without keeping score.

POWER-UPS
Multiball adds an extra projectile; the next goal ends the rally.
Giant and Shrink temporarily change paddle size and collision dimensions.
Boost increases movement speed. Slow Ball reduces ball travel speed.
Freeze briefly stops the opponent. Shield reflects one incoming goal.
Teleport moves the owner's paddle toward the ball. Gravity bends the ball.
Fireball and Curve empower the next return. Double scores two on a goal.
Recharge clears dash cooldown. Phase shows a faint ball outline in midfield.
Active powers display the player, name, and seconds remaining in the HUD.

FEATURES
Seven procedural arena themes, animated lighting and arena effects, adaptive
rally intensity, ball and paddle trails, hit and goal effects, charge/dash
meters, a live menu demo, tiered AI, a pause menu, and post-match statistics.
The master, music, and effects levels are separate. The original soundtrack
is a short synthesized loop with a rally-driven rhythm layer. The project
uses procedural artwork, Godot's fallback font, and the included cue files.

Customization and settings persist in user://overdrive.cfg. The effects
settings include reduced motion and flashing, screen shake, glow, particles,
CRT scanlines, color separation, and optional critical-save slow motion.

VALIDATION AND LIMITS
Tested in Godot 4.7.2 on Windows. Scripted checks covered the seven modes
and themes, five AI profiles, all 14 power-ups, pause and resume, saved
settings, fast collisions, both goals, and glancing-paddle collision audio.
The game also ran graphically in the OpenGL Compatibility renderer.
The Android preset is included. An Android APK still requires Godot's Android
export templates, Android SDK, and Java SDK configured on the export machine.
Touch play has not been tested on physical Android hardware.
