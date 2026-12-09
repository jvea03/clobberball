# Clobberball (iPad / web)

A 5-a-side, no-whistle arcade soccer brawler for Godot 4.7, set up to play in Safari on an
iPad. All art, sound and music are generated in code, so there are no asset files.

**Play:** https://jvea03.github.io/clobberball/ — open it in Safari, hold the iPad sideways,
and use Share > Add to Home Screen for a full-screen icon.

Touch controls: drag anywhere on the left side to move; the right-side buttons are
SHOOT (hold, let go in the blue), PASS, LOB, DASH and ITEM. Without the ball they become
SLIDE, SWAP and CHECK. The pause button is top right. Keyboard and gamepad still work.

**Clobber Cup:** pick a team from the title screen's CLOBBER CUP option and play a
four-team knockout: win your semi-final, then beat the winner of the other semi in the
final to lift the trophy.

Every push to `main` runs `.github/workflows/pages.yml`, which installs Godot on GitHub's
servers, runs the headless tests, exports the web build and publishes it to GitHub Pages.

Run the tests locally:

    godot --headless --script res://tests/sim.gd
