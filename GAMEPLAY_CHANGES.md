# FLUTTE: gameplay changes to make (Kirby-style side-scroller)

Read this whole file, look at how the current project is built (2D or 3D nodes, existing player,
enemy, wave, HUD and joystick scripts), then make these 8 changes. Keep what already works.
Use the new assets in `res://flutte_assets/` (see README.txt there). Flute's model now has a
**Swim** animation in addition to: Idle, Idle_* fidgets, Walk, Run, Jump, Fall, Land,
StaffAttack, TailAttack, Hurt, Defeat, Victory.

Reference: Kirby's Return to Dream Land Deluxe. The player walks right through long, linear
stages, can ignore most enemies, collects things along the way, and reaches a goal door at
the end. The final stage ends with a boss.

---

## 1. Water does not hurt Flute: he swims

- Remove all damage, death or respawn caused by touching water. Water is a swim zone (Area).
- Inside water:
  - gravity × 0.25, falling speed capped low (slow sink)
  - horizontal speed × 0.6, with smooth acceleration (a little drag)
  - pressing **Jump** gives a small upward paddle stroke and can be repeated (like Kirby swimming)
  - play the **Swim** animation (looping); use Idle when he isn't moving
- Getting out: when Flute is at or near the water surface (head above the surface line) and
  Jump is pressed, he does a **full normal jump** out of the water.
- Add a small splash effect on enter and exit if easy, but it's optional.
- Only real hazards (spikes, pits with no floor, enemy attacks) cause damage. Water never does.

## 2. Jumping on enemies hurts the enemy (stomp), not Flute

On contact between Flute and an enemy body:

- **Stomp:** if Flute is **falling** (vertical velocity pointing down) **and** his feet are
  above the enemy's vertical middle at the moment of contact:
  - the enemy takes damage (small enemies like the spider and snail are defeated in 1 stomp;
    play their **Hurt** or **Defeat** animation)
  - Flute bounces up (about 70% of a normal jump; holding Jump gives a full jump)
  - Flute takes **no** damage and gets 0.2 s of invulnerability so he can't be hit by the same enemy right away
- **Side or below contact** (any other contact): Flute takes damage as before, with knockback
  away from the enemy, plays **Hurt**, and blinks invincible for about 1.2 s.
- Attacks (StaffAttack, TailAttack) still damage enemies they hit.
- Snail exception: while the snail plays **ShellRoll**, stomping it doesn't hurt it; it bounces
  Flute off instead (no damage either way).

## 3. No enemy waves: linear scrolling levels

- Remove the wave system completely, including "defeat all enemies to continue", enemy spawn
  waves, arena locks and any counters that block progress.
- Each level is one long stage scrolling left → right, built from the level art and
  platforms. Enemies are **placed** at fixed spots along the stage.
  - Enemies only start moving when they come near the screen (within about 1 screen width of the camera).
  - Defeated enemies stay gone (no respawn while that part of the level is on screen).
  - Every enemy can be **jumped over or walked past**. Nothing forces a fight.
- At the far right end of each level there is a **goal door**. Touching it plays Victory, then
  loads the next level.
- Level order ends with the **final boss stage**: a normal short stage that leads into a boss
  arena. Only in that arena does the camera lock and the exit stay closed until the boss is defeated.
- Keep health, lives and pickups if they exist. Falling into a bottomless pit costs one health
  point and respawns Flute at the last safe ground.

## 4. Fix the touchscreen joystick (it freezes in one direction)

The joystick currently locks onto a direction. Rewrite it as a proper analog stick:

- Track the **touch index** that started on the joystick and only follow that finger.
  Other fingers (attack buttons) must never move or reset the joystick, and the joystick must
  never block the buttons. Both must work **at the same time** (multi-touch).
- On every drag event, recompute the vector: `(finger - stick_center)`, clamped to the stick
  radius. Never latch or remember the first direction. Changing direction left ↔ right during the
  same touch must work instantly.
- Movement uses the horizontal part only: `x = clamp(vec.x / radius, -1, 1)`, with a dead zone of 0.15.
  Pushing down (y > 0.6) can mean crouch or drop through a platform, if those exist.
- Walk when `|x| < 0.7`, run when `|x| >= 0.7`. Flip Flute to face the direction of `x`.
- On release (that touch index lifted, or touch cancelled), reset to 0 and release all move
  actions. If the app loses focus, also reset.
- If the code uses Input actions, use `Input.action_press("move_right", strength)` /
  `Input.action_release(...)` and make sure left and right are never both held at once.
- Test: hold the stick and slide left/right repeatedly; press attack buttons while holding the
  stick; Flute must keep moving and attacking.

## 5. HUD: attack buttons in a single row at the bottom

- Joystick: bottom-left corner.
- All action buttons in **one horizontal row along the bottom-right**, same size, evenly spaced,
  in this order from left to right: **Staff, Tail, (any others), Jump**. Jump is last (rightmost)
  and slightly larger.
- Size: button diameter ≈ 13% of screen height, spacing ≈ 2% of screen width, bottom margin ≈ 4%
  of screen height. Respect phone safe areas (notch, home bar).
- Nothing else floating over the middle of the screen. Health and lives move to the **top-left**,
  small, like Kirby's HUD.
- Buttons are semi-transparent (about 75% opacity), brighter while pressed.

## 6. Kirby-style camera and scale

- **Side view**, looking straight at the level. Use an orthographic camera, or a perspective
  camera with a narrow field of view (about 25°) placed far back, so nothing is distorted.
- **Flute's size:** about **17% of the screen height** when standing.
- **Ground placement:** the ground Flute walks on sits about **28% up from the bottom** of the
  screen, so you see lots of level ahead and above him.
- **Horizontal follow:** smooth follow (position smoothing / lerp around 5–6 per second).
  **Look-ahead:** the camera shifts about **18% of the screen width** ahead of the direction Flute
  faces, and eases over (about 0.5 s) when he turns around. He is never at the screen edge.
- **Vertical follow:** don't move the camera for normal jumps. Use a vertical dead zone;
  adjust height smoothly only when Flute **lands** on a higher or lower platform, or goes more
  than about 35% away from the screen center (big falls and climbs).
- **Limits:** clamp the camera to each level's bounds so you never see past the start, end, top
  or bottom of the level art.
- **Parallax:** background layers scroll slower than the ground (far sky ≈ 0.1, far scenery ≈
  0.3, mid scenery ≈ 0.6, ground = 1.0). Slightly blur and fade the farthest layers.
- **Boss arena:** camera locks to the arena.


## 7. Replace two enemies with the new models

- **Spider:** replace the spider enemy's current model with
  `res://flutte_assets/enemies/spider/Spider_soft_style_rigged.glb`.
  Map its behavior to the new animations: Idle, Walk (moving), Run (chasing), Attack, Hurt, Defeat.
  Keep its existing gameplay (health, damage, hitbox), adjusting the collision shape to fit the new model.
- **Mushroom enemies → snails:** every mushroom enemy becomes a snail, in the same spots.
  Use `res://flutte_assets/enemies/snail/Snail_soft_style_rigged.glb` and attach
  `snail_roll_dust.gd` to it. Animations: Idle, Crawl (moving), Hurt, Defeat, ShellRoll.
  Snail behavior: crawls slowly back and forth on its platform (turns at edges and walls).
  When Flute is within about 4 body-lengths in front of it, it sometimes (not every time) does
  **ShellRoll**: it rolls forward fast along the ground for the length of the animation, using
  the dust only during the roll, then pops back out and rests about 2 s before it can roll again.
  Remove the mushroom enemy scenes from the levels once all are replaced (keep the files if
  something else uses them).
- Stomp rules from section 2 apply to both (stomping a rolling snail only bounces Flute).

## 8. Ninjas: fun, fair, skippable (Kirby-style enemy behavior)

Keep the ninja enemies and their models. Change how they behave so they never gang up on Flute:

- **Placement:** ninjas are spread out along the level in small spots (usually 1, at most 2
  close together), never a crowd. Remove any spawners that keep sending ninjas.
- **Home zone:** each ninja patrols or waits in its own short zone. It notices Flute when he is
  within about 1.5 screen-heights, chases only a short distance, and gives up and walks back home
  if Flute runs past (no chasing across the level).
- **Only one attacks at a time:** use a simple attack token. At most **1 ninja** (2 on later
  levels) can be attacking Flute at any moment; the others wait, pace or taunt in place until the
  token is free.
- **Telegraph every attack:** before striking, the ninja pauses and winds up for about 0.4-0.5 s
  (a pose, flash or "!"), so Flute can jump, block or dodge. After attacking, a cooldown of
  1.5-2.5 s (randomized) before it can attack again.
- **Easy to skip:** ninjas are short enough to jump over, never block narrow paths, and never
  lock the camera or the exit. Flute can run past all of them to the goal door.
- **Easy to beat if you want:** stomping (section 2) or 2-3 Staff/Tail hits knocks a ninja out;
  defeated ninjas don't come back.
- **Ranged ninjas** (if any throw stars): throw at most one projectile at a time, slow enough to
  jump over, and only when on screen.
- Difficulty can rise slowly through the levels (a bit faster, shorter cooldowns), but never more
  than 2 attacking at once, except in the boss fight.

## Movement feel (Kirby-like)

- Walk, then run at full stick; quick acceleration, short slide-to-stop.
- Variable jump height (releasing Jump early cuts the jump short), 0.1 s coyote time,
  0.1 s jump buffer, good air control.
- Animations: Idle with random fidgets (`characters/flutte/flutte_idle_fidgets.gd`), Walk, Run,
  Jump (going up), Fall (going down), Land (on landing), Swim (in water), Hurt, Defeat.

## Done checklist

- [ ] Falling in water → Flute swims, no damage, can jump back out
- [ ] Landing on an enemy from above → enemy hurt or defeated, Flute bounces, no damage to Flute
- [ ] Walking into an enemy from the side → Flute is hurt
- [ ] No waves; enemies can be skipped; goal door at the end of every level; boss at the end
- [ ] Joystick moves freely left and right, never freezes, works while pressing buttons
- [ ] Action buttons in one row along the bottom-right; health and lives top-left
- [ ] Camera: Flute about 17% of screen height, look-ahead, smooth follow, clamped to level bounds
- [ ] Spider uses the new model; every mushroom is now a snail that crawls and sometimes shell-rolls
- [ ] Ninjas spread out, only one attacks at a time, attacks are telegraphed, they can be skipped or knocked out
