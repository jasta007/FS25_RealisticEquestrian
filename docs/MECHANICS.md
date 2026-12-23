# How Realistic Equestrian works

The full rules behind the mod, for players who want the numbers. The [README](../README.md) has
the short version. Most numbers live in the `data/` XML files and can be changed without code.

## Stats

Each of Stamina, Speed, Agility and Temperament has a gene on RLRM's 0.25-1.75 scale, which sets a
ceiling from 40 to 100, and a trained level that works up to that ceiling. A hidden talent budget
caps the four ceilings' total, so the best horses can max one or two stats, never all four.

Players never see a ceiling as a number, only as a word in RLRM's genetics style (Average, High,
Very high...). The words follow the event tiers: 40-54 is Average (Novice), 55-69 High
(Intermediate), 70-84 Very high (Advanced), 85 and up Extremely high (Championship); below 40 is
Low, below 30 Very low, below 20 Extremely low. In RLRM's menu (Shift+O, or R in the
animals tab) a horse gets a section under Pedigree and Genetics: SKILL POTENTIAL on the left
(`Speed  Very high`) and SKILLS on the right (`Speed  60 - Promising`), the four stats in the same
order in both. Potential is genetic, so it uses RLRM's red-to-green scale. Skill is what training
has done so far, so it runs from white (untrained) through yellow to RLRM's greens, with its own words: Untrained (0),
Novice (10), Trainee (25), Amateur (50), Promising (60), Competitor (70), Contender (80), Champion
(90) and Legendary (98 and up). A horse with Speed 20 and Excellent potential is a good young horse,
not a bad one. The stat grid above keeps only RLRM's rows and shrinks to
fit, so the pane doesn't need to scroll.
Looking at a horse shows a Skills box of its own under RLRM's Genetics box, with `Speed  60 - Promising (Very high)` for each stat: the skill in our words, then the potential (that box has no colours). The game's own Animals screen has room for only five rows and RLRM's horse rows take three, so our stats are not shown there. The console's `eqHorses` still
prints exact ceilings, for testing.

RLRM's Meat Quality is hidden for horses, in the menu's genetics column and the look-at genetics
box. Other animals are not affected and nothing is changed in RLRM. `eqMeatQuality show` brings it
back; the choice is saved for your machine in `modSettings`.

## Breeding

A foal born on a farm inherits its four stat genes, and the hidden talent budget, from its dam and
sire through RLRM's own breeding maths (`BreedingMath.breedOffspring`). Each parent's gene is first
pulled 40% of the way back toward average, so two elite parents give a strong foal, not a
guaranteed better one; selective breeding over generations is how the best horses are made. A
sire bought as a straw breeds true to the stats its identifier rolls.

**Starting stats.** The first time the mod sees a horse, each stat is drawn from a bell curve.
Foals start low (around 15), and the centre rises with age to about 50 for a horse of four or
more, with a wide spread. A talented horse's stats lean a little higher, and a stat never starts
above its potential. Starting above 80 is rare: about one horse in 125. Dealer horses start a
few points lower. Horses from an older save whose stats were all still at the old flat 10 draw
new starting stats the next time they are seen. `eqHorses` shows each horse as `bred` or `rolled`.

**Dealer stock.** With Realistic Livestock, the animal dealer keeps 0 to 3 horses of each colour
and gender, rolled again each in-game month and topped up so there are always at least 12 in all
(about 24 on average). A sold-out colour comes back in a later month. Horses over this month's
numbers leave the dealer within the hour. Other animals keep RLRM's own stock.

**Foals.** The Horse maturing setting decides how fast foals grow up:

| | Foal model | Ridden from | Training events | Other events |
|---|---|---|---|---|
| Accelerated (default) | until 6 months | 6 months | 1-2 years | 2 years |
| Realistic | until 1 year | 1 year | 2-3 years | 3 years |

Before a horse can be ridden, the ride prompt gives way to a line saying so and the Ride horse
button is greyed out. Until training events open, its riding bar fills twice as fast, so a young
horse only does light work. The foal model shows once it is in the mod (`data/foals/foal.i3d`);
on a map with its own horse models, horses keep the map's look.

## Training

Every horse trains once a day, at RLRM's daily horse tick.

- **Your riding** is the main way to train every stat. Agility and temperament have their own
  minigames, and stamina and speed come from riding the gallop well (below). A good focused session
  can give up to double what a full day of riding used to; just riding round the gaits trains
  agility and temperament at about a quarter of that.
- **Press Y while riding** to switch the training panel between **Freestyle** (everything),
  the **Stamina**, **Speed**, **Agility** and **Temperament** views (just that stat's training)
  and **Condensed** (only the Exertion bar, with news in a small line above it and a smaller,
  wordless Sprint bar). Every view shows the Exertion bar, and every view trains everything. Help pops
  up at the bottom of the screen the first time you open each view (and the first time you
  gallop); press **H** to see it again (the gallop's help while galloping), and click anywhere to
  move on. One-off popups explain lateral work, collecting and mouse steering the first time each
  key is held while riding, and course and dressage test editing the first time each editor opens.
  Keys in help texts are written as `[[EQ_ACTION]]` and show the player's own binding (the game's
  key name, our default key, or the default gamepad button in gamepad mode; `Help keys:` log lines).
- Welcome popups show the first time you come within 35 m of a horse pen or ride a horse, open
  RLRM's menu with horses on the farm, open its Information tab, open the Events tab, open the Equestrian Staff tab, and open the
  Diseases dialog for a horse. A popup stays until you click through its last page; closed early
  (Esc, getting off), it shows again next time. The **Help popups** setting (Show again) clears
  every seen flag on your machine, so each popup shows once more.
- Jumping doesn't interrupt the gallop: the pace from before take-off counts until shortly after
  landing, so you can jump an obstacle in the way.
- **The riding bar is the horse's energy for the day**, shown as **Daily Training** (the base game's "Riding" and "Daily riding" labels are renamed). Once it is full the horse is tired, the
  line reads "Training (tired)", and it trains no more until tomorrow. Galloping tires it fastest,
  so choose what to work on. A fit horse's bar fills more slowly (up to 1.4 times as long at
  stamina 100). Riding that trains little (walking or cantering over to a facility) costs only a
  quarter of the usual riding bar, rising to the full rate as focused work (stamina, speed, jump
  combos, routines) earns more effort, averaged over about 20 seconds.

### Peak form

- Your own riding is mostly preparation for contests. Minigame work in a stat puts the horse in
  **Peak form** for the month's events: up to **+8** to that stat, in full at a strong session
  (1.5 times a full day of plain riding's work in that stat) and in proportion below it. Just riding
  the gaits gives no form.
- **Once a month:** sessions on several days of a month don't add up. Each stat keeps the best
  session of the month, so at 1 day a month it is simply the day you ride.
- Peak form counts in every event the horse runs that month, including Advanced and Championship
  events that resolve at the month change, and the Events tab's chances include it. It adds to the
  stats the course's checks roll against and to the horse's rating on the day, and may lift a
  stat past its ceiling (to at most 100). It never counts toward which events a horse may enter.
- It shows as **Peak form** in the riding panel and the horse's Skills box, and clears once the
  month's events have run. Freestyle help page 4 explains it (its own popup was dropped, James 2026-11-04).
- Permanent training is unchanged: your riding still trains faster than staff and is the only
  way to take a stat to its ceiling.

### The gallop and the Exertion bar (experimental)

The gallop has three paces, and exertion only builds at a gallop:

- **Pushing** (W from a canter): the full gallop, its top speed set by Speed. Exertion rises, faster
  the higher it is, and plainly faster near the top (an average horse blows about 15 seconds from
  empty; Stamina slows it).
- **Recovering** (S while Pushing): 80% of the gallop's speed, and exertion falls, slowly at first
  and faster the closer it gets to empty, the mirror of Pushing. The horse keeps galloping at an empty bar; W pushes on again.
- **Sprinting** (click the left mouse button three times quickly while galloping, and keep clicking; rebindable as Sprint in Controls): 120% of the gallop's
  speed at Speed 0, up to 150% at Speed 100. Exertion rises slowly at first and ever faster (Stamina slows it, so a fit horse Sprints for longer), so taking it as high as
  you can without crossing the line is the skill. Quick taps ease the rise for a while. The Sprint
  ends when the taps stop, into Recovering, and there is no new Sprint until the bar is empty
  (Pushing is fine).

Pushing up to the line leaves the horse **Fatigued**: it drops to a canter, and it can't gallop until the
bar is empty again. Only a Sprint can run past the line, into the red last-gasp section; a Sprint
that ends there leaves the horse **Blown**: canter only, and while the bar is still past the
line it falls at a fifth of the rate. At a canter or slower the bar falls fast, faster the slower
the gait. The panel lists what you can press now (Sprint ready, S or double tap S to canter), and
the middle of the screen warns **Tiring...** in yellow (in a Sprint from 50%, when Pushing 3 seconds
before the line), **Caution** in red and pulsing (in a Sprint from 75%, when Pushing 1.5 seconds
before the line), and **Fatigued!** in red past the line. Pushing warns by the time left at the
horse's Stamina, so a Push started part way up the bar still gets the whole warning. Slowing from a gallop to a
canter takes one press of S while Recovering with an empty bar, or a quick double tap of S.

The bar shows the gaits too: a line for backing up, standing, walk, trot and canter, then the
gallop section and the red Fatigued section past the line. The marker sits on the gait's line while the bar is
empty, and the section for the current gait lights up (none while standing; the red section lights
while Fatigued or Blown).

**Training on the gallop.** Speed comes from Sprints: every second of a Sprint banks speed effort,
multiplied when it ends by how high it took the bar: x2 half way to the line, rising ever faster to
x10 just short of it (1 + 9 × share^3.17), but only x1 if it ends at or past the line. The panel
shows the multiplier and what the Sprint will bank, and a "Speed x7.3!" burst when it does.

Stamina comes from Pushing and Recovering, at a live Stamina combo from x1 to x5 shown under the bar.
A blue band on the gallop part of the bar shows where to turn the bar round:

- When a gallop starts the band sits somewhere near the top. Switch from Pushing (or a Sprint)
  to Recovering with the bar inside it and the multiplier rises by 0.5, and the band jumps to
  somewhere near the bottom. Switch back to Pushing inside that one for another 0.5, and so on.
- The band is 15 points of exertion wide at x1 and narrows to 6 at x5. Both ends climb with the
  multiplier: the top band from 67-97% at x1 to 78-97% at x5, the bottom one from 12-33% to 38-58%.
- A hit helps you to the next band: after a hit at the top, Recovering falls 1.3 to 1.8 times as
  fast (more at a higher multiplier); after a hit at the bottom, Pushing climbs at 90% down to 70%
  of its rate. A miss takes the help away. So a good run keeps the horse high on the bar.
- Switching before you reach the band, or going past it, drops the multiplier to x1 and puts a
  full-width band at the other end.
- The horse's breath shows the band too: it starts blowing after a hit at the top (the band now
  waits at the bottom) and stops after a hit at the bottom, and blows hard, in quicker, bigger
  puffs, while Fatigued or Blown. It uses the base game's horse step dust, one tight stream per nostril
  under the muzzle, blowing down, forwards and a little out to each side. It is anchored on the upper
  lip bone and turns with the head, so it follows the nose when the horse bends its neck. News shows beside the panel: "Stamina combo x2.5!", "Too early", "Overshot" or "Stamina
  combo lost". The Stamina view also says what to do next ("Push into the band, then Recover").
- Dropping to a canter or slower loses the multiplier at once, though it still brings the bar
  down fastest. Fatigued (or Blown, a Sprint that ends past
  the line) drops it to x1 and stops stamina training until the bar is empty.

### Agility

Agility comes from jump combos: clear jumps one after another (fences, poles, anything solid) for
x2 up to x5. A proper show jump (Riding Hall 2k26's shop jumps, or a map's jump course such as
Elmcreek 25's) trains 1.5 times the agility of a fence, a bale or a parked vehicle. You have 10 seconds to clear the next one; a trot is fine, but stopping, walking or
backing up runs the clock down ten times as fast. A jump is judged once the horse has landed:
hitting something or landing on it takes 3 seconds off the combo clock. Horses jump higher and stay
in the air longer from a canter, and pick up speed faster, so a controlled canter approach can clear
a fence.

### Temperament

Temperament trains anywhere with the **temperament combo** (James, 2026-11-03), built like the jump
combo but from variety. Nothing gives orders: you string together moves of your own choosing:

- a gait change that isn't to a gallop (walk, trot, canter, backing up), held for 1 s;
- standing still, held for 2 s;
- lateral and collected work (half pass, leg yield, shoulder-in, piaffe, passage, collected walk or
  canter, pirouette...), held for 1 s;
- a big turn: half a circle steered one way at one gait (letting go of the steering for 1 s starts
  the count again). Each gait and direction is its own move.

Each new move raises the combo (up to x5) and refills its 12 s bar. A move that is one of your last
3 is fine to ride but neither raises the combo nor refills the bar. Galloping, running into
something (knocked to a stand) or letting the bar run out loses the combo, and no new one starts for
2.5 s. Jumps neither count nor break it. While a combo runs temperament builds at 0.002 effort a
second per step (x5 = 0.01 a second, about a third of a dressage test at x8). The Temperament view
shows the combo, its seconds left and your last moves; Freestyle shows the combo and its bar. A
dressage test takes over while it runs. Walking and backing up still train a little temperament
anywhere.

The most temperament comes from a dressage test. A routine starts when you ride within 12 m of the markers (at least three within 100 m,
chained 60 m from each other, not all in a line), at any pace short of a gallop, and rides
between them. Markers are the shop's dressage arenas (15x30, 20x40 and
20x60 m, A K E H C M B F round the edge, V S R P on 20x60, D (L) X (I) G flat on the centre line,
no collision) or Riding Hall 2k26's letter boards, whose collision the mod takes off. If a course's
start line is nearer than the markers, the course's hint shows instead; a routine under way keeps
the courses quiet until it ends.

**Lateral work** (James, 2026-10-30): hold Shift and press A or D at a walk, trot or canter and the
horse drifts that way at half its forward speed while still facing forwards, its head tilted the
way it goes (no new animations: strafing). It doesn't turn while Shift is held; let go of Shift
to adjust the line, then hold it again. **Mouse steering** (James, 2026-10-30: a canter circle
wider than the full key turn was jerky to hold): hold the right mouse button and move the mouse
left or right to set the turn like a wheel, with a dead zone of 25% in the middle so going
straight is easy and the turn growing gently past it (power 1.5); it goes straight once the
button is let go. While steering with the mouse, A and D strafe without Shift, and holding
**Shift** holds the heading (no turn) while the mouse bends the head instead (the turn animation
only); the bend springs back in 0.3 s once let go. The head eases to the turn asked rather than
following the turn frame by frame, slower towards full lock. Every ridden horse swings from one
lock to the other faster than the base game (up to 3 rad/s² more turn acceleration: James found
it spongey, a canter serpentine impossible), but only to come off a hard turn (James,
2026-10-31: hard over, the other way did nothing for 2 s, while a slight turn already came back
quickly and went squirrely with more): none while the turn is under 15% of full lock, growing to all of it
from 85% (James: slight turns felt slow with none under 40%), only while easing the turn off, and 40% of that at a gallop. The line pull
(temperament's stickiness) only works in a started dressage test. While the button is
held the camera eases round to the way the horse's body faces (not the drift) and
the mouse still looks up and down. Together they make the movements (James, 2026-10-31: real
names): leg yield = drift with no bend asked (a leg yield asks for none); half pass =
drift with the head bent the way it goes. Along the rail the body turns about 27 degrees off it
and drifts to stay on it: forehand in and bent away from the way it goes is a shoulder-in,
forehand in and bent the way it goes a renvers (haunches out), head to the rail and bent the way
it goes a travers (haunches in), head to the rail with no bend a leg yield along the rail.
Under the panel the movement the horse is doing now shows in big letters (James, 2026-11-01:
"I forget which is which"): Piaffe, Pirouette, Volte, Passage, Collected, Leg yield, Half pass, and on a
long side of our arenas (within 2.5 m of the track, body turned off the rail) Shoulder-in,
Renvers, Travers or Leg yield along the rail. White, or in a test green when it is what is asked
right now and red when something else is.
Holding **Ctrl** at a walk, trot or canter collects the horse to a stop over 0.6 s while it keeps
the gait's animation (James, 2026-10-30): a trot on the spot is a piaffe. **Ctrl + A/D** at a walk
or trot is a **pirouette** (James, 2026-11-23): on the spot, the body carried round a point 0.9 m
behind the horse's middle (its hind feet), so the forehand swings round them. At a canter
**Ctrl + A/D** rides a **volte**: the horse goes on at a collected canter on a small circle, 6 m
across at temperament 70 or more, widening evenly to 10 m at 0. Its turn is capped to what that
circle needs, and its speed follows the turn it actually makes, so the circle keeps its size while
the turn eases in (the log says "volte ridden N m across" once a second). A canter pirouette is
**Ctrl + Shift + A/D** only (James: for the top levels; tests prompt "Ctrl + Shift + A"). A hard turn
at a trot (80% of full lock or more) ridden free, not in a test, is named a Volte under the panel.
Ctrl alone also makes for a precise halt. Let go and it
moves on at the gait. On the spot the animation plays slower (60% of the way from the gait below's
top speed) and the horse creeps on at 8% of its speed at a trot and 15% at a canter, so the hooves
slide less. **Ctrl + W** goes forward collected instead (James, 2026-10-30): at a trot a
**passage** (the trot's animation at the walk's top speed), at a canter a collected canter (half
way between the walk's and the trot's top speed); W doesn't change gait while Ctrl is held, and
letting go of W goes back to the spot. Tests ask for them at letters on the track: a **piaffe** when trotting (hold Ctrl
4 s), a **pirouette** at a walk or canter (Ctrl + A or D, a full circle the way asked, into the
arena), 15% of the time between figures and in 40% of canters or walks between two letters.
Started near the gold pole (marked like a halt; a pirouette by its hind feet, 0.9 m behind the horse's middle, since it turns round them); letting go early (off the spot for 4.5 s, so a fumbled start can be put right) costs
up to 5, riding past 5. Coming in it is ridden from the asked gait: a full stop first costs 2, and
each second in another gait on the way costs 1 (up to 3), so a fumbled one marks near 1. The prompt names the gait: "Piaffe (Trot) at E: hold Ctrl", "Left Pirouette
(Canter) at B: Ctrl + Shift + A". Gold symbols on the line show what is coming: a bar across for a halt,
for a piaffe a short stretch of trot and walk dashes in turn (it creeps forward a little), a ring with an arrowhead the way to turn for a pirouette.
Single player for now (the keys and mouse are read on the rider's machine).

**Shop arenas: a test of figures** (James, 2026-10-29). Coming within 12 m of a shop arena (of its
rail, not of any letter) shows "Move to A to begin a Dressage Routine" (no time limit) and a gold
line on the ground from just outside A. The test is a chain of figures drawn on the ground as a
line of short glowing pieces, and it is scored on how closely the horse follows it. The line is gold
until the test begins, then white ahead; within 2 m of the horse it turns green, lime, yellow,
orange or red as the horse is up to 0.5, 1, 1.6, 2.4 m or further off it now, and the pieces up to
3 m behind keep the colour of how they were ridden (James, 2026-10-30).
Every path guide (a round's way to the next fence, course recording and editing) uses the same
pieces, 1 m apart with a 0.3 m gap so they don't overlap at bends. On the dressage line the
dashes show the gait asked like its stride (James, 2026-10-30): 0.2 m dashes 0.6 m apart at a
walk, 0.45 m 1.1 m apart at a trot, 0.9 m 1.9 m apart at a canter and pointed like an arrow (James, 2026-10-31), and they start afresh exactly at each change or halt, so the change is where the dash
length changes. Where a gait's track meets another's in a corner the line eases across over 5 m:

- It opens down the centre line from A with a halt at X, then proceeds to track left or right at
  C. Then come the figures (7 in training), and it ends down the centre line from A to a halt at X.
- **Each figure has one gait, and its turns are sized for it** (James, 2026-10-29: a canter asked
  for just before a tight turn could not follow it). Walk: 8 m voltes, half voltes, across the
  arena, centre lines, long diagonal (free walk), shallow loop. Trot: everything, with 10 m and
  15 m voltes, half serpentines, change of rein through the circle. Canter: only the
  wide ones, 20 m circles (15 m in the 15 m arena), 15 m voltes, the diagonals, a shallow loop
  (3 m, 2 m in the small arena) and half a figure of eight.
- **No giant pieces** (James, 2026-10-31): long patterns come in halves that can follow each other
  but needn't, so there is room for changes, halts and marks between them. A serpentine is two
  halves of 2 loops (A to E/B, E/B to C), a figure of eight two half S's (A through X to C), and a
  centre line between figures either "A to X, turn to E/B" or "E/B to X, up to C" (the full
  centre line only opens and ends the test). Turns are no tighter than 3.5 m radius at a
  walk, 4 m at a trot and 7 m at a canter (3, 3 and 6 in the 15x30), and the track's corners
  between figures are sized for the gait ridden on them, so a sudden big circle often means a
  canter is coming. Each figure is built for one end and side and mirrored, and they only chain
  on the same rein; nearby figures are likelier, so the track between them ("go large") is short,
and short figures likelier than serpentines and figures of eight. Each movement's name shows on
the panel; the middle of the screen is for orders (changes, halts, movements).
- **Changes** to a figure's gait come on the track at the last letter before it (the first
  letter when trotting on from a walk), or 4 m before the figure with no letter there; one gait
  at a time, never walk to canter. Inside a figure only a change down comes (X on a diagonal,
  half way round a circle; 55% of figures that have such a point), and never one closer than 15 m
  to the last. On the track between figures: 55% of the time a stretch at another gait between two
  letters (a canter along one long side for 15 m or more, a walk of 10 to 30 m, a trot from a walk
  or canter), else 30% a halt at a letter. Centre lines have a halt at X 60% of the time: stand
  2.5 s, then go on (at a trot after a walk). A walking figure never follows another.
- **Rein back:** 40% of halts (not the last) go on into "Rein back!" once the halt is held: back
  up for 2 s, then go on. Moving off sooner costs up to 2, not backing up within 5 s costs 3.
- The horse's temperament (0 to 100) sets how much of the line shows ahead (8 to 30 m), how early a
  change or halt shows in the middle of the screen with a gold pole on the line (3 to 12 m before
  it), and the window that counts as on time (1.5 to 3.5 m either side). A change shows as "Gait
  change" with an arrow up or down, and only names the gait ("Trot!") once it is due. A halt or a
  movement on the spot counts from 8 m out whatever the warning, so a clean halt at the gold bar
  is never taken for the wrong gait. The panel shows the
  current movement ("20 m circle at B", 3/9), the last mark and the running percentage.
- Each movement (a figure with the track before it) is marked 0 to 10 in halves: off the line
  (measured to the line, not its points) costs 12 a metre past an average of 0.05 m, so 0.3 m off
  is a 7 and 0.4 m a 6 (James, 2026-10-30: 0.3 to 0.4 m scored 8s and 9s for a ride worth about
  60%). Figures that only follow the line (circles, diagonals, serpentines, centre lines...) are
  stricter, 20 a metre past 0.02 m, so 0.1 m off is an 8.5 and 0.15 m a 7.5 (James, 2026-10-31:
  "pretty hard to not get an 8"), but never more than 7.5 times the square root of the metres, so
  further off it eases: 0.2 m is a 7, 0.33 m a 6, 0.5 m a 5 (James's hosted test, 2026-11-01: a
  circle 0.33 m off was a 3). Lateral work, passage and movements on the spot keep the gentler
  rate. Drifting with Shift to get back on the line in an ordinary figure is never marked down. Also the wrong gait 0.5 a second (1.5 a second in lateral work, with no settling time; at most 5; after 0.8 s at it the asked gait shows in red, "Trot!"), a change out of its window 0.8 a metre (at most 3, and 3 for one missed 10 m past its point), a halt 1 a
  metre past 1 m from its point (at most 3), moving off before the halt is over 1, riding
  through a halt 4. On top of the average, every metre of line ridden more than 1 m off costs 0.4
  (at most 4), so a stretch way off counts even when the rest was neat. The opening (in at A,
  down to X) only loses half of all that. Each mark pops up below the horse, red through orange
  and yellow to green, with gold flourishes at 9 or better. The movement's name shows small under it
  (James, 2026-11-01: he took one mark for the next movement's). It has its own place, so no other pop
  cuts it short, and shows for 1.8 s; a mark that comes sooner waits until the last has shown
  for 1.5 s (James, 2026-10-31).
- A halt needs a full stop: Ctrl (on the spot) only helps slow down for it (James, 2026-10-30). Backing up
  counts as having stopped (then as moving during the halt).
- **Lateral movements** come among the figures: leg yield (walk or trot) and half pass (trot, or
  canter in arenas 20 m wide) from a long side letter in 4 m (3 m in the 15x30) and back; on a
  diagonal, a half pass from a side letter to the centre line and on up it to C (at a canter it
  swings out and turns onto the track in one 7 m half circle, not two tight quarters), and a leg yield
  off the centre line from A to a side letter (James, 2026-10-31: none went across the arena);
  shoulder-in, renvers, travers and leg yield along the rail (walk or trot) over one or two
  letter gaps (10 to 26 m).
- **Passage** (James, 2026-10-31): along a long side over one or two letter gaps, or across the
  long diagonal, at a trot. The prompt says "Passage H-B: Ctrl + W" (red while not collected); its
  bar counts down to the start, then empties towards a gold pole at the end, and just past it
  "Trot!" (James, 2026-11-01: where it starts and stops was unclear). The line's dashes come
  closer together, chevrons and plain dashes in turn, and show cyan ahead; after the first 2 m it loses the larger of
  0.6 a second not in passage and 6 times the share of its line ridden out of it (at most 6:
  trotted through, it was only a few seconds). No change of gait in the 15 m before it. The middle prompt names what is asked
  ("Half pass: drift left, bend left") and turns red while it is off; the keys show above the
  panel. The line shows each section's pieces as the horse's body (James, 2026-10-30: the words
  alone were unreadable mid-ride): cyan dashes facing the way the horse should face, each one
  smooth curve bending to the bend side towards its front. Lateral work comes only in the gait the
  horse is already in, with no change of gait in the 15 m before it. From 1 m into each section the body must face within 15 degrees of the asked angle
  (0.5 a second off, at most 2; off the line 0.3 m more is free in a section) and the head be bent at least 0.3 the asked way (0.4 a second,
  at most 1): staying on the line matters more than the form (James, 2026-10-31).
- **Temperament's stickiness** (James, 2026-10-30): in a test a calm horse is gently pulled back
  onto the line (up to 1.0 of its distance off a second at temperament 100, half that outside
  lateral work; James, 2026-11-01: raised from 0.8 and 0.3) and, in a section, turned towards the
  asked body angle at up to 0.7 rad/s, so it
  takes less effort to hold. None at temperament 0, none during a halt or rein back, and none
  more than 2 m off the line (riding away from a test must not hold the horse back).
- **Starting** (James, 2026-10-31): riding within 5 m of the gold pole outside A starts a 3, 2, 1
  countdown (it starts over if the horse goes 20 m away). Then "Go! Enter at A" and a gold bar
  across the entrance: nothing is marked until the horse crosses it into the arena, and the line
  picks up from the nearest point, with 3 s to settle into the opening trot.
- **Leaving on the entry** (crossing A, then riding off before the first movement is done) cancels
  the test at once: "Dressage cancelled", no errors.
- **Errors of course** cost 3 on the movement: more than 6 m off the line for 4 s, out of the
  arena (0.5 m past the rail) for 3 s. Standing still is not an error: after 3 s the gait asked
  shows ("Trot!"), it costs as the wrong gait, and 30 s of it cancels the test. The line picks up again at the
  nearest point up to 40 m on. The third error eliminates.
- The test's score is its marks as a percentage, shown big in the middle of the screen at the end in any
  view ("Test complete" in gold over it, coloured like a mark, gold bars sweeping out, 5 s). Each movement marked 6.5 or better raises the
  multiplier one step, below 4 drops it one; an error drops it two. Finishing pays up to a minute
  of x8 temperament training at once, all of it at 70% and over, a fifth of it at 40% or under,
  and the next test can start 20 s later (5 s after an elimination).
- A test of figures is harder work than the marker routine: temperament builds twice as fast
  (its payoff at the end too), and the riding bar fills at 1.5 times the usual rate from the first
  movement, so one full test on the big arena fills a green horse's bar.
- Lateral work ridden outside a test counts as moves for the temperament combo (above).
- In the month of your own event with a dressage phase, every shop arena rides that event's fixed
  test (the same figures for every horse, from the event's seed); other months are random. It
  counts for an entered horse in an arena big enough for the rating (see Hosting).

**Test types and levels** (James, 2026-11-22/23; `EqDressageLevels`). While a test waits at A,
**Ctrl+N** cycles the test type (your own test, random, standardized test; own only when the arena has one)
and **Ctrl+M** the level, skipping levels the arena can't hold. The choice shows under "Move to A"
and is saved per arena; the first time it is your own test if there is one, else random at
Elementary. Not in your own event's month: its test is fixed.

| Level | First 15x30 | Second 20x40 | Third 20x60 | Random figures | Adds |
|---|---|---|---|---|---|
| Novice | yes | yes | no | 6 | trot and canter circles, diagonals, loops, leg yield; halts, no rein back |
| Elementary | yes | yes | yes | 7 | shoulder-in, travers, leg yield on the rail, walk circles, eights, canter shallow loop; rein back, walk pirouettes |
| Medium | no | yes | yes | 8 | half pass (canter only in 20x60), renvers |
| Advanced | no | yes | yes | 9 | canter half pass to the centre line; canter pirouettes |
| Prix St Georges | no | no | yes | 10 | more lateral work and movements on the spot, fewer plain figures |
| Intermediate | no | no | yes | 11 | passage on the rail; piaffe |
| Grand Prix | no | no | yes | 12 | passage on the diagonal; piaffe more often |

Voltes come in a level's test from Medium, sized by the level (James, 2026-11-23): canter 10 m at
Medium, 9 m at Advanced, 8 m at Prix St Georges, 7 m at Intermediate and 6 m at Grand Prix (ridden
with Ctrl + A/D, whose circle is 6 to 10 m by temperament: "if you can't ride that... that's
tough"); trot (a plain turn) 10 m at Elementary, 9 m at Medium, 8 m at Advanced, 7 m at Prix St Georges, 6 m at
Intermediate and none at Grand Prix; walk 8 m from Medium. Novice has none, Elementary trot only (their
set tests ride 15 m and 20 m circles at E and B instead). A player's own
tests keep the usual 8, 10 and 15 m voltes.

- A random test picks only from its level's figures and every level's below it.
- A standardized test (set test in the code) is one fixed test per level and arena, adapted from real test sheets to the figures we
  have (no flying changes or extended paces, no names of the real tests). It is built from the
  arena's figures at start and never saved; in a ring it doesn't fit (another mod's) it rides a
  random test at that level instead.
- In the first arena canter comes only on a straight: a long side or the long diagonal, from just
  after the turn onto it to just before the turn off it (canter K-H, canter F-X-H). No canter
  circles, loops or eights there, and no canter stretches between figures.

**Your own tests** (James, 2026-10-31). Near a shop arena **Ctrl+L** opens the test editor (or edits
the arena's saved test). The horse stands and the camera looks straight down on the arena, C at the
top. The last step kept (at first the opening, A down the centre line to a halt at X) shows in faint grey
and the option for the next step in cyan, drawn from where the test has got to (a pole marks its
start). Placeables standing over the arena, such as a riding hall, are hidden while the camera is up.

- **N** / **M** step back and on through the options, nearest first. **R** picks one at random (and
  rolls again what is left to chance inside it, such as a halt at X on a centre line).
- **G** picks the gait on show (walk, trot, canter), for figures and movements on the spot alike;
  N/M, Shift and G keep the same figure or movement where it exists at the new gait. The horse
  changes to it at the letter before the figure; any gait can follow any other.
- **F** goes round figures, movements on the spot and lateral work (leg yield, half pass,
  shoulder-in, leg yield along the rail). On the spot **N** / **M** step through the
  movements at one letter (halt, halt and rein back, piaffe, left and right pirouette) and
  **Shift+N** / **Shift+M** move it to the letter before or after. A halt or rein back can come
  from any gait, a piaffe from a trot, a pirouette from a walk or canter; a change to that gait
  comes a few metres before the letter.
- **Enter** keeps the option; the next options come from its end. **Backspace** takes the last step
  back off. The first step also picks whether the test tracks left or right at C.
- **Ctrl+L** again saves, adding the final centre line from A to a halt at X. Undoing every step and
  saving deletes the arena's test. **Ctrl+Backspace** cancels without saving, and getting off the
  horse saves what was kept. **Ctrl+L** on an arena with a test opens it where it was left.
- **Ctrl+Backspace** near an arena with a test (and no course) asks, then deletes it, as for
  courses; the arena rides random tests again.
- Gait changes come with the figures (at the letter before a figure ridden at another gait), and
  nothing random is added between the steps: the test rides exactly as drawn, every time.
- A saved test belongs to its arena (found by where the arena stands, so moving or rebuilding it
  loses the test) and replaces the random tests there, in training and in your own events held
  there. Riding Hall boards have no editor. Single player only, like courses.
- **Riding Hall 2k26's hall** has its own ring of letter boards (A on the entrance gate, F K B E M
  H C round it, about 22 x 33 m). It rides like one of our arenas: random tests, Ctrl+L tests and
  your own events (it counts as a 30 m arena). D, X and G are worked out on its centre line.

**Riding Hall letter boards: legs between the letters.** Commands get 20% more time than below,
and walks are only asked for to markers within 12 m:

- Most commands are legs, such as "Trot: B": ride to that marker at that gait (mostly trot, some
  canter, a walk only nearby). Further markers are likelier, a trot needs 10 m and a canter 18 m. The time for a leg
  comes from its length and shrinks as the multiplier climbs. The marker is tagged on the map.
- After 3 seconds to settle, the wrong gait (or a gallop) for 1.5 seconds or running out of time is a
  **fault**: the multiplier drops two steps and a fresh leg starts from where you are. The third
  fault ends the routine, and so does a jump. A leg that starts with a turn gets extra time, up to
  6 seconds at a trot for a full about-turn. Steering is free.
- The next command shows about 3 seconds before the marker; reaching it (3 m at a walk, 4.5 m at a trot, 7 m at a
  canter, so there is room to slow down) is one step up.
- Passing close to another marker may ask for a gait change ("Change: Trot", or "Flying change:
  Canter" from a walk; 2 seconds), worth an extra step, only to a gait the rest of the leg suits.
  Missing it costs nothing.
- At a marker the next command can be a circle (steer one way at a walk or trot until the horse
  has come round), now and then a stop (only at A, C, E, B or X) or, rarely, a rein back for 2.5
  seconds, a stop and a new leg. Turns on the spot are never asked for in a dressage routine.
- Markers lose their collision while a horse is ridden, so it rides through them; off the horse it
  comes back, so they can be moved or sold.

### Show jumping courses

Show jumps are linked into a course by riding it, in an edit mode. While editing, every show jump on
the map has no collision, so you ride straight through them in the order you want, and the course's
line and fence numbers are drawn. Show jumps are Riding Hall 2k26's (or any "jumps" facility
placeable), the jumps in the Equestrian Pack's outdoor arena (any part of a facility with a red and
a white flag), map scenery such as Elmcreek's course, and any fence marked with the shop's red and white flags. A jump counts when the horse crosses the
line between its flags (or across its placement area) with 0.75 m to spare; the same jump can come
up again later in the course, but not twice in a row within 4 seconds.

| Key | Not editing | Editing |
| --- | --- | --- |
| Ctrl+J | Record a new show jumping course, or edit the show jumping course within 40 m | Save (if recording) and finish: the line goes and the jumps get their collision back |
| Ctrl+E | Record a new cross country (eventing) course, or edit the cross country course within 40 m | As Ctrl+J |
| Ctrl+K | | Drop everything after the nearest recorded point and record on from it |
| Ctrl+Backspace | Delete the course within 40 m, after a yes/no question | Cancel: a new course is dropped unsaved; on a saved course, changes since its last save are thrown away |

A cross country course is recorded the same way over cross country fences: each pair of a red and a
white flag (the fence runs between them), the shop's cross country pieces (log piles, corners, start/finish
arches and the rest) and every show jump, which needs no flags. Both kinds of course use the same
fences, so a log pile can be in a show jumping course too. Drop walls are not fences of their own:
ride over them freely, or flag one to make it a fence. Their flags' height guides show
while you edit. Only obstacles placed from this mod (log piles, drop walls, show jumps) lose their
collision while you edit; a map or other mod's obstacle marked with flags stays solid, so ride round it. Edit, delete and the round work as for show jumping, but by eventing rules: the time
allowed is at 520 m a minute and each second over costs 0.4; there are no rails, and touching a
fence on the way over is no fault: a refusal is only the fence stopping the horse (running into it
within 3 m of its line) or a run-out. A refusal or run-out costs 20, a second at the same fence 40, and a third there (or a fourth on the course)
eliminates. After a refusal or run-out the fence stays next ("Go back and jump fence N") and must be
jumped again.

A course needs at least 2 fences to save; a new one with fewer keeps recording. A white line runs from the horse to the nearest
recorded point; after a rewind the next point waits until the horse is 5 m on. A jump ridden twice
shows both numbers ("3, 10"). Getting off the horse (or switching away) ends editing and saves what was recorded; Ctrl+J near
the course edits it again and Ctrl+K records on from the nearest point.

The path is kept as points, like AutoDrive's recorder: one every 10 m on a straight, closer as the
horse turns (5, 3, 1.5 and 0.75 m from 2, 5, 10 and 20 degrees). Courses are saved in
rlEquestrian.xml. `eqCourses` lists them and `eqCourses delete <number>` removes one. Editing
works in single player for now.

#### The timed round

Out of edit mode, the course whose start line is nearest (within 60 m) is the one you can ride.
Within 30 m the start line glows gold and you
are asked to "Move to the start line to begin Show Jumping" beside the panel; nothing else of the
course shows yet. The start line stands where you began recording (Ctrl+J or Ctrl+E) and the finish line where you
saved, each kept at least 3 m clear of fence 1 and the last fence, so no objects are needed and a course can be dressed however you like. Within
4 m behind the start line a 3, 2, 1
countdown runs; crossing it early starts over. After Go! you have 45 seconds to cross it, and the
clock starts as you do. From the countdown on the round has the screen to itself: no other
course, start line or dressage routine cuts in, and the course keys hide, until the result is
shown, you get off or switch horse, or you ride 100 m away from the course. Thin glowing gold poles stand at the next fence's flags (up to the bottom of the pennants), its number beside it (no bar: the fence is judged by the jump itself), and the way to it is drawn in gold. As a round is offered each fence moves onto the jump standing within 6 m of where it was recorded (one no other fence of the course stands on), so a jump replaced or moved since keeps its course. Fences count whichever way you jump them; another fence of the course jumped the recorded way out of order eliminates.

| Fault | Penalty |
| --- | --- |
| Rail down: over our own show jumps, a pole falling (once per fence, however many fall); over any other jump, flagged ones too, the horse's legs clipping it in the air, knocking it hard enough to lose most of its speed, or landing on top. A crash into anything else is no fault | 4 |
| Refusal (running into the next fence, within 3 m of its poles, without jumping; a pole it knocks off then is no rail) or run-out (going past its end: a fence only counts between its flags) | 4; a second eliminates |
| Jumping another fence of the course, the right way, out of order | Eliminated |
| Each second (or part) over the time allowed | 1 |
| Over twice the time allowed, or not starting within 45 s | Eliminated |

The time allowed is the course length at 350 m a minute (at least 20 s). A finished round pays
agility training worth 12 top-combo show jumps, less 5% per fault (nothing at 20 faults or when
eliminated), on top of the jumps themselves. The result shows for 8 seconds, then the next round
can start.

#### Falling poles

The shop's own show jumps have poles that fall:

| Jump | Top | Spread | Poles | Wings |
|---|---|---|---|---|
| Upright | 1.00 m | - | 3 | Picket fence |
| Oxer | 1.00 m | 1.1 m | 2 front, 1 back | Fan panel |
| Crossrail | 0.78 m at the ends | - | 2 crossed | Rustic logs |
| Ascending Oxer | 1.05 m | 1.2 m | 2 front, 2 back (higher) | Sloping ladder |
| Triple Bar | 1.10 m | 1.8 m | 1 per row, rising | Pillars |
| Hogsback | 1.10 m (middle) | 1.6 m | 1 per row, middle highest | Fan panel |
| 2 Pole Fan | 1.00 m | 1.4 m at the wide end | 2 from one stand | Sloping ladder |
| 3 Pole Fan | 1.00 m | 1.8 m at the wide end | 3 from one stand | Pillars |
| Liverpool | 1.00 m | - | 2, over a water tray | Picket fence |
| Cavaletti | 0.47 m | - | 1 on wooden X ends | None |

Each has a Pole colour option in the shop (the poles' coloured bands, stand tops and trim) and,
with wings, a Wing colour option, from 16 colours. The stands and wings never move. From take-off the jump's
poles don't stop the horse: it carries on through them with its own momentum, and every pole its
legs pass through (low over it, or landing on it) drops at once. Running into the jump without
jumping still stops the horse and knocks the top pole of the row it ran into; in a round that is a
refusal, not a rail. Only those drop a pole, and in a round only a pole down from a jump is a rail. The fall is animated, not physics:
one end leaves its cup a moment before the other, the pole drops and slides about half a metre the
horse's way, then lies on the ground with no collision. A wooden knock sounds as the pole leaves its
cups (one of two recordings, pitch varied a little each time). Poles go back up when a round's countdown
starts, or once a pole has been down 6 seconds with no ridden horse within 12 m of the jump, but
never during a round: rails stay down to the finish. Single player for now.

### How stats change riding

Speed sets a horse's top speed (about 10% slower than the base game at 10, 20% faster at 100);
agility sets how high it jumps and how quickly and tightly it turns (up to 1.65 times, with the
turning circle at every gait shrinking to match); a calm horse (temperament) turns up to 1.4 times
better again (on the ground and in the air), changes pace a little quicker and stands less long after a knock. Agility and temperament also give
better brakes: dropping a gait, the horse slows up to 1.4 times as quickly by agility and 1.3 times
again by temperament. Canter jumps go higher than the base game's, so a
horse can clear fences without a full gallop. The base game ignores gait keys in the air, so a
press of W or S while jumping (below a gallop) is kept, lights the gait it will land into on the
bar, and takes effect the moment the horse lands. A gallop jump from the bottom third of the bar
(Pushing or Recovering) makes exertion plummet (45 a second) and S queues a canter too: it is made
on landing if exertion is down to the canter line, within 1.5 s. In the air the horse also turns
on A and D at 1.2 times its ground turn rate on top of the base game's turning.

Jumps rise under 3.5 times normal gravity and come down under 3 times, about 12% lower than
before, so a gallop jump is about 0.7 s in the air (it was nearly 1 s) and doesn't hang at the
top. The pull changes smoothly over the top and eases off as the fall nears 7 m/s, near the base
game's landing speed: any sudden change showed as a stutter in the animation. The jump starts with a small lift for
0.08 s at a canter (0.12 s at a gallop) so the push-off animation begins on the ground, and the
horse carries 1.45 times its take-off speed through the air from a canter (1.8 from a trot, none
at a gallop or once you ask for a slower gait) so it still covers ground. A **collected jump**: jump from a trot (the base game only jumps from a canter),
or hold Ctrl (or let go of it less than half a second before) and press jump. From a canter or gallop the horse gathers itself on the ground over 0.26 s (0.08 s from a trot),
slowing to about a trot, then jumps about as high as a gallop jump over a much shorter
distance. A trot jump is lower (0.8 of a gallop jump) but longer than a Ctrl jump. Take-off is about 46 degrees from a gallop, 53 from a canter and 72 with Ctrl. Jumping off something higher than 1.6 m, the landing pose waits until about 0.3 s from the ground, so it doesn't play out mid-air. In a show jumping or cross country round, a steady horse (temperament above 50) aims for the middle of the round's next fence (2 to 18 m away, approached within 60 degrees of square): pointed near the middle it goes where it is pointed, pointed off centre or just past an end it turns toward the middle, up to 20 degrees a second at temperament 100. Steering away lets it go, so you can still ride round a fence; never in a dressage test.

### Staff, age and metabolism

- **Helpers** (the base game's Animal Workers with Riding turned on for a horse pen, or RLRM's
  herdsman horse-care rule) are stable kids keeping horses active: on a day they fill the whole
  riding bar they give 0.08 effort in every stat (a good minigame session is about 1.5), up to 60%
  of each ceiling. They count for whatever share of the riding bar you did not fill yourself.
- **Hired staff** are much better: see [Hired staff](#hired-staff) below. Your riding and staff
  add up: the bigger gain counts in full and the smaller at half, so riding a horse that has a
  groom and a trainer is best. Only your riding takes a stat to its ceiling.
- **Staff bring loose horses home.** A horse you ride and leave out in the world stays there
  overnight, unless you pay Animal Workers (Riding or Grooming) on one of your horse pens or have
  a groom: when they do their round, they fetch your loose horses back to their own pen (or the
  nearest staffed pen with room) and look after them with the rest.
- **Horses that can't be ridden go home.** A horse in quarantine, away at an event or injured
  can't be ridden: the ride prompt in the pen is replaced by a line saying why, and the menu's
  Ride horse button is greyed out. If one is left out in the world, it is taken straight back to
  its own pen (or the nearest horse pen with room), staff or not; if you are riding it, it goes
  when you get off.
- A groomed horse (dirt 10% or less at the day's end) gets a little temperament.
- **Metabolism** (RLRM's gene) already sets how much a horse eats. It now also sets how fast riding
  builds fitness: a fast-metabolism horse costs more to feed but gets fit sooner (up to 45% faster),
  and a slow one is cheap to keep but slow to bring back into condition (down to 60%). Fitness
  lost is not changed, and it doesn't change how fast stats train.
- Gains slow as a stat nears its ceiling, and a green horse learns the basics fast: a stat below
  40 trains faster, up to three times as fast at 0 (twice at 20). Young horses train at full speed
  up to twelve years old, then slow down. A horse left idle for more than about half a month fades toward half its ceiling, and past
  16 years every stat slowly declines.

### Roles

- A **role** is a reminder of what a horse is for: Dressage, Show Jumping, Cross Country, Eventing,
  Racing, Breeding or For sale (or No role). Press **G** (the Role button) on a horse in RLRM's
  Info tab to cycle it. Host only for now in multiplayer.
- Once any horse in a pen has a role, the Info tab lists the pen's horses in groups by role, then
  No role, then Retired. Retired is not on the Role button: retiring a horse (RLRM's Diseases tab)
  shows it as Retired everywhere for good (the `eqRetire <horse> undo` debug command brings it back with its old role). The role also shows in RLRM's other lists (unless RLRM has a mark there), on the
  Skills box when you look at the horse, in the menu's Skill potential column and at the top of
  the riding panel, with the horse's four skills.
- **Staff can work on a role.** A groom or trainer set to a role works on every horse with that
  role (not retired ones). Each role also keeps a profile of the stats it is about, which the
  `eqFocus` command shows.

### Hired staff

Hire grooms, event trainers, a vet and a broker on the **Equestrian Staff** tab of RLRM's menu:
**Hire** lists the candidates (Decline turns one down; the place refills like any other), **Your staff** your team (both grouped by job, best first), with
Let go. Each person's ten skills show beside the table, and for your staff the controls below. The `eqStaff` console commands do the same. Host only
for now in multiplayer.

- **Jobs.** A groom trains all four stats and cleans horses. A Dressage, Show Jumping, Cross
  Country or Racing trainer trains that event's two main stats (Dressage: temperament and agility;
  Show Jumping: agility and temperament; Cross Country: stamina and agility; Racing: speed and
  stamina; Racing covers steeplechase, Eventing uses the other three). A farm can have only one vet
  and one broker.
- **Skills.** Everyone has ten skills from 0 to 100: the four stats, the four event types,
  Veterinary and Broker. A job's main skills depend on the grade: Junior 25-45 (60% of
  candidates), Experienced 40-65 (28%), Senior 60-80 (10%), Legendary 80-100 (2%; only one main skill, picked at random, reaches 90-100, the rest stay 80-89). Other skills are
  0-40% of the grade's middle level, and each has a 15% chance to be a talent at 50-90%.
  A groom's skills, all ten, roll at 60% of these numbers (Junior 15-27, Experienced 24-39,
  Senior 36-48, Legendary 48-60), since a groom covers all four stats where a trainer covers two.
  Grooms hired before this change have their skills scaled down to match when the save loads.
- **Wages.** Per day, by job (groom 200, trainer 450, vet 600, broker 400) times the grade
  (x1, x1.8, x3, x5), their skills, 4% per talent and up to 15% luck either way. Paid daily, as
  Horse Staff Wages in Finances, so a junior groom just for the cleaning is cheap. No hiring fee; let staff go at any time.
  A vet's or broker's wage is spread over the month: with 28 days per month, each day costs 1/28 of it
  (at least 5), since they help per event or deal rather than per day of training.
- **Candidates.** Six are on offer, shared by every farm: 2-3 grooms, 2-3 trainers (never two
  for the same event) and now and then a vet or broker (30% for each spare place). Each stays on
  offer 24 to 48 game hours (Time remaining on the Hire tab). The list only changes at 00:00, 08:00
  and 16:00, so high time compression doesn't sweep it away: then anyone whose time is up leaves,
  and each free place gets someone new with a 60% chance, so four or five are usually on offer.
- **Works on.** Like RLRM's Herdsman: **Stables** picks the stables (all by default), and **By
  role** ticks roles (with how many horses have each, retired horses left out) or **Individual**
  ticks horses. A new hire works on every horse. The horses they work on share their full work:
  up to 4 horses each get all of it, more share it (8 horses get half each). Every other horse
  gets 20% of it.
- **Status.** Disabled staff do no work (no training, cleaning, event bonus, vet or broker) and
  get half pay. A switch takes effect at 01:00 the next morning and lasts at least a day, so it
  can't be timed around the day's training, the grooms' round or the wages.
- **Training.** Per day, a trainer gives 0.5 x skill/100 effort in its two stats, and anyone gives
  0.35 x skill/100 in the other stats (so a groom trains everything, and a talented trainer
  helps a little elsewhere). Each person trains a stat up to 60% + 35% x skill/100 of its
  ceiling (a Junior trainer about 72%, a Legendary one about 92%). With their lower skills, an
  Experienced groom trains each stat at under half the rate of an Experienced trainer in its two
  stats (about 0.11 against 0.26 effort), up to about 71% of the ceiling.
- **Diminishing returns.** On one stat the best person's gain counts in full, the second at 40%
  and any more at 10% each, helpers included. A second groom on the same horse adds little.
- **Cleaning.** In the last hour of the day each groom cleans up to 8 horses, the ones they work on
  first. Clean horses count as groomed, and grooms bring loose horses home.
- **Vet.** Works on every horse without being told. A vet at Veterinary 100 cuts the chance of an
  injury at events by 40%, and an injury's rest and treatment fee by 35% (less at lower skill).
  The Events tab's injury risk includes it.
- **Broker.** Works without being told too. At Broker 100 the dealer's "Potential (dealer's view)"
  you see moves 70% of the way to the truth, and a bought horse's real potential shows 2 months
  sooner (never before 1 month). The dealer's prices stay on the dealer's own view. Horses also
  cost up to 5% less from the dealer and sell for up to 5% more (only once you have had the horse
  a month, so buying to sell back gains nothing).
- **Others' vet and broker skill.** The farm's Veterinary and Broker stack over everyone like
  training (best in full, then 40%, then 10%), so a groom with a talent helps a little.
- **Event bonus.** Trainers focus on their two stats but train the others a little, and coach for events: at skill 100 a trainer working on a horse adds 4
  points to the event's most important stat in that month's events, less to the others by the
  event's weights (20% for horses they don't work on). Races use Racing, Eventing the average of
  Dressage, Show Jumping and Cross Country. A trainer helps in another event by their skill in it.
  With Peak form from your riding (up to 8) the bigger counts in full and the smaller at half, up
  to 10 points.
- **All skills count.** Duties are only what a job is best at: everyone uses all ten skills. Grooms
  coach for events by their event skills, and the vet and broker train and coach every horse at the
  20% rate for horses staff aren't set to work on.

### Riding bar and names

- When a horse's riding bar is full it trains no more that day: the look-at Skills box says so in
  red, the Daily riding value reads "100 % - full" (red in RLRM's menu) and the riding panel shows
  a red line. Everything earned before it filled is kept: jumps, routines and stamina count as
  they happen, and a Sprint running when the bar fills is banked at once at the multiplier it had
  reached ("Speed xN!" beside the panel).
- The look-at box is headed with the horse's name instead of "Animal".

Console commands: `eqTraining` shows each horse's role and today's riding; `eqFocus <name> <role>`
sets it (`balanced` for no role, `showJumping`, `dressage`, `crossCountry`, `eventing`, `racing`,
`breeding`, `sale`).

### Feed

What is in a horse's trough speeds its training up (it never trains a horse that is not worked).
The mod rewrites every map's horse food list from `data/feeds.xml`, keeping the map's own groups
and weights:

| Feed | Group | Training boost |
| --- | --- | --- |
| Hay, grass, alfalfa, clover (and Geistal's chaff) | hay | none |
| Oats | grain | +10% stamina and temperament |
| Barley, winter barley | grain | +20% stamina and agility |
| Corn (maize) | grain | +30% speed |
| Wheat, winter wheat, spelt, triticale, rye | grain | none |
| Carrots | treat | +30% temperament |
| Apples (Orchards and Greenhouses' `APPLE`, Geistal's `APPLE_GT`) | treat | +30% temperament |
| Parsnips, beetroot | treat | none |

Sorghum is no longer accepted: it is toxic to horses. Feeds a map or mod does not have are
skipped. Every feed in the trough gives its full boost and the boosts add up, so oats, barley and
corn together give all three; carrots and apples are the exception and count once between them. A horse pen's food list
has a row each for Oats, Barley and Corn, plus Hay, Treats and (while it holds any) Other grain.
In place of the base game's percentage each row names the stats its feed boosts, with a
strength mark: + for a small boost (10%), ++ for moderate (20%), +++ for strong (30%), e.g.
"Corn (Speed+++)", "Oats (Stamina+, Temperament+)", "Hay (no boost)". The grain rows are display only: oats, barley and corn still feed as
one hard-feed group, so a horse on oats alone is as well fed as one on all three. While riding, a "Feed" line shows the boost, and `eqFeed` lists the horse food groups and each horse's boost.

## Horse facilities

Horse buildings on your farm make your horses train faster, and a little better on the day of
some events. Owning one speeds up all training (staff and your own riding); riding inside one
yourself speeds your riding up a lot more, by the share of the day's riding you did in there.

| Facility | Training it speeds up | Events it helps |
| --- | --- | --- |
| Riding hall (Equestrian Pack, Riding Hall 2k26) | Agility, Temperament; Stamina while riding in it | Dressage, Show Jumping |
| Riding centre (Riding Stable) | Agility, Temperament, Stamina | Dressage, Show Jumping |
| Outdoor arena (Equestrian Pack outdoor training area) | Stamina, Agility; Speed while riding in it | Cross Country, Eventing |
| Jump course (Riding Hall 2k26 jumps, map courses like Elmcreek 25's) | Agility; Temperament while riding through it. Six fences give the full bonus | Show Jumping, Eventing |
| Cross country course (the shop's log piles and drop walls) | Stamina, Agility; Speed while riding round it. Eight fences give the full bonus | Cross Country, Eventing |
| Round pen (the base game's round roofed barn02, on any map: Elmcreek 25, Frontier) | Temperament; a little Agility | Dressage |

Plain stables (the Horse Stable mod, the Equestrian Pack L barn) only house horses and give no
bonus.

Cross country fences: Cross Country Flags is a spline fence, placed like the base game's pillar
fences, whose segment types (N/M) are a white flag, a gold guide line on the ground, and a red
flag. Place a white flag at one end of anything you want jumped (a map's logs, a table or hedge
from any mod), run the line along the ground to its other end, then place a red flag. Each red flag
pairs with the nearest white flag 1 to 15 m away and the line between them is the fence
(`eqXcFences` lists them). The fence is judged by the obstacle itself: the guide line has no height
and nothing to hit. It shows only in construction mode and while a course is edited; the flags hide
like the other pieces (below), and in a round they are seen but ridden through. The flags and line
have small collision boxes (the line's half sunk in the ground) so they can be picked to delete.
In construction mode and while a course is edited, every jump flag (the flag fence's, our show
jumps' and log piles', Riding Hall and Equestrian Pack jumps') has a letter over it: "L" over white
flags and "R" over red ones, the side of the rider they belong on when facing the jump
(`EqFlagLabels`, drawn as text so the models are unchanged). They show within 45 m of the camera,
shrinking past 15 m.
The line was once a bar at 0.6, 0.9 or 1.2 m; a saved 0.9 m bar becomes the line, and a 0.6 or
1.2 m one may be dropped when the game loads (the flags still pair without it). The cross country pieces
(flags, log piles, drop walls) can be placed on land you don't own (`EqPlaceAnywhere` lets their
land ownership error through; other placement errors still apply). The shop's log piles (0.71 m and 1.00 m) are solid fences with their own pair of flags.
The corners (planks 1.10 m, logs 1.15 m, a 60 degree angle: the flags stand past both ends, so
you pick your line, narrow and safe or wide and deep), the quarter and half roll tops (1.00 m and 0.95 m), the table (1.15 m, a 2.2 m deep top) and
the big log (1.15 m) are solid fences with their own flags too, modelled in Blender
(`art/source/blender/xc_blender.py`, turned into game files by `art/source/xc_import.py`). A corner's
**Corner** choice in the shop puts its point on your right (red flag at the point, the default) or on
your left (the flags swap places, so the same corner is jumped the other way round).
Drop walls (0.8, 1.2 and 1.6 m) are plank retaining walls for a drop: sculpt a bank, set the wall
on its flat top with the lip at the edge (the lip is 1 m in front of the placement point), and the
triangle side walls hide the steep sculpted slope. A plank deck covers the top, so the bank top
needn't be flat. The terrain is not levelled. The face, deck and side walls are solid: the horse
rides over the deck and drops off the lip.

Disappearing pieces: the cross country pieces (flags, log piles, drop walls) disappear, with no
collision, while you just ride or drive around, so a course can cross the map without leaving flags
and logs everywhere (`EqXcHide`). They show in construction mode (with collision, to pick and sell),
while a course is edited (seen but ridden through), and in a round from its countdown (right at the
start line) to the result (solid only for the horse in the round, except the flag fence, which is
only seen); riding past a start line shows nothing. In a round each piece's collision mask is set to
one free collision bit, and only that horse's movement group gets the bit, so people on foot,
vehicles and other horses pass through (groundwork for multiplayer). Every piece has a **Disappearing** shop configuration: Yes by default on
log piles and drop walls, No by default on the shop's show jumps (Yes makes them disappear the same
way). The flags always disappear. In multiplayer everything always shows. Other mods' show jumps are
never hidden. A vehicle left on a hidden piece can be thrown when its
collision comes back. Road traffic is switched
off from crossing a cross country round's start line to its finish and back on after (the savegame's traffic
setting is not changed).

Owned bonuses add up to at most +25% a stat, riding inside to at most +60% more, and the event
bonus to at most +5% condition. Feed boosts stack with these by adding. Matched buildings say
"Improves ... training" in the shop.

Map scenery counts for the farm that owns the farmland under it. Other mods and maps are added
in `data/facilities.xml` without code. `eqFacilities` lists your facilities and what they give;
`eqFacilities near` lists the map nodes and placeables around you, to find a building's name.

## Competitions

Events come from `data/events.xml`, so disciplines, tiers, fees and prizes can be changed without
code. Each round draws a fresh set: usually several events per discipline at different fees and
prizes, and sometimes none in a discipline.

- **Round events** (Training, Novice, Intermediate) open every round and give results at the start
  of the next. A round is a day or a month: `eqSettings cadence day|month`.
- **Monthly events** (Advanced, Championship) open each month and give results the next month.
- **Young horse** classes are for two-year-olds only (one-year-olds with Accelerated maturing): a fee,
  no prize money, a training boost, and you still see where the horse placed. Every other event is
  open from three years (two with Accelerated maturing).
- Every other event teaches a little too, less the higher the level (half a young horse class at
  Novice, down to a fifth at Championship), and less again for horses past their peak (12 years).
- Events carry real-world names: show jumping by fence height (1.00m up to Grand Prix), dressage
  by test level (Intro up to Grand Prix), eventing by star level (One-Day Event up to Four-Star),
  flat racing as Maiden, Handicap, Listed and Group 1, and so on. Advanced and Championship events are held at a venue named after a map: the
  base game's maps and popular ModHub maps in four regions (North America, South America,
  Europe, Asia and Oceania), such as "Pallegney Grand Prix" or "Gage, Kentucky Gold Cup (2m)". The
  horses go there in spirit only, so none of those maps needs to be installed. Event names live
  in the translation file and venues in `data/events.xml`, so both are easy to change. A Level column shows the tier.
- Steeplechases are rare, as they are today: the discipline's `chance` in `data/events.xml`
  (0.08) scales how often one is drawn.
- Novice has a rating cap (60), so it stays a class for novices. Above it, a horse can always
  enter something it can win.
- A horse can start at most **two round events a month** (monthly events are on top), so a good
  horse is not a daily money tap however many days your months have.
- A farm can make **three entries a month** in all, so you pick your best horses rather than
  sending the whole barn: `eqSettings entriesPerMonth <n>` (0 = no limit).
- Every entry picks how the horse gets there. **Auto Transport** pays transport on top of the fee
  (a quarter of the game's transport price for the horse, $150 for an adult) and the horse leaves
  at once. A farm can enter at most two horses in one event; the second on the same Auto
  Transport trip shares the truck and pays a quarter of that haul (quarantine abroad is still
  per horse). **Manual Transport** pays no transport, but you take the horse to the animal dealer
  yourself before the event runs (before the next round's results, or by month end for monthly
  events); a horse never delivered doesn't start and the fee is lost. The Events tab shows both
  totals, and has an Enter button for each. A horse waiting to be delivered shows "Awaiting
  delivery" on its card in RLRM's animal lists, so you can see which one to load. To deliver,
  drive the trailer into the dealer's loading area and press **Left Alt + R** ("Deliver to
  event", beside the dealer's own prompt; rebindable in Controls). The horse goes home, hidden
  until its event is over, so it needs a free place in one of your pastures. Costs are in
  `data/events.xml` (`<transport>`, `<routes>`).
- Venues abroad cost more to reach. Your home region comes from the map: a map named in
  `<home>` in `data/events.xml` (Catuaí is South America), else RLRM's map country (RLRM's
  "map country" setting can change it). `eqSettings` shows it. North America to Europe or South America is
  an **overseas** trip: Auto Transport costs 4x plus $1,000 quarantine, Manual pays the dealer's
  $300 quarantine yard. Europe to South America, and Asia and Oceania to anywhere, is a
  **long-haul** trip: 8x plus $2,500, or $500 Manual. The dearer the trip, the rarer it is: about
  60% of named events are in your home region, 30% overseas and 10% long-haul.
- The Events tab shows your home region over the table (and whether it came from the map or the
  settings), and a **Region** column for each event: your own region in the normal colour, an
  overseas venue in amber, a long-haul one in orange. If the map puts you in the wrong region,
  pick yours with the **Home region** setting (From map is the default; `eqSettings homeRegion
  europe`).
- **International quarantine:** a horse that went to an event abroad (it started, or was
  scratched there) doesn't come straight home. It spends **1 round** in quarantine after an
  overseas trip and **2 rounds** after a long-haul one (`quarantineRounds` in
  `data/events.xml`), so it misses that many rounds of entries. Rounds follow the Show events
  setting: days on daily rounds, months on monthly ones. In quarantine it stays out of the
  pasture like a horse at an event, can't be ridden or entered, and still eats and ages in
  RLRM's books; RLRM's lists mark it "In quarantine". You get a message when it is home. The
  horse panel says how long the quarantine will be before you enter it. The quarantine fees
  above pay for the stay. Your own hosted events never need quarantine. The **International
  quarantine** setting (`eqSettings quarantine off`) turns the stay off; turning it off sends
  every horse in quarantine home at the next round.
- A horse can only be in one round event and one monthly event at a time.
- A horse entered in an event **leaves your pasture** until its result is in: the next round
  for round events, the next month for monthly ones. It still eats, ages and trains with staff in
  RLRM's books; it just isn't there to see or ride. (Single player and host for now.)
- A mare more than 30% through her pregnancy (RLRM's reproduction value) can't be entered, and
  one entered earlier is scratched if she passes 30% before the event, with half the fee back.
  She can compete again three months after foaling.
- A horse's rating in a discipline weighs its trained stats (show jumping: agility first;
  dressage: temperament; racing: speed and stamina). Cross country, eventing and steeplechase take
  half their rating from the horse's weakest stat, so all-rounders shine there. Outdoor events
  have conditions: firm favours speed, soft and heavy favour stamina, hot weather tests stamina
  and temperament and raises the injury risk. On the day, RLRM's fitness and health
  scale the performance, plus a little luck.
- **Event experience:** every start (a finish or an elimination) teaches the horse that
  discipline, quickly at first and slower as it fills up: about 10 starts to half way, 30 to
  nearly full. Full experience adds 8 points to the horse's rating there, on top of its stats.
  Related disciplines pick up a little: eventing teaches some show jumping, dressage and cross
  country, and the reverse; the races and steeplechase teach each other. Experience holds for
  three months without a start in that discipline, then fades by 5% a month. The horse's
  **Favourite event** shows its best discipline, two close ones ("Show Jumping & Dressage"),
  **3 Day Eventer** when show jumping, dressage and cross country are close, **Racehorse** for
  close races, or **All Rounder** for three or more others. It shows in the Events tab's horse
  panel, RLRM's Skills section and the look-at box.
- **Eventing** is scored the real way, in penalties, and the lowest total wins. Dressage gives
  marks: about 22 for the best test, more the further behind it a horse is. Show jumping gives 4
  for each fence down or refusal plus a penalty a second over the time; cross country 20 for a
  refusal plus 0.4 a second over the time. About 40% of show jumping rounds are clear and about
  1 in 10 horses has a cross country refusal. The Results tab shows the scoresheet: each phase's
  place and penalties ("Cross Country: 6th, 21.2 penalties (1 refusal, 1.2 time)"), then the
  total. A horse eliminated on the cross country gets no total. The rules are
  `EqPerformance.PHASE_SCORING`.
- The top three share the prize pool 50/30/20. Horses from different farms can enter the same
  event.
- Racing can be switched off: `eqSettings racing off`.

**Events tab:** RLRM's menu (Shift+O) gets a Competitions tab with a rosette icon. The left table
lists the open events (fee, prize pool, level, conditions, when results come, and how many of your horses can
enter). Select one, and the right table shows your horses with their **Success** (Favourite,
Contender, Outsider or Long shot: their chance of a top-three place, counting the rivals, their
fitness and the risk of elimination), **Training** (how much the outing would teach them: High
down to None) and whether they can enter. Success and Training stay blank for a horse that can't enter, and retired horses are left off. Under it, a panel shows the
selected horse's trained stats in RLRM's colours. Pick a horse and press Enter. The Results button switches the left table to your results.
For now the tab works in single player and for the host; multiplayer clients get a note.

Console: `eqEvents` lists open events, `eqRatings [horse]` shows ratings (with experience),
favourite event and career,
`eqEnter <event number> <horse> [auto|manual]` enters (the fee is paid at once), `eqResults` shows results.

### Hosting your own event

The Events tab's third tab, **Host**, lists every event your farm could host: Dressage, Show
Jumping, Cross Country or a 3 Day Event, each at **Novice**, **Intermediate** or **Championship**
(the rules are `data/hosting.xml`, read by `EqHosting`).

| Rating | Field | Setup fee | Dressage arena | Show jumps | Cross country | Bleachers |
| --- | --- | --- | --- | --- | --- | --- |
| Novice | 8 | 2,500 | 15x30 | 6 | 1000 m, 20 jumps | 0 |
| Intermediate | 16 | 22,000 | 20x40 | 10 | 2000 m, 30 jumps | 1 |
| Championship | 32 | 220,000 | 20x60 | 12 | 3000 m, 40 jumps | 2 |

A Novice event about breaks even, an Intermediate one pays only when it's popular (85 or more), and a
Championship loses money unless a sponsor pays for it (see Sponsors below).

- **Courses** are the ones you record by riding (Ctrl+J); the best one that qualifies counts.
  **Arenas** are our dressage arenas, Riding Hall letter boards and Riding Hall 2k26's hall.
  The Riding Stable mod's building counts as a bleacher (its stand). **Bleachers** count within
  60 m of a course or arena; an indoor arena counts as one. A 3 Day Event needs all three, with
  seating at both the arena and the show jumping course, and costs 1.5x to set up.
- **Bleachers:** the shop's Horses tab has our own, 3 rows x 6 m, 5 x 10 m and 8 x 16 m (any
  placeable named like a bleacher, grandstand or tribune counts too). Their sponsor boards show the
  brands of the farm's machines, most owned first, then other brands from the game.
- Two places are yours; every other place is a visiting horse, which needs a **free stable place**
  in your horse pens and a month of **horse feed** (troughs and silos both count).
- **Popularity** (0-100): 30 to start, up to 15 for a course or arena beyond the minimum, up to
  5 for how well a jumping course is built (half for jumping different obstacles rather than the
  same few again, half for a mix of jump types, full at five), up to 15 for extra bleachers or an
  indoor arena, up to 10 for horse facilities, up to 6 for shops (2 for owning a farm shop or a
  production making goods visitors buy, such as a bakery or dairy, placed or bought on the map,
  and 1 for each such good with 50 l or more in stock), your hosting reputation, a bonus for each
  month you book ahead beyond the first (+2 a month, up to +10, shown on the Popularity line), advertising
  (Local +4 or National +8, paid when booking: $250/$1,500/$6,000 or $750/$4,000/$15,000 by
  rating, not refunded), and a buzz of -5 to +5 rolled when you book ("Quiet" or "Buzzing" in
  the breakdown). It sets the turnout (half the visiting places at 0, all at 100) and so the takings:
  each visitor's entry fee (double for a 3 Day Event) plus each bleacher's gate. The Host list
  shows the most an event could take (at popularity 100); its details show the expected takings
  at today's popularity, which can still change before the event.
- **Booking:** one booking at a time, from next month up to a year ahead, and at least the
  **Months between hosted events** setting (3, 4, 6 or 12; default 6) after your last one.
  Booking pays the setup fee. Cancelling two or more months ahead refunds half; later, nothing.
- When its month starts the event opens on the Upcoming tab as "Show Jumping at <your farm>".
  Your horses enter with one **Enter** button: no fee, no transport, and they stay at home. It
  counts toward Entries per month, and results come at the end of the month with the other
  monthly events.
- **Rivals answer your round:** a round you ride keeps your own penalties, and each simulated
  rival rated better than the horse you rode does at least as well: always when it is 20 or more
  points better, half the time at 10, and 0.2 penalties fewer a rating point in show jumping, 0.4
  in cross country, 0.8 in dressage, never below 0. On equal penalties the better horse wins, as
  in a jump-off. So a clear round on a Shire at a championship is beaten by the real jumpers,
  while a clear round on a top horse usually wins (James, 2026-12-23).
- **The event month:** your stables and feed are checked when the event opens and every day
  after (courses and arenas no longer are, see below). If either is short (including that day's feed for the visitors) you get a warning; still short
  the next day, the event is cancelled and your reputation drops 15. Each day the visitors eat
  a month's horse ration divided by the days in a month, taken from your silos first, then your
  horse troughs. The Results tab shows how much they have eaten.
- **Weather:** while the event runs, the weather is checked once an in-game hour from 8:00 to
  20:00. Each hour of rain counts 1, thunder 1.5, snow 2 and hail 4; popularity loses 40 times
  the share of bad hours (an all-rain month -40), at most 25, and the gate loses 0.6 times that
  share (never below 40% of it). A tornado costs 15 more, once, with a warning. A show jumping
  course or dressage arena inside an indoor arena or riding centre stays dry; cross country
  counts the share of its jumps outdoors, measured when the event opens; a 3 Day Event averages
  its phases. The Results tab shows what bad weather has cost so far. There is no season rule:
  bad seasons bring bad weather.
- **Souvenirs and refreshments:** when booking you choose to sell them if available (on by
  default). At the end of the month visitors buy goods from your productions and silos: 100 l
  (Novice), 250 l (Intermediate) or 500 l (Championship) at popularity 100, half at 0, shared out
  over the goods you have, at the best sell price plus 25%. The goods are listed in
  `data/hosting.xml` (base game and Geistal goods; other maps' names can be added).
- **Results:** at the end of the month popularity is worked out again, plus your best entry's
  draw: +3 for a Contender (80+ for the event), +6 for a Champion (90+), +10 for a Legendary
  horse (98+), and the results say people were excited to see it compete. That sets
  how many visitors came (the field is them plus your entered horses). Their entry fees, the
  gate and any souvenir sales are paid to you, and your reputation rises 8 (from -25 up to 20). The event is run even
  if none of your horses entered. **Your events**, at the top of the Results tab, shows each
  one's winners, turnout, takings, weather and sales, how your horses did, and last its final popularity and profit (takings and sponsor fees less the setup fee and advertising).
- **Ride it yourself:** while the event runs, a round you ride on one of your entered horses,
  on a course that meets the rating, is that horse's show jumping or cross country, with its
  real faults and time: the penalties you are told at the finish are the ones on the
  scoresheet. In an arena big enough, the dressage test is your own test for that arena (if it
  has at least 8, 10 or 13 steps by rating), else the event's fixed random test at a level drawn
  from its rating: Novice or Elementary, Medium or Advanced, Prix St Georges, Intermediate or
  Grand Prix (a level the arena can hold; the same test all month).
  Its penalties are on the simulated field's scale: 75% scores 22 (the simulated best), each
  percent either side 0.8, so 80% is 18, 70% 26 and 60% 34; a third error of course eliminates.
  Each horse gets one go at each phase, and later rounds are practice. Phases you don't ride
  are simulated. A one-phase event with a ridden round is scored in penalties like eventing.
  Coming up to the start line on an entered horse, a gold announcement says whether this round
  counts, is practice (phase already ridden) or the course is too short; the finish says what
  was kept and when results come. A dressage arena does the same when its test is offered
  (arena too small, your own test too short, dressage already ridden, or the horse isn't entered), and the note above
  the panel replaces "Move to A" until the countdown.
- **Getting off:** in a round or test that counts, getting off shows "GET ON YOUR HORSE" for
  5 seconds; back on in time carries on (the clock kept running), otherwise the phase is
  eliminated and can't be ridden again. Riding away from the course or onto another horse
  eliminates it too. Practice rounds just stop. After a refusal the horse must back off 2.5 m
  from the fence before it can refuse there again.
- **The report:** a 3 Day Event's report on the Results tab gives the overall top three with
  their totals, each phase's top three with their scores, and each of your horses' place and
  score in every phase. A phase you rode gets its story line from your ride, so a horse clear
  over fences but down the order after its dressage says so instead of "Clear in every phase".
- **Set it before the month:** once the event runs, a course or dressage test big enough for it
  can't be deleted. Saving one of your own dressage tests shorter than your booked or running
  event needs still saves it, with a warning, and rides there are practice. A course or arena
  made too small during the month doesn't cancel the event: it runs in the background without
  your rides. Only the visitors' stables and feed can stop it.

- **Spectators:** while your event runs, from 08:00 to 19:00, people come to watch: seated on
  your bleachers (and the Riding Stable mod's own stand, with standing room in the aisles behind
  its blue boards) and standing in the yellow spectator boxes of the Rope Marker's third segment
  (the box is painted on one side of the rope and shows only in construction mode, so draw the
  rope with the box away from the track). While your event runs, all day, Rope Markers stay in
  sight (still no collision) as the crowd's barrier, instead of hiding like the course flags. The **Crowd density** setting gives up to 4 seated and
  3 standing (Low), 8 and 6 (Medium, the default) or 16 and 12 (High), at most 2 per rope panel,
  picked afresh each day, wherever the bleachers and boxes are; selling a bleacher or rope (or
  deleting a rope segment) takes its people away and a new crowd is picked from what's left. They are the game's own characters, men
  and women (about 45%), each with their own face, hair, beard and one of the game's outfit presets
  (no helmets, masks or chainsaw kit); a named character's face (the animal dealer, the fisherman)
  turns up at most once per crowd; FS25 has no sit animation, so a seated spectator is posed like a tractor
  driver, with IK on the feet and the mod's own two-joint solve on the arms (hands by the hips or
  resting on the thighs). Now and then someone moves a hand between lap and side, or turns their
  head to look about, each on their own timing. They
  are only seen, each player's own, hidden beyond 150 m. `eqSpectators on [seated standing]` shows them at any time (testing), `off` hides them,
  `auto` goes back to normal, and `info` counts places.

Console: `eqHostCheck [type] [rating]` prints what your farm has against each requirement;
`eqHostWait` (testing) ends the wait before you can host again; `eqHostWeather <RAIN|SNOW|HAIL|TWISTER> [hours]`
(testing) counts hours of a weather at your running event.

### Sponsors

The Events tab's fourth tab, **Sponsors**, shows your sponsors and this year's offers (the rules
are `data/sponsors.xml`, read by `EqSponsorship`; `EqSponsorManager` runs them).

- **Who:** every sponsor is a brand from your own shop, mods included; no brand is named in the
  mod. Brands are sized by how many shop categories they make machines in, then how many price
  bands those span, then how many machines: the top 15% are **big**, the next 35% **moderate**,
  the rest **small**. A brand needs at least 3 machines to sponsor at all, 8 to be moderate and
  15 to be big; short of that it drops a size. A brand that makes easy-to-get kit (a small,
  medium or large tractor, a car, a truck, a telehandler or a loader; `easyCategories`) can be a
  small sponsor with just 1 machine. The game's own Lizard brand is left out.
- **When:** offers come at the start of each year, in January on any map (northern or southern; the log says which period that is) (and at once in a save that has none yet): up
  to 3 big, 4 moderate and 5 small, open for 6 months (long enough to book an event in the second half of the year).
- **Several sponsors:** up to 3 at once, each with all its own rules met. **Big** sponsors are
  always **exclusive** (no one else while they sponsor you, and you can only sign them with no
  other sponsor), **moderate** ones are exclusive half the time, **small** ones never. No two
  sponsors may make machines in the same shop category (Zetor and Steyr both make medium
  tractors, so not both); the panel names the clash. Your sponsors' machines never count as rivals
  for each other. A brand you already have isn't offered again until its contract ends.
- **The deal:** each offer rolls a strictness from relaxed to hard bargain (not shown by name;
  the terms tell it). Stricter deals ask more and pay more:

| Term | Relaxed | Hard bargain |
| --- | --- | --- |
| Their machines to own | what 75% of the size's budget buys at the brand's median price | 125% (always at least 1; at most 1 for small, 2 moderate, 3 big) |
| No rival machine priced within | 20% of one of theirs (same category) | 60% |
| Yearly popularity target | size target -10 | +10, and a top 3 finish |
| Branding required | Low | High |
| Fee | 80% | 130% |
| Repaint / repair / buying discount | 35% / 15% / 5% | 65% / 35% / 20% |

| Size | Fee per event | Pays at | Popularity | Target | Contract |
| --- | --- | --- | --- | --- | --- |
| Big | 120,000-180,000 | Championship, 25% at Intermediate | +10 | 70 | 3 years |
| Moderate | 25,000-40,000 | Intermediate and Championship | +6 | 55 | 1-2 years |
| Small | 3,000-6,000 | every event | +3 | 40 | 1 year |

- **Machines to own** (James, 2026-11-19): each size has a budget (big 250,000, moderate
  150,000, small 60,000) and the sponsor asks for about what it buys at the brand's median shop
  price. A maker of dear tractors asks for fewer than a maker of cheap implements: on the base
  shop Fendt asks for 1-2, John Deere 1-2, Claas 2-3, Horsch 2, every small sponsor 1. Offers
  and contracts from older saves are worked out again by this rule, never asking for more.

- The table shows each sponsor's logo, **Speciality** (the three shop subcategories it has the
  most machines in), contract, **Eligibility** (or why not: Already exclusive, Exclusive only, Sponsors full, Same speciality, Own rival kit, Need equipment, Need branding) and what it pays you; the panel adds its terms and
  the rival machines to sell. Window and discounts are on 5% steps. **Show in
  shop** opens the shop on the brand.
- **Signing** needs enough of their machines (owned or leased; machines borrowed for a contract
  don't count; a very cheap one, under a quarter of the brand's median shop price, counts as half), no rival machine inside the price window (sell it or return the lease first; the
  panel lists them), and the branding the offer asks for.
- **Branding:** the sponsor boards on all your placeables (our bleachers carry 3, 5 or 8, the
  cross country table 1, the plank corner 2, the 1.6 m drop wall 1, a show jump bought with
  Sponsor boards 2, the liverpool 3, the sponsor wall 2, the arch 3, the ride-through gate 1, each rope sign a tenth, all
  ropes together 1 at most) make **Low** (1 or more), **Medium** (5) or **High** (10) branding; the
  game shows only the word. The shop line on those items shows your branding now and with one
  more. The panel's **Likely pay** is what one event would pay today at each rating it backs.
- **Hosted events** at a rating a sponsor backs are named after the biggest of them ("<Brand> Show
  Jumping Classic", then the best paid), gain every backing sponsor's popularity, and each pays
  its own fee when the results come in: half at Low branding,
  75% at Medium, the full fee at High. A 3 Day Event pays 1.5 times the fee (three phases carry
  their name). No fee below the offer's required branding or if you no
  longer own enough of their machines.
- **The yearly target:** each contract year, host at least one event the sponsor backs at the
  target popularity. A miss cuts next year's fee to 75%; two misses in a row and the sponsor walks
  away. A met year puts the fee back to full.
- **Cancelling early** costs 15% of one event's fee for each year left (a part year counts whole).
- **Loans:** some offers say the sponsor **lends a machine** (big 60%, moderate 40%, small 25% of
  offers; Lizard's one-off sponsorship always does). On the first day of each event month it
  backs, each lending sponsor delivers one of its machines to the dealer: one of its dearest third,
  something that drives itself when it makes any. A popup says what came, and another the first time you get in it. It's leased to you for
  free (its price is 0, so no leasing costs and free repairs), you can use it for anything,
  plinths included, or return it early. It doesn't count toward their machines or the competitor
  clause. The sponsor takes it back when the month ends, or at once if the event is cancelled.
  If the dealer's yard is full, delivery is tried again each day.
- **Discounts** start 3 months after signing, on the sponsor's own machines: the buying discount
  in the shop (buying or leasing), the repair discount at the workshop (and on the Advanced Damage
  System mod's inspection, maintenance, repair and overhaul), the repaint discount on repainting.
  With two contracts for one brand the better one counts. Used machines (the shop's sale items)
  get no sponsor discount, as their price is already cut. When the discount applies, the shop's
  tiles show it in the same green badge as a used machine's (-20%), and the buy screen shows a
  **Sponsor discount** row with the sponsor's logo.
- The shop's block on rival machines comes in a later update.
- **Sponsor boards on show jumps:** the upright, oxer, triple bar, hogsback, 3 pole fan and
  liverpool have a **Sponsor boards** choice in the shop (+350). Pillars get a small sign on top,
  fan panels a board in place of the fan, picket wings an oval on the front, and the liverpool's
  water the logo too. With a signed sponsor their poles and trim take the sponsor's colour: the
  game's own paint for that brand when it has one, else a short list in the mod, else the colour
  you bought. The crossrail and cavaletti are training jumps and stay plain.
- **Sponsor wall** (2,500): a 1.20 m showpiece "brick" wall between brick pillars, the sponsor's
  logo across its whole face front and back (2 boards). The bottom is solid; the five top blocks
  fall like poles when hit (a rail), tipping off the wall and tumbling, and go back up after the
  round, with a knock as one is hit and a thud as it lands; each falls a little differently. The logo is cut along the blocks, so a
  knocked block takes its piece with it.
- **Sponsor gates** (cross country pieces, not jumps, no flags): the **Start/Finish Arch** (4,500,
  6 m wide, 3.6 m clear, a logo in the middle of the crossbar and up both towers, 3 boards) and the
  **Ride-Through Gate** (1,200, 4 m wide, 3.4 m clear, one board) to show the way round a course.
  Their banners or board take the Colour bought, or the sponsor's colour.
- **Rope Marker** (a fence, 20 a segment): a flimsy rope on thin stakes to mark the route, with no
  collision for horses, hidden like the course flags. Each segment is plain rope or rope with a
  small hanging sponsor sign; signs are only a tiny bit of branding (above).
- **Sponsor plinths** (always visible, Colour choice or the sponsor's colour, plain plaster): the
  **Drive-Through Plinth** (8,000; a deck 0.75 m up with a ramp at each end so trailers drive
  straight over; one board both sides), the **Display Ramp** (5,000) and **Large Display Ramp**
  (7,500; the machine parked facing either way, the board on the high front) and the **Product
  Ramp** (6,000; one bank 2 m up, mostly ramp with a short flat top, the board on its steep face;
  no flags of its own). Set two Product Ramps face to face, 2.5 to 8 m apart, and a machine parked
  on the ground between them counts as a place of its own: a triple plinth, or a cross country
  jump over the machine, high enough that the horse never comes near it (set course flags to
  ride it). A machine of your sponsor's brand (owned or leased, not borrowed for a contract)
  standing on a place counts as **2 boards**; each place takes one machine. The drop walls' decks
  count too, and a drop wall with any machine on its deck never hides.
- **Turntable** (25,000): a round plinth with a ramp flush to the back; its brushed metal disc
  turns once every two minutes while it holds a machine, and stands still when empty. A machine left on the disc with nobody in it, standing still, is
  after 3 seconds slid to the middle and held on the disc (out of the physics, like a ferry),
  turning with it, together with anything mounted on it (a wheel loader's bucket, a front
  tool). A machine towing a trailer isn't held, so a long trailer never swings round; unhitch it. Getting into any of them, hitching or unhitching, or selling gives them their physics
  back. A sponsor machine there counts **3 boards**. In multiplayer it holds nothing, so it
  doesn't turn (not tried).
- **Feedback:** stop the machine you drive on one of your places and a popup says "Sponsor
  equipment in place!", that it isn't your sponsor's brand, or that you have no sponsor. Each
  machine of another brand on show when a hosted event's sponsor fee is paid costs 10% of that
  fee (at most 50%). When a plinth is sold or removed, machines near it are woken so they drop.
- **Several sponsors:** each piece with boards shows one sponsor's logos and colour, never a mix;
  the pieces are shared out between your sponsors in turn, a piece keeps its sponsor when another
  signs, and a plinth shows the sponsor whose machine is parked on it (a product ramp with nothing
  on it, the one in its gap).
- **Pale logos:** a brand whose logo is white or very pale (measured on the game's own logos) gets
  its own colour behind it on the boards that can change colour (bleachers, show jump boards, the
  gates, the plinths), or dark grey if its colour is too light. The older textured boards (table,
  corner, drop wall) stay white.

#### Lizard's one-off sponsorship

Lizard, the game's own brand, is never a yearly sponsor. Instead (James, 2026-11-01), a hosted
event no sponsor backs has a **25%** chance of a free one-off offer from Lizard, rolled once the
month before the event (or when you book it, if that is for next month). A popup says what Lizard
wants: a branding level by the end of the event (Novice Low, Intermediate Medium, Championship
High) and its **Lizard Plinth** built at your venue. Accept or decline; an offer nobody answers
lapses when the event opens.

- **Accepted:** the event carries Lizard's name and +5 popularity, your boards show Lizard while
  the deal lasts (after any yearly sponsor), Lizard's machines on plinths count, and Lizard lends
  a vehicle for the event month. A yearly sponsor signed in the meantime takes the event and
  Lizard steps aside.
- **The Lizard Plinth** (500, in the construction menu's Buildings, Constructibles tab only while you have an accepted deal) is a
  constructible, like the game's rental houses: a few stakes until you deliver its materials to
  the triggers in front of it. There is one plinth per bulk material and all three are offered,
  so you build whichever suits your farm (James, 2026-11-19): **1,200 l stone**, **1,000 l
  wood chips** or **10,000 l straw** (tipped, or straw as bales) makes the mound (with the game's
  own heap material, as a real heap of it looks); **10,000 l of logs** (dropped at the wood trigger) go on top as
  a deck; **1,000 l of planks** (pallets) make the lizard at the back and the LIZARD board at the
  front. A Lizard machine on the log deck counts 2 boards, and the board 1.
- **Build time:** each stage takes an in-game hour once its material is in. A plinth with all
  its materials delivered but still building at the results counts as finished.
- **Results:** if the plinth is finished and the branding is there, Lizard pays 6,000 (Novice),
  18,000 (Intermediate) or 45,000 (Championship), half as much again for a 3 Day Event (James:
  the plinth is the same work at every rating, so Novice must be worth it). If not, nothing, and **no penalty**. Either way
  the plinth then collapses (the lizard tips over, the lot sinks) and is gone.
- Numbers are in `data/sponsors.xml` (`<lizard>`); the plinths come from
  `art/source/lizard_plinth.py`, which reads the same amounts. Multiplayer: the popup's answer is
  only taken on the host (not tried).

Console: `eqSponsors` lists the shop's brands by size, the brands with easy kit, the shop's
category names (easy ones starred), this year's offers and your contracts (with when their
discounts start); `eqSponsors age [n]` (testing) counts your contracts as signed n months
earlier, 3 by default;
`eqLizard [on|off]` (testing) makes Lizard's offer chance 100% for the session, so the whole flow can be tested; `eqLizard now [accept]` (testing) makes Lizard sponsor your booked event for sure (the popup, or accepted at once with `accept`), or your event already open this month;
`eqSponsorNew` (testing) makes a fresh set of offers now; `eqSponsorLoan [brand]` (testing)
has a sponsor (your lead one, or the brand named, such as LIZARD) lend you a machine now, and
`eqSponsorLoan end` takes it back. `eqShopProbe` (testing, with the shop open on a category)
writes the shop's layout to log.txt.

The mod counts a month each time the game sends a month change. Some time skips (developer
tools) move the calendar without one, so those months don't count.

## Buying horses

The dealer sells horses of every quality, priced by their talent: an ordinary horse costs about
what it does without this mod ($3,000-6,000), a good prospect $9,000-20,000, and now and then a
championship prospect $25,000-45,000. A good horse is an investment, not a quick flip:

- **Talent:** a horse's potential leans on its RLRM genetics, so RLRM's dealer quality setting
  also sets how talented the dealer's horses are. About 1 in 15 is a really good prospect.
- **Green:** dealer horses start a few points lower than a home-produced horse of the same age,
  so a good one needs a year or more of work before it wins much above Novice.
- **The dealer's word:** the potential words for a dealer horse end in "?" (High?, Very high?),
  under a "Potential (dealer's view)" heading. They are the dealer's view: usually right, about
  a quarter of the time generous by 6-14 points, and now and then modest by 5-12, so a word is
  sometimes a band too high or too low. After three
  months on your farm you find out. Usually you just "have a firmer idea of their potential";
  after a big overstatement you "might have been misled"; now and then the horse is better than
  the dealer let on. Its price moves to match.
- **Settling in:** a bought horse can compete straight away, but in its first month on the farm it
  performs 10% below its best (its condition on the day is scaled by 0.9). The Events tab says
  "Settling in: reduced chances", and the chance word already counts it.
- **Rest days:** a horse that started an event earlier in the same month needs a day off before it
  is back to its best. Competing again the next day (or the same day) in the same month costs 10%
  the same way ("No rest day: reduced chances"). The next day is fine when the month has changed,
  so at one day per month this never applies. Settling in and no rest day together multiply (0.81).
- **Price:** RLRM's price plus a premium. What the horse can do now (its two best stats) drives
  most of it: the premium doubles every 10 points above 60, so a horse with stats in the 80s is
  very expensive. Potential (the two best potentials, doubling every 7.5 points) is most of a
  young horse's value and a small part of a made horse's. A quarter of the premium is stud value,
  which a gelding loses. The rest scales with RLRM's health, drops while the horse is injured, and
  is gone once an injury has ended its career. The premium shrinks once the horse is past its peak. Selling goes through the
  same price, and RLRM's dealer markup means buying and selling straight back always loses.

In the test model, a talent-85 horse bought for about $10,500 is worth about the same three months
later, has paid for itself within the second year, and makes good money after that, before vet
bills. `eqDealer` (testing) lists the dealer's horses with their real potential and the
dealer's view of it.

**Horses that come with a farm:** some maps put horses in their farms' barns with no age and no
health (Midwest Moraines 4X does). Nobody feeds an unowned barn, so with RLRM they starve to
nothing before you buy the farm. When one of these reaches your farm it gets a fresh start: an
adult age of 4 to 12, full health, a normal weight and starting stats for that age. Only a
newborn with no mother, never ridden and almost no health counts, so a real foal or a sick
horse is never touched.

## Risk and retirement

- **Scratches:** a horse that is injured, ill, retired or unsound on the day doesn't start, and
  half the entry fee comes back. Now and then a horse loses a shoe.
- **Health:** RLRM's health follows feeding: a well-fed horse sits at 100, and it falls hour by
  hour while the pen's food is short, then climbs back once fed. Under 50 health a horse may be
  unsound on the day: a 10% chance for every 5 points (or part of 5) under 50, so 45 to 49 is
  10%, 40 to 44 is 20%, and 26 to 29 is 50%. At 25 or under it can't be entered, and one that
  drops that low after entering is scratched. The Events tab shows the chance in the horse's
  status ("Low health: 20% scratch") and the entry message repeats it. Poor health also raises
  the injury chance: 1.5x at 50 health, 2x at 0.
- **Eliminations:** refusals and falls over fences, pulled up in races. Cross country and
  steeplechase are the riskiest, dressage the safest. A horse out of its depth for the tier, or
  with low temperament, goes out more often. Eliminated horses win nothing.
- **Injuries:** rare, more likely on firm going, after a long trip abroad, for unfit or
  unhealthy horses, with low stamina and after a fall. An injury shows on the horse's Diseases
  page in Realistic Livestock. Treat it there (the vet bills RLRM's medicine line daily while the
  course runs) or leave it to heal for free, more slowly; or cull. Nothing is charged unless you
  start treatment, and the time counts in days, so an injury lasts its full time whatever day it
  happened. A hurt horse can't compete, doesn't train (its stats fade a little) and can't be sold.

  | Injury | How often | Treatment | Untreated |
  |---|---|---|---|
  | Bruised sole | 25% | 1 day, $400 | 1 month |
  | Hoof abscess | 18% | 1 day, $800 | 1.5 months |
  | Overreach cut | 17% | 1 day, $1,500 | 2 months |
  | Sore back | 15% | 1 month, $2,500 | 3 months |
  | Splints | 10% | 2 months, $1,200 a month | 4 months |
  | Tendon strain | 8% | 4 months, $4,000 a month | 9 months |
  | Chip fracture | 4% | 2 months, $12,000 a month | 12 months |
  | Torn suspensory | 3% | 6 months, $6,000 a month | 12 months |

  Resting always takes at least 2 days, so at 1 day a month the 1-month rests take 2 (treatment
  still takes 1). Injuries never spread and never kill. With RLRM's diseases switched off they are plain box
  rest for the untreated time, with no bills.
- **Illness:** every start carries 3 times RLRM's own monthly chance of its horse diseases
  (colic), times the trip's injury factor. A sick horse can't be entered until it is better.
- **Injury risk** shows on the Events tab as Low, Minor, Moderate or Risky (from about 0.75%, 2% and 3% injury chance a run): the Risk column
  is for a typical horse (discipline, level, conditions and how far the venue is), and the
  selected horse's panel shows that horse's own risk (its fitness, stamina, health and how likely
  it is to fall). It reads Off with injuries turned off.
- **Retirement is your choice, and permanent:** the Retire button on the horse's Diseases page
  (or `eqRetire <horse>`) retires a horse after a warning that it can't be undone, and the button
  then goes away. Only the `eqRetire <horse> undo` debug command brings a horse back.
  An injured horse still has to heal, but retired, its treatment costs 60% less, even mid-course.
- **Forced retirement** is off by default. With `eqSettings forcedRetirement on`, 1 in 10 chip
  fractures and 1 in 4 torn suspensories end a horse's career. `eqSettings injuries off` turns injuries off entirely.


## Dressage outfit

Extra wardrobe items for female and male characters (data/attire.xml). The top hat and tall
boots are our own models; the rest are base-game meshes:

- **Top hat** in black silk, tall or short (the short one is the same hat with the crown's sides
  squashed, 12 cm instead of 16 cm, like a dressage hat that's a safety helmet too). It hangs off the head's attach point and is set along the head
  joint's own axes (the nearest axes to the body's up and forward), so it sits the same however
  the head is turned when the character is dressed. It sits 0.085 m up and 0.003 m forward of the
  head joint, tilted back 15 degrees, size 0.98 (James's fit for both bodies).

- **Tall riding boots** in black, dark brown or red-brown leather (three items; the browns swap
  in their own diffuse, onto the pieces on the bones). Wardrobe clothes bend through skinning to the game's
  rig, which can't be shipped, so each boot is a shaft and a foot moved onto the shin and foot
  bones when the character is dressed. The foot lies along the line from the foot bone to the toe
  bone, turned up 14 degrees, so it follows the foot even when dressed in the saddle. They're
  sized to end 4 cm below the knee (0.85x to 1.15x) and sit 3 cm above the ankle bone. The shaft
  widens up the calf, from as modelled at its bottom to 1.4x side to side and 1.45x front to back
  (growing backwards from the shin, most of it low on the calf) at its top, all
  1.18x on top, leans back 6.7 degrees from the ankle and 2 degrees outwards (James's fit,
  2026-10-31). The i3d keeps an empty first child, as the game
  expects one after taking a geo item out of its file.
- **Breeches** (the riding trousers) with both colours the same, so the inner panel no longer stays
  white: white, cream, grey, black or navy. The seat pokes through the jacket's tails in the
  saddle, as it does with the game's own clothes.
- **Full-seat breeches**: the same breeches with our own diffuse, white with a dark upper seat
  (rows 1 to about 1.55 of columns G, H, A, B on an 8 x 8 UV test grid, ending lower at the seam, just under the jacket hem), so the poke-
  through doesn't show. White, cream or grey; the seat stays dark. Mapped on the female body.
- **Riding gloves** (the mechanic gloves) in black: a black diffuse and a flat normal map swapped
  in so they read as smooth leather, not knit. The colour is in the texture, as a swapped material
  loses the wardrobe's colours (the fabric back went white).
- **Jacket** (the tweed sports jacket) with a white shirt in black, navy, charcoal, dark green or
  burgundy. Its tweed texture and weave (normal map) are swapped for plain, flat ones each time a
  character is dressed, and its colours (colorScaleR/G) are set again from its own list and the
  picked colour.
- **Short boots** (the Chelsea boots) in black leather, by the same texture swap.

The items sit at the end of each wardrobe list, with icons in their first colour (the short boots
keep the game's icon).
## Hidden HUD (filming)

- When the game's HUD is hidden (the `gsHudVisibility` console command, or a HUD hider mod),
  everything the mod draws goes with it: the riding panel, centre alerts and prompts, help and
  welcome popups, course glow poles and lines, fence numbers, XC guide lines and L/R flag labels
  while riding. Construction mode keeps its guides and labels.
- Riding keeps working underneath: gait keys, training, rounds and course recording carry on, and
  the screens come back as they are when the HUD returns.
