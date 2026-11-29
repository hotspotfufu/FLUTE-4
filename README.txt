FLUTTE - all game assets in one package (Godot 4)

HOW TO ADD: copy the whole "flutte_assets" folder into the root of the Godot project (res://flutte_assets/).
Godot imports every model automatically. All paths inside the scripts already point to res://flutte_assets/...

characters/flutte/
  Flutte_soft_style_rigged.glb  - hero. Animations: Idle, Idle_LookAround, Idle_TailWag, Idle_Stretch, Idle_Bounce,
                                  Idle_Long, Walk, Run, Jump, Fall, Land, Swim, StaffAttack, TailAttack, Hurt, Defeat, Victory
  flutte_idle_fidgets.gd        - attach to Flute's node: stands still, plays a random fidget every 4-12 s

enemies/spider/
  Spider_soft_style_rigged.glb  - Animations: Idle, Walk, Run, Attack, Hurt, Defeat

enemies/snail/
  Snail_soft_style_rigged.glb   - Animations: Idle, Crawl, Hurt, Defeat, ShellRoll (special attack, rolls in place;
                                  move the snail forward in code while it plays)
  snail_roll_dust.gd + dust_puff.png - attach the script to the snail: dust appears ONLY during ShellRoll

levels/underwater/
  underwater_level.tscn         - animated background: water shader, swimming fish, rising bubbles.
                                  Add floor collision at about y = 600 px (picture is 2172 x 724).

Every character keeps its own file on purpose: each enemy is placed in a level many times, and Godot needs
one scene per character to do that. Set looping animations (Idle, Walk, Run, Crawl, Fall) to loop in the
import settings or in code (the included scripts already do this for Flute and the snail).
