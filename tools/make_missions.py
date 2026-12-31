#!/usr/bin/env python3
"""Builds missions 6-15 from drawn paths and proves each one before writing it.

For every mission it finds the shortest program (with and without Repeat) that
collects the bolt and ends on the flag, then checks the design rules. The game's
own tests run the reference programs again in the real engine.
    python3 tools/make_missions.py
"""
import heapq, itertools, json, pathlib

ROOT = pathlib.Path(__file__).resolve().parent.parent
STEP = {"N": (0, -1), "E": (1, 0), "S": (0, 1), "W": (-1, 0)}
TURN = {"L": dict(zip("NESW", "WNES")), "R": dict(zip("NESW", "ESWN"))}
NAMES = {"F": "forward", "L": "turn_left", "R": "turn_right"}
CONCEPT_WORD = {"sequence": "Sequences", "direction": "Direction", "loops": "Loops", "delivery": "Delivery"}

# id, concept, heading, path, bolt after this many steps forward, loops allowed,
# then: name, story 1, story 2, task, target, reflection, Pip's hello, Pip's win
M = [
 ("m6_round_the_shed", "direction", "E", "FFFRFFRFFF", 4, False, "Round the Shed",
  "The old shed stands in the way.", "Pip must drive all the way round it.", "Drive round the shed to the flag.",
  "Reach the flag behind the shed.", "Two turns the same way can bring you back again.",
  "A shed! Let's go round it.", "All the way round. Neat!"),
 ("m7_left_lane", "direction", "N", "FFLFFRFF", 3, False, "Left Lane",
  "Pip starts facing up the yard.", "Left and right now look a bit different.", "Follow the lane to the flag.",
  "Reach the flag at the end of the lane.", "Turn from Pip's side, not from your own side.",
  "I'm facing a new way. Careful!", "You turned it just right!"),
 ("m8_crate_maze", "sequence", "E", "FFRFLFFRFF", 5, False, "Crate Maze",
  "Crates are stacked in a tricky maze.", "Think about every step before you press Run.", "Find the way through the crates.",
  "Reach the flag past the crates.", "A long plan is made of small steps in order.",
  "So many crates! One step at a time.", "Through the maze. Wow!"),
 ("m9_long_hall", "loops", "E", "FFFFFF", 3, True, "Long Hall",
  "The hall goes on and on.", "Pip has room for only a few blocks.", "Use Repeat to drive down the hall.",
  "Reach the flag at the end of the hall.", "One Repeat can do the work of many blocks.",
  "That hall is long! Any short way?", "Two blocks did all that!"),
 ("m10_square_patrol", "loops", "E", "FFFRFFFRFFF", 5, True, "Square Patrol",
  "Pip is on guard duty tonight.", "The patrol has three sides that match.", "Repeat one side to patrol the yard.",
  "Finish the patrol at the flag.", "Find the part that repeats, then build it once.",
  "Guard duty! Each side looks alike.", "Patrol done. All safe!"),
 ("m11_big_stairs", "loops", "E", "FFRFFLFFRFFL", 4, True, "Big Stairs",
  "These stairs are twice as big.", "Every big step has the same shape.", "Climb the big stairs with Repeat.",
  "Reach the flag at the bottom.", "A loop can hold turns as well as moves.",
  "Big stairs! What is one step made of?", "You found the pattern!"),
 ("m12_zigzag_dock", "loops", "E", "FLFRFLFRFLFR", 2, True, "Zigzag Dock",
  "The dock zigzags over the water.", "Stay on the planks all the way.", "Zigzag along the dock with Repeat.",
  "Reach the flag at the dock's end.", "Loops make long zigzags short to write.",
  "Don't let me splash into the water!", "Dry wheels! Great work."),
 ("m13_two_halls", "delivery", "E", "FFFFFRFFFF", 5, True, "Two Halls",
  "The parts store is round a corner.", "Each hall is straight, but long.", "Use two Repeats to reach the store.",
  "Bring Pip to the parts store.", "You can use a loop more than once in a plan.",
  "Two halls! Two loops, maybe?", "Two loops, one smart plan!"),
 ("m14_stairs_and_hall", "delivery", "E", "FRFLFRFLFRFLFFF", 5, True, "Stairs and Hall",
  "Stairs lead down to a long hall.", "One pattern ends and a new one starts.", "Build one loop for each part.",
  "Reach the flag after the hall.", "Break a big job into smaller parts.",
  "First stairs, then a hall. Ready?", "One part at a time. Superb!"),
 ("m15_grand_delivery", "delivery", "E", "FFFRFFFLFRFLFRFL", 6, True, "Grand Delivery",
  "This is the biggest delivery yet.", "Use everything Pip has learned.", "Deliver the package across the yard.",
  "Deliver the package to the far bay.", "Engineers plan, test, fix and try again.",
  "The grand delivery! I trust your plan.", "Delivered! You built all of this."),
]

def draw(heading, path, bolt_at):
    x, y, h, cells, steps, bolt = 0, 0, heading, [(0, 0)], 0, None
    for move in path:
        if move != "F":
            h = TURN[move][h]; continue
        x, y = x + STEP[h][0], y + STEP[h][1]
        cells.append((x, y)); steps += 1
        if steps == bolt_at: bolt = (x, y)
    left, top = min(c[0] for c in cells), min(c[1] for c in cells)
    move_ = lambda c: (c[0] - left, c[1] - top)
    cells = [move_(c) for c in cells]
    return cells, cells[0], cells[-1], move_(bolt)

def run(floor, bolt, state, moves):
    x, y, h, got = state
    for m in moves:
        if m == "F":
            x, y = x + STEP[h][0], y + STEP[h][1]
            if (x, y) not in floor: return None
            got = got or (x, y) == bolt
        else:
            h = TURN[m][h]
    return (x, y, h, got)

def shortest(floor, start, heading, goal, bolt, loops, need_bolt=True):
    ops = [(1, [m], None) for m in "FLR"]
    if loops:
        ops += [(1 + n, list(body), times) for n in range(1, 7) for body in itertools.product("FLR", repeat=n)
                for times in range(2, 10)]
    first = (start[0], start[1], heading, False)
    best, queue, tie = {first: 0}, [(0, 0, first, [])], 0
    while queue:
        cost, _, state, plan = heapq.heappop(queue)
        if (state[0], state[1]) == goal and (state[3] or not need_bolt):
            return cost, plan
        if cost > best[state]: continue
        for price, body, times in ops:
            after = run(floor, bolt, state, body * (times or 1))
            if after and cost + price < best.get(after, 999):
                best[after] = cost + price; tie += 1
                heapq.heappush(queue, (cost + price, tie, after, plan + [(body, times)]))
    raise SystemExit("unsolvable")

def reference(plan):
    number = itertools.count(1)
    node = lambda m: {"id": f"ref_{next(number)}", "t": NAMES[m]}
    out = []
    for body, times in plan:
        if times is None: out.append(node(body[0]))
        else:
            head = f"ref_{next(number)}"
            out.append({"id": head, "t": "repeat", "n": times, "body": [node(m) for m in body]})
    return out

def main():
    plain = json.loads((ROOT / "data/missions/w1_m2_turn_at_the_sign.json").read_text())
    looped = json.loads((ROOT / "data/missions/w1_m4_repeat_the_steps.json").read_text())
    campaign_path = ROOT / "data/campaign.json"
    campaign = json.loads(campaign_path.read_text())
    text_path = ROOT / "data/translations/en.json"
    text = json.loads(text_path.read_text())
    missions = campaign["worlds"][0]["missions"][:5]
    for (short, concept, heading, path, bolt_at, loops, name, s1, s2, task, target, reflect, hello, win) in M:
        mid, number = "w1_" + short, len(missions) + 1
        cells, start, goal, bolt = draw(heading, path, bolt_at)
        floor = set(cells)
        width, height = max(c[0] for c in cells) + 1, max(c[1] for c in cells) + 1
        rows = ["".join("S" if (x, y) == start else "G" if (x, y) == goal else "*" if (x, y) == bolt
                        else "." if (x, y) in floor else "#" for x in range(width)) for y in range(height)]
        flat, _ = shortest(floor, start, heading, goal, bolt, False)
        assert flat == shortest(floor, start, heading, goal, bolt, False, False)[0], mid + ": bolt is a detour"
        par, plan = shortest(floor, start, heading, goal, bolt, loops)
        limit = par + (3 if par > 3 else 2)
        if loops: assert flat > limit, f"{mid}: solvable without a loop ({flat} <= {limit})"
        data = json.loads(json.dumps(looped if loops else plain))
        data.update(id=mid, layout=rows, start_heading=heading, max_blocks=limit, par_blocks=par, reference=reference(plan))
        (ROOT / f"data/missions/{mid}.json").write_text(json.dumps(data, indent=2) + "\n")
        entry = {"id": mid, "concept": concept}
        if number == 15: entry["package_attached"] = True
        missions.append(entry)
        for field, value in [("name", name), ("story_1", s1), ("story_2", s2), ("task", task), ("target", target),
                             ("concept", CONCEPT_WORD[concept]), ("reflection", reflect)]:
            text[f"mission.{mid}.{field}"] = value
        text[f"pip.hello_{number}"], text[f"pip.done_{number}"] = hello, win
        print(f"{number:2} {name:16} {width}x{height} flat={flat:2} par={par:2} limit={limit:2}", plan if loops else "")
    campaign["worlds"][0]["missions"] = missions
    lines = json.dumps(campaign, indent=2)
    campaign_path.write_text(lines + "\n")
    text["pip.done_5"] = "Delivered! The yard has more for us."
    text_path.write_text(json.dumps(text, indent=2, ensure_ascii=False) + "\n")

main()
