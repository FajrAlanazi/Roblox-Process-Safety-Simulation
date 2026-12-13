<div align="center">

# The Last Shift: Northern Sector
### A Gamified Process Safety & HSE Simulation — Roblox Studio × Luau

*90 minutes, 350 m underground, 1–4 players. Every mechanic is a real industrial failure.*

![Engine](https://img.shields.io/badge/Engine-Roblox%20Studio-00A2FF?style=flat-square)
![Language](https://img.shields.io/badge/Language-Luau-2C2D72?style=flat-square)
![Sync](https://img.shields.io/badge/Sync-Rojo%207-E13835?style=flat-square)
![Players](https://img.shields.io/badge/Players-1--4%20Co--op-3FB950?style=flat-square)
![Platforms](https://img.shields.io/badge/Platforms-PC%20•%20Mobile%20•%20Tablet-8B949E?style=flat-square)
![UI](https://img.shields.io/badge/UI%20%26%20Audio-100%25%20Procedural-F0B429?style=flat-square)
![License](https://img.shields.io/badge/License-All%20Rights%20Reserved-A40000?style=flat-square)

<img src="assets/diagrams/crt-hud-preview.svg" alt="CRT HUD preview — hallucination meter, H₂S detector, mask status" width="100%"/>

*In-game CRT HUD · phosphor green aesthetic · hallucination meter, H₂S detector reading 142 ppm, mask status, crew roster with a spectral teammate, and Abu Saleh's radio warning that the hiss has stopped because olfactory paralysis — not the gas — has.*

</div>

---

## 1 · The Pitch

**The Last Shift: Northern Sector** is a bilingual (Arabic / English) psychological horror simulation that turns **process safety and HSE** into gameplay. Players are a shift crew sent back into a sealed underground phosphate processing plant that was shut down 15 years ago after an industrial disaster. Over 90 minutes they must carry out three real safety-critical operations, recover five pieces of evidence tying real-world industrial tragedies to the fictional 2011 incident, and come back up alive — without a single safety violation if they want the True Ending.

It's a portfolio piece that sits at the intersection of **industrial engineering**, **functional safety (IEC 61511 / ISA-84)**, **human-factors design**, and **real-time game systems** in Luau on Roblox.

> **Who built it.** Fajr Atif Al-Anazi — industrial engineering × computer science.
> This repository is a public portfolio showcase. See the [License](#13--license).

---

## 2 · Real Disaster → Game Mechanic Mapping

Every quest in the game is modelled on a documented industrial failure. The table below is the design brief and the teaching outcome at the same time.

| Disaster | Year · Location | Technical failure mode | Game mechanic | Safety-engineering lesson |
|---|---|---|---|---|
| **Bhopal** | 1984 · India | Methyl isocyanate release; cooling, scrubber and flare all disabled at once. H₂S has the same olfactory-paralysis property. | **Quest 1 — Relief Valve RV-7.** Must start cooling → open scrubber S-7 → release RV-7 **in order**. Venting out of sequence releases a lethal ppm burst. Above 100 ppm the hiss stops; only the detector LCD tells the truth. | Parallel safeguards don't help if all of them are bypassed. Senses are not a measurement. |
| **Piper Alpha** | 1988 · North Sea | Pressure Safety Valve removed for maintenance; permit-to-work lost between shifts; pump started unknowingly. | **Quest 2 — Lost PTW-117.** Server-enforced LOTO: find permit → open CB-3 → apply personal lock (tag shows your name) → verify zero energy → **second person** switches to pump C → owner removes lock → re-energise. Touching the pump before isolation = shock + logged violation. | Permits, personal locks, and the two-person rule are the chain that carries truth across shift handovers. |
| **Therac-25** | 1985–87 · USA / Canada | Race condition in therapy software; rapid command re-entry produced lethal radiation while screen read "SAFE". | **Quest 3 — XRF Console.** Six commands must enter with **≥ 8 s between each**. Faster = `MALFUNCTION 54`, radiation pulse, sequence resets. No on-screen countdown — crew counts aloud. Source visibly glows through the glass; the screen still says `SAFE`. | Software interlocks alone are not a safety barrier. Independent, physical confirmation is required. |
| **Goiânia** | 1987 · Brazil | Abandoned Cs-137 medical source; blue-glowing powder spread through neighbourhoods. | **Side Quest 1 — Majed's Notebook.** Cs-137 density gauge is cracked. Blue-glowing handprints trail from the measurement room to a worker's locker, where his notebook and his daughter's crayon drawing lie inside. | Orphan sources are silent bombs. Labelling, inventory and decommissioning are lifetime responsibilities. |
| **Sago Mine** | 2006 · West Virginia, USA | Explosion traps 13 miners; they hang curtains for clean air and write farewell notes. False "all survived" message. | **Side Quest 2 — Seven Helmets.** Crawl under a ventilation curtain into the collapsed tunnel; find 7 miner helmets and a farewell note on the back of a permit. The emergency speaker lies: *"Rescue team has arrived."* | Emergency equipment must be inspected, not catalogued. Premature messaging multiplies grief. |
| **Tokaimura** + **Texas City** | 1999 Japan · 2005 USA | Tokaimura: uranium solution mixed by hand in buckets to "speed things up". Texas City: refinery explosion; operator had worked 12 h/day for ~29 days straight. | **Side Quest 3 — Salem's Shift Log.** Hand-mixing room contains a melted steel bucket, burnt wall silhouettes, and 3 shift-log pages — Salem worked 29 consecutive 12-hour days with denied leave requests. | Shortcuts around approved procedures and chronic fatigue are organisational errors first, individual errors second. |
| **Byford Dolphin** | 1983 · North Sea (Norway) | Diving chamber clamp opened while under pressure; no interlock. Explosive decompression killed five. | **Side Quest 4 — Pressure Chamber.** Four chambers show unequal pressure. Rotate valves until all read **6 bar**, then open the hatch for the black box recorder. Forcing the clamp early = violent decompression event. | No critical operation may rely on human memory alone. Interlocks prevent the mistake before it happens. |
| **Brumadinho** + **Aberfan** | 2019 Brazil · 1966 Wales | Brumadinho: tailings dam collapsed at lunch, buried the cafeteria, 270 dead despite warnings. Aberfan: coal tip slid onto a school, 144 dead (116 children), warnings ignored. | **Side Quest 5 — Cafeteria Glass.** Stand 10 seconds in front of the mud-flooded cafeteria glass; buried radios still ring underneath. The supervisor's locked drawer then opens — inside is the geotechnical safety engineer's warning, stamped **REJECTED**. | A rejected warning is not the end of the story. Risk assessments must change decisions, not fill drawers. |

---

## 3 · Safety Architecture

The simulation implements a **2oo3 voted** Safety Instrumented Function around H₂S detection, LOTO energy isolation, and sequenced actuation — the same pattern used in real SIS design.

<div align="center">
<img src="assets/diagrams/safety-architecture.svg" alt="Safety Architecture — 2oo3 vote, LOTO, sequenced final elements" width="100%"/>
</div>

- **Field layer.** Three H₂S sensors (A / B / C) with vendor diversity; CB-3 auxiliary contact; ΔP interlock on the decompression hatch.
- **Logic layer.** A 2-out-of-3 voter tolerates one sensor fault without a false trip or a missed demand. Latched LOTO logic enforces the stage-by-stage energy-isolation procedure.
- **Final elements.** Cooling pump → scrubber S-7 → relief valve RV-7, actuated **in order** by the voter. The pump P-201 lockout is gated by the LOTO lock. The DCP-13 hatch release is mechanically interlocked to the ΔP signal.

The game's quest logic is a direct 1:1 of this architecture: every verification step on this diagram is a server-authoritative check in Luau.

---

## 4 · The Mimic — Local Context-Aware AI

The antagonist, **The Mimic**, is driven by a fully-offline intent engine: **no `HttpService`, no API keys, no network calls**. It appears at hallucination ≥ 60 %, takes on the player's own avatar (or a teammate's with a slightly misspelled name), and tries to lure the crew into unsafe actions.

<div align="center">
<img src="assets/diagrams/mimic-ai-flow.svg" alt="Mimic Intent Engine — normalize → intent → context → lure response" width="100%"/>
</div>

**Pipeline.** Chat input → Arabic normalisation (unify alef/taa-marbuta/yaa forms, strip diacritics and tatweel, collapse repeated letters) → weighted keyword intent detection → live player context (current room, mask state, H₂S ppm, active quest, nearest hazard, nearest *wrong* control) → context-filtered reply.

**Behaviour.** The Mimic persuades, it never attacks. It can **Point** at a control it would be unsafe to operate right now, **mime removing its mask** inside a gas zone, **mirror** the player's own movement and animations from behind a glass with a 1.5 s delay, or send **fake chat lines** that appear to come from the player — visible only to teammates whose hallucination is already ≥ 45 %. Approaching too close causes it to tilt its head and dissolve into black smoke; a flashlight banishes it. All of that comes with walkie-talkie static and squelch clicks; nothing it says comes from an external TTS or network.

---

## 5 · 100 % Procedural UI & Audio

The project uses **zero external image decals and zero uploaded audio Asset IDs**. Everything you see and hear is generated at runtime:

- **UI.** Every frame, meter, document, map, CRT scanline and icon is composed from `Frame`, `UIStroke`, `UIGradient` and `UICorner`. The H₂S detector, TDR console, LOTO tag, document viewer, CCTV screen and ending cards are all vector-built.
- **World.** The 14-room facility, corridor, surface briefing building, fluorescent lighting, 13 CCTV cameras, pipes, valves and reactor are generated by `MapBuilder` from a single `Config.Rooms` table.
- **Audio.** Ambience comes from the engine-bundled `rbxasset://sounds/*` library, re-pitched, reverbed and EQ'd in Luau. The Mimic's voice uses the native `AudioTextToSpeech → AudioFilter(Bandpass) → AudioDistortion → AudioEmitter` chain — with voice chat enabled, a teammate's real microphone is replayed from the Mimic's throat via `AudioEcho` with a 1.6 s delay.
- **Cross-platform.** A `Device` module scales every UI at runtime for phones and tablets, and a `TouchControls` module exposes the flashlight, mask and briefing panel as on-screen buttons.

---

## 6 · The Four Endings

| Ending | Condition | What happens |
|---|---|---|
| **Secret** | Hallucination at 100 % inside the control room | Sit in Abu Saleh's chair, pick up his radio, and begin guiding the next crew. Some shifts don't end — only the voices change. |
| **True** | 5 / 5 evidence + ≤ 1 team violation | Investigators arrive. All five pieces of evidence are handed over. Abu Saleh gets to say goodbye — and the Historical Documentation screen plays, covering each real disaster behind the game. |
| **Gray** | 2–4 evidence, or 5 with violations | Management meets the crew on the surface with an NDA and a bonus. The file is "closed" again. |
| **Bad** | 0–1 evidence, ≥ 5 violations, or timeout | The cable snaps. The crew join the souls of the mine, listed by name. |

Thresholds live in `Config.Endings` and can be tuned without touching logic.

---

## 7 · Project Structure

```text
├── default.project.json              Rojo project (folders → Roblox services)
├── assets/diagrams/                  SVGs shown in this README
├── ReplicatedStorage/Shared/         Config · Theme · SoundLib · Remotes · Documents · History · Silhouette
├── ServerScriptService/
│   ├── GameServer.server.lua         Bootstrap + Studio debug commands
│   └── Server/
│       ├── MapBuilder.lua            Procedural facility
│       ├── PlayerStateService.lua    Gas, oxygen, mask, violations
│       ├── HallucinationService.lua  Individual + collective hallucination
│       ├── CCTVService.lua           Anomalies + reports
│       ├── CoopService.lua           Lobby, descent, timer, radio
│       ├── QuestService.lua          Quest state machine
│       ├── Quests/                   Q1 Relief · Q2 LOTO · Q3 XRF · SideQuests
│       ├── MimicHallucinationAI.lua  Mimic spawning, lures, dialogue
│       ├── MimicIntentEngine.lua     Offline intent + context engine
│       ├── AbuSalehService.lua       Guide apparitions + Chapter 3
│       └── EndingManager.lua         Four endings
├── StarterPlayer/StarterPlayerScripts/
│   ├── ClientMain.client.lua         Client bootstrap + input
│   └── ClientModules/                HUD · Hotbar · CRT · CCTV · DocumentViewer · Mimic client · Endings · Touch…
└── dist/TheLastShift_Complete.zip    Packaged copy of the whole project
```

---

## 8 · Getting Started

### Prerequisites
- [Roblox Studio](https://create.roblox.com/download)
- [Rojo 7](https://rojo.space) — CLI **and** Studio plugin
- VS Code (recommended) — the repository ships `.vscode/extensions.json` suggesting the **Rojo** and **Luau Language Server** extensions.

### Live sync
```bash
git clone https://github.com/FajrAlanazi/Roblox-Process-Safety-Simulation.git
cd Roblox-Process-Safety-Simulation
rojo serve
# In Studio: new Baseplate → Rojo plugin → Connect
```

### Build a place file
```bash
rojo build -o TheLastShift.rbxlx
```

### Studio settings (one time)
| Setting | Value |
|---|---|
| `Lighting.Technology` | **Future** (Rojo sets this automatically via the project file) |
| Game Settings → Places → Max Players | **4** |
| `TextChatService.ChatVersion` | **TextChatService** |
| `VoiceChatService.UseAudioApi` | **Enabled** (optional, needed for Mimic voice replay) |

### Manual install (no Rojo)
Recreate the folders in Studio. `*.lua` → ModuleScript, `*.server.lua` → Script, `*.client.lua` → LocalScript. Each instance takes the file name **without** its extension. See `README.txt` (Arabic) for the exact path list.

---

## 9 · Controls

| Action | PC | Mobile / Tablet |
|---|---|---|
| Tools (Flashlight · H₂S Detector · LOTO · Files · TDR) | `1`–`5` | Hotbar tap |
| Flashlight · Gas mask | `F` · `G` | On-screen buttons |
| Interact | `E` | Prompt button |
| Close window | `Q` | On-screen close |
| CCTV | `A`/`D` then `R` and `1`–`4` | On-screen controls |

---

## 10 · Debug commands (Studio only)

```
/start          Begin descent
/hallu 70       Set your hallucination level
/mimic          Spawn the Mimic (try "وينك؟" or "الغاز؟" in chat)
/gas 150        60-second H₂S zone around you
/anomaly        Instant CCTV anomaly
/quest Q2       Complete a main quest
/evidence 5     Grant evidence
/ending True    Play an ending (Bad / Gray / True / Secret)
/time 5         Set remaining shift time to 5 min
```

---

## 11 · Tech Stack

- **Luau** (Roblox's typed Lua) — all game code.
- **Roblox engine** — `Future` lighting technology, `Atmosphere`, `ColorCorrectionEffect`, `BloomEffect`, `SurfaceLight`, native `Audio*` API chain, `CollectionService` tagging, `Humanoid:GetAppliedDescription()` for avatar cloning, `TextService:FilterStringAsync` for safe chat relaying.
- **Rojo 7** — live file-system ↔ Studio sync (`default.project.json`).
- **SVG** — all documentation diagrams in this README; no raster images.
- **Vanilla UI composition** — only `Frame`, `UIStroke`, `UIGradient`, `UICorner`, `UIListLayout`, `UIPadding`, `UIScale`. No ImageLabels.

---

## 12 · Historical Note

The facility, company and characters are fictional. The incidents they reference are real: **Bhopal (1984)**, **Piper Alpha (1988)**, **Therac-25 (1985–87)**, **Goiânia (1987)**, **Sago Mine (2006)**, **Tokaimura (1999)**, **Texas City (2005)**, **Byford Dolphin (1983)**, **Brumadinho (2019)** and **Aberfan (1966)**. The game summarises them for safety-education purposes. The *Historical Documentation* screen shown at the True Ending names each one with its date, location, failure mode, and the safety-engineering lesson it left behind.

> *Safety engineering is not paperwork. It is making sure every worker goes home after the shift.*

---

## 13 · License

© 2026 **Fajr Atif Al-Anazi**. **All Rights Reserved.**

This repository is published publicly for **personal portfolio review only**. No part of it — code, assets, diagrams, documentation or design — may be copied, redistributed, modified, forked for public use, used to train machine-learning models, or deployed as a Roblox experience without prior written permission. See [`LICENSE`](LICENSE) for the full terms.

---

<div align="center">

**Fajr Atif Al-Anazi** — Industrial Engineering × Computer Science
GitHub: [@FajrAlanazi](https://github.com/FajrAlanazi)

</div>

<!--
Copyright (c) 2026 Fajr Atif Al-Anazi. All Rights Reserved.
-->
