# Changelog

## 1.0.0 (2026-12-20): end of the PBC

The first release of **MOSHIMO: Earthquake Survival**, made in the 3-day PBC (Programming Boot Camp)
by a five-person student team using Godot 4.8 and Claude Code.

**Play it in the browser:** <https://moshimobousai.vercel.app> (desktop Chrome, Edge, Firefox or Safari;
keyboard and mouse).

You are an international student living alone in a small Tokyo apartment. You come home, pack an
emergency bag, go to bed, and wake up to a big earthquake at night. Take cover, make the flat safe,
get out of the building and reach the evacuation shelter at the primary-school gym.

### The game

- **A whole run in four phases:** preparation, the earthquake, the minutes after it, and evacuation,
  from the title screen to the final result.
- **Start on the street:** an old neighbour greets you, then you cross the road (the cars stop for you),
  unlock the autolock, take the elevator to the 6th floor and find Room 601. Your friend Yuki sends a
  message on the way.
- **A detailed 1K apartment:** kitchen with fridge, microwave and gas hob, bathroom, toilet and
  washroom, bed, desk, bookshelf, chest of drawers, clothes rack with a coat, a guitar and a
  full-length mirror that really reflects you.
- **Emergency bag packing:** find items all over the flat, pick them up in your hand and fit them into a
  5 x 8 grid bag. Some items are traps.
- **The earthquake:** wake in bed, get up and hide under the desk; the sooner the better. No cover means
  a head injury for the rest of the run (red screen edge, slower walking).
- **After the shaking:** the safety check, a phone earthquake alert, a fire in the neighbourhood, a
  broken mirror and glass on the floor (put your shoes on), and two mini-games: the clockwise gas valve
  wheel and the 4 x 4 breaker switchboard.
- **Time slips:** take the elevator, or leave with the gas or the breaker still on, and you see what
  happens, then the clock runs backwards and you try again. After a slip, what is still on glows red.
- **Evacuation through a living town:** emergency stairs, then a night town with more than 60 townspeople
  and moving cars. The crowd runs to the school gym with you and sits down on the mats inside.
- **Smartphone:** alerts, a chat app, a town map that shows where you are and YOUR HOME, and a
  flashlight.
- **Final result:** Preparation Score (bag) and Response Score (cover, stairs, gas, breaker, shoes,
  time), score cards and "Learn More" pages about real past earthquakes.
- **English and Japanese:** switch the language on the title screen.
- **Sound:** every sound is generated in code: the city, sirens, the quake rumble, a heartbeat, the
  elevator bell, doors, the bag zip and more.

### Built for the web

- Single-threaded WebGL 2.0 (`gl_compatibility`) web build, deployed automatically from `main`.
- A loading screen warms up the shaders before the first frame; no real-time shadows; mirrors render
  only when seen; town props fade out with distance; no 3D is drawn behind opaque screens.
- Headless import, run and unit tests (plus a web export) on every pull request.

### Known limits

- Desktop browsers with keyboard and mouse only; there are no touch controls.
- The first start in a browser still freezes for a while as shaders compile behind the loading screen.
- Not yet in Japanese: item names from the item scenes and the past-earthquake pages.

### Team

| Member | Role |
|---|---|
| AIDAN (@ai-davinci) | Mini Game Lead |
| KONATSU (@tunamayo55) | Gameplay Flow Designer |
| HARU (@kiyomiyahf364-cell) | Content QA Specialist |
| SANAKO (@mentaiko375) | Visual Design |
| ANDY (@aardv44rk) | QA Tester |

148 pull requests merged, from #1 (elevator and autolock lobby) to #232 (web performance and loading
screen).
