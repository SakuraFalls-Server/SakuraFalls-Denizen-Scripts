# SakuraFalls Denizen Scripts — Security Review (High-Level)

Date: 2026-11-22
Scope: `scripts/` (136 `.dsc` files, 42 modules) + `data/`
Method: static review of all command definitions (`permission:` vs `permissions:`), world event handlers, `execute as_player/as_server`, inventory `give`/`take`, `menu_open` trust, TOCTOU / race patterns. No live exploit testing.
Status: **High-level pass only.** Each module below needs a follow-up lower-level analysis (to be requested manually per-module).
Update 2026-11-22 (follow-up): both Criticals patched in working tree (timebar gate, dealer claim + withdraw locks). See §7 patch log.
Update 2026-11-22 (severity re-tier): introduced **Very High** tier — see rubric below. 5 former Highs promoted.
Update 2026-11-23 (owner review + fixes committed as `e466d59`): menu left-click-only + drag-cancel, dailyrewards 5s ratelimit, templatetools perm/creative/volume fixes, apartments `regex_matches` injection guards. Very Highs re-tiered down — see §8.

## Severity rubric used in this file

- **Critical**: trivially exploitable by any player (or no perm), global impact (server clock, mass dupe/mint, RCE-equivalent). Fix immediately. Both Criticals are now FIXED.
- **Very High**: reliable money-mint / item-dupe into survival economy, or privilege escalation (op / arbitrary command as another player / creative→survival laundering), reachable with low/player perms. Fix next, before lower-level passes.
- **High**: serious but conditional — needs staff perm, or is loss/corruption rather than gain, or needs confirmation on live server.
- **Medium / Low**: spam, privacy, inflation, thin gating, needs audit.

Denizen note verified by grep: the only valid command-permission key is `permission:` (singular). `permissions:` and `tab_complete:` (single underscore) are silently ignored → no access control. Only one occurrence of `permissions:` existed in the repo (timebar) — now fixed, zero remain.

---

## 0. Two reported issues — verdict

### 0.1 FIXED Critical — `/addtime` open to all players (hotpatched in prod + fixed in tree)
`scripts/timebar/timebar_commands.dsc:7-8` was:
```dsc
permissions: timebar.command.addtime   # WRONG — should be `permission:`
tab_complete:                          # WRONG — should be `tab completions:` / `tab complete:`
```
Effect: Denizen ignores unknown keys, so the command has **no gate**. Any player can run `/addtime <duration>`. Handler `timebar_commands.dsc:11-16` has no `source_type` check and no bounds check — any parseable `duration[...]` is added to `server.flag[timebar_time]` and pushed to all non-nether/end worlds via `timebar_sync_sun` (`timebar_tasks.dsc:42-54`). Fix is trivial (`permission:` + max-delta clamp + `source_type` check), but verify prod hotpatch actually uses singular key.
Fix applied 2026-11-22: now `permission: timebar.command.addtime` + `tab completions: 1: <list[1m|1h|1d]>`. Gate closed. Remaining hardening (not yet done): `source_type` check + max-delta clamp (e.g. reject >1 h).

Grep confirms this is the **only** `permissions:` in the repo — no other command has this exact typo. Related copy-paste permission errors exist elsewhere (see templatetools), but not this mechanism.

### 0.2 CONFIRMED High — Furniture infinite placement (the banned player's "dupe" claim is credible)
`scripts/furniture/furniture_world.dsc:42-78` (`furniture_world_custom_block`, `on player right clicks block`):
checks `furniture.customblock.place`, validates held `iron_horse_armor` CMD, `determine cancelled passively`, `modifyblock` collision + `run custom_block_create`, sound — **never `take`s the held item**.

Contrast with the correct pattern in the same repo: `scripts/vehicles/vehicles_world.dsc:100-103` does `~run vehicle_create ...` then `take iteminhand`. Furniture is missing that line.

Result: **one furniture item → unlimited placements**. Not a classic inventory-double (break path `furniture_world.dsc:79-85` correctly gives nothing back — items are voided on break), but economically identical to duplication: no cost per place, `ratelimit <player> 5t` only slows it. Noteblock path (`furniture_world.dsc:6-11`, vanilla `places note_block`) does consume normally — only the `custom_block` (iron_horse_armor, ~64 variants in `furniture_config.dsc`) path is affected.

Catalogue access itself is correctly gated (`furniture_commands.dsc:7,14-16`: `permission: furniture.command.furniture` + must be creative unless op; `furniture_menu_give` in `furniture_tasks.dsc:95-103` checks `can_fit` then `give`), and `furniture_menu_give` has no perm re-check — but that only matters if called directly. The load-bearing flaw is place-without-consume in the world handler. Also no check that `target_block` is in a buildable region/apartment — relies on outside protection.

Stays **High, not Very High**: per owner note (§6.1) menu access is creative-only (unless op). Promotion condition: if lower-level pass proves survival players can retain catalogue items (gamemode-swap stash, admin gift, `gui_restore` edge), this becomes Very High (infinite survival items). Recommended follow-up: add `take iteminhand` (or explicit infinite-tool comment), permission + gamemode re-check in handler, target-region validation.

---

## 1. Risk overview by module

| Module | Purpose (1 line) | Highest finding |
|---|---|---|
| timebar | server clock + `/addtime` | **Critical — FIXED** — gate closed (`permission:`); null-arg/`duration` guards added 2026-11-30, no source/clamp per owner (CBs disabled, low risk) |
| furniture | creative furniture catalogue + custom-block placement | **High — FIXED 2026-11-30** — place/break/noteblock all CREATIVE-gated (strict, no op bypass); survival retention can no longer place or break custom blocks |
| dealer | weed-order → dropbox pickup + shared vault `/withdraw` | **Critical — FIXED 2026-11-22** — fastest-clicker-wins by design; claim + withdraw races locked |
| templatetools | WE-style set/schematic/fastcommand | **Low — FIXED 2026-11-23** — perms fixed, creative-gate + 50k cap; push/execute OP-only by design |
| dailyrewards | 7-day streak menu + `money give` | **Medium — FIXED 2026-11-30** — 5s ratelimit + `collect_reward` re-validates `day == proc[dailyrewards_day]`; stale menu re-opens; NO clicker==baked check (dropped per owner — task acts on baked `<[player]>` only) |
| lib/menu | shared menu click dispatcher | **Low — ACCEPTED 2026-11-30** — left-click-only + drag-cancel; no clicker-identity check anywhere — consumers act on baked `<[player]>`, never reference linked `<player>`; accepted per owner |
| apartments | housing, edit-mode creative stash | **Info — ACCEPTED 2026-11-30** — injection fixed via `regex_matches`; clone/hotbar laundering risk 0 per owner (`end_edit` wipes creative, drops/pickups cancelled, join forces `end_edit`) |
| liteprofilesutils | profile/group/op sync, LP interceptor | **By-Design/Info** — op→alts + group re-sync intentional; demote quirk noted |
| itemregistry | licensed-item anti-dupe tracker | **High — HARDENED 2026-11-30** — give-then-track + resync double-check/offline-skip; GIVE stays raw per owner (OP-only); transfer close/logout loss window accepted |
| invsee | staff `/invsee` viewer | **High — HARDENED 2026-11-30** — null/offline/slot-mismatch/`can_fit` guards + 10t ratelimit; steal intentional per owner, still staff-perm-gated |
| patdown | consent search (delegates to invsee) | **Medium — HARDENED 2026-11-30** — `until:60s` + target-online/world/distance(6m) re-check at accept; `pd` alias removed; still inherits intentional steal UI |
| payto | look-at-player pay confirm | **High — HARDENED 2026-11-30** — `<=0` rejected, 50M cap, online/balance re-check at confirm; Essentials as backstop, no distance re-check per owner |
| vehicles | armor-stand cars | **High — FIXED 2026-11-30** — `vehicle_id` null-guarded; slot-18 overwrite gone (`pending` stash + join restore, legacy-flag migration); online-full keeps vehicle |
| lib/gui_restore | inventory stash/restore | **High — HARDENED 2026-11-30** — dies/respawn restore added; wipe-on-close by design, all `give` paths must still avoid open-GUI windows |
| autoshop | static shops | **Low — ACCEPTED 2026-11-30** — clicker==baked NOT present (reverted per owner — `autoshop_buy` acts on baked `<[player]>` only); give-before-take TOCTOU dropped per owner (near-0, Essentials handles) |
| buildworld | build-world gate | **Low** — correct perms, op bypass by design; teleport task caller-gated |
| misc/mod_bypass | container bypass | **Low — By-Design 2026-11-30** — intentional staff tool, correct perm |
| misc/areashop patch | sign rent/buy shim | **Low — HARDENED 2026-11-30** — `region` `regex_matches[^[a-zA-Z0-9_+-]{1,32}$]` top + inside clickable; path-traversal closed, not a real exploit per owner |
| storyboard/intro | onboarding, `rpname/setdesc`, LP group add | **Info — ACCEPTED 2026-11-30** — downstream validates; laptop physically unreachable, replay harmless per owner |
| automoney | passive ¥500/30 m | **Low** — no AFK/cap check (inflation) |
| rankup | playtime/grade + demote sync | **Low/Info** — demote-only, no direct vuln; 2026-11-22 mistake-fix (adult gate + demote sync) staged |
| itemdb | item-database spawner | **Low — By-Design 2026-11-30** — OP-only perm, intentional mint; no-dupes-by-display correct; no clicker==baked check (tasks act on baked `<[player]>` only, per owner) |
| wardrobe | skin-book manager | **Low — FIXED 2026-11-30** — exact `strip_color == 邑邑邑邑鄇` title, `has_flag[wardrobe]` gate, vehicle checks on save/apply/delete/clear; no blob-shape check and no clicker==baked check per owner |
| guns | taser on flagged sword | **Low** — no perm, item-gated; confirm mint path |
| grab/carry | RP grab/carry requests | **Low** — no items; carry consent pattern is good |
| chat/phones/radio/friends/attributes/height/settings/animations/stroll/rolls/sports/announcers/staffmessage/suspension/character/tabcomplete/chestprotectinterop | RP chat, phones, radios, attrs | **Low-Medium** — perms correct except notes below; mainly spam/privacy/ratelimit issues |

Promotions summary: templatetools, dailyrewards, lib/menu, apartments, liteprofilesutils → Very High. Re-tiered 2026-11-23 after owner review + `e466d59`: all five downgraded (see §8). 2026-11-30: no open Very Highs; all Highs fixed/hardened/accepted per owner (see §9). Table above reflects final status.

---

## 2. Per-module high-level notes

### Economy / money
- **automoney** (`automoney_world.dsc`): minutely `money give 500` if `automoney_last` >30 m ago. First-join default `2000/01/01` = instant payout. No AFK check. Inflation only. Stays Low.
- **autoshop** (`autoshop_tasks.dsc:40-54`): `autoshop_buy` checks balance + `can_fit` + `ratelimit 10t` (good) but never verifies clicker == baked `player`; `give` before `money take` (wrong order). Config typo `itemdb_get.` (`autoshop_config.dsc:102,105`). Open: does `menu_open` enforce clicker identity / single-fire? Stays Medium — promote to High iff lower-level pass proves clicker spoof / double-fire bypasses payment.
- **payto** (`payto_commands.dsc:17-32`): only `is_decimal` check — negative/zero/scientific (`1e9`) not rejected; if Essentials honors negatives this mints/drains. Balance + `within[8]` checked before clickable, not re-checked at `execute as_player "pay <name> <amount>"`. Pattern is fragile though currently safe (server-derived name, decimal amount). Stays **High** — becomes Very High the moment a live test confirms negative/scientific amounts are honored.
- **dealer**: was §1 Critical. Single global `dealer_loc/order` — anyone clicking the right `player_head` claims another player's paid order (`dealer_world.dsc:5-13`). Flags cleared *after* `dealer_give_actual_items` (`dealer_world.dsc:31-35`) → simultaneous claims both pass. `/withdraw` (`dealer_commands.dsc:105-130`) drains shared vault on one coarse perm, no ownership/audit. `/order finish` has `wait 5m` in command queue but delivery gated by `dealer_order_cooldown` — `after server start` clears cooldown if `dealer_loc` exists (`dealer_world.dsc:14-16`) → restart bypasses wait.
  - Patched 2026-11-22 (see §7): claim lock `dealer_lock_collect expire:30s` + forced `wait 3s / textbox_flush` so AFK-on-textbox can't hold the lock; withdraw lock `dealer_lock_withdraw expire:10s` with corrected `waituntil ... .not` + clear-on-all-exits. Fastest-clicker-wins confirmed intentional, no owner check by design. Leftover (low): `def.location` passed but not re-compared, `empty_slots` not re-checked post-lock, second `finish` can overwrite unclaimed order, restart still clears cooldown early.
- **dailyrewards — Medium (was Very High, fixed 2026-11-23)** (`dailyrewards_tasks.dsc:40-55`): `collect_reward` still does no full re-validation (owner decision: Denizen slow, avoid bloat, trust dev-only menu). Mitigated by `ratelimit 5s` + server-authoritative menu (left-click-only + drag-cancel, see below). Residual: double-click within separate 5s windows still pays; accepted risk.
- **rankup**: read-only + demote-only sync. No injection surface in-repo; verify external AutoRank perms. 2026-11-22 staged mistake-fix: `rankup_get_active_path_surely` now gates Grade11/12 behind `in_group[adult]`; `rankup_sync_school` demote path fixed (Grade11 → remove 11+12 add 10; Grade12 → remove 10+12 add 11).

### Inventory / items (dupe surface)
- **furniture**: see §0.2. Stays High per above.
- **itemdb** (`itemdb_tasks.dsc:77-85`): `give` with no cost/log/perm re-check — security = command perm + `menu_open` flag unforgeability. Weak name dedupe (`itemdb_tasks.dsc:1-6,25-30`); `remove` by display name can nuke wrong entry. Stays Medium (intentional mint, thin gating).
- **itemregistry — High (transfer race is Very High candidate)**: anti-dupe system is itself a mint risk. `itemregistry_resync` (`tasks.dsc:127-156`) re-`give`s anything tracked-but-`!contains_item` — any NBT drift / nesting / false-negative = copy. `menu duplicate/give` (`tasks.dsc:232-248`, op-gated) mints untracked copies. Click/drop transfer (`world.dsc:38-52,97-120`) does take → `~run` (yield) → give with only 1 s `mid_transaction` guard → spam/close/logout race. Guards nuke on `current_inventory != stored` — relog/chunk identity changes can false-positive delete. Every guard starts `if player.is_op: stop` (op-exempt by design). `verblicense` leaks holder locations. Kept at High (not Very High) because mint paths are conditional (false-negative proof needed) or op-gated — but the take→yield→give race should be re-tested live as the first Very High candidate if confirmed reliable.
- **invsee — High (stays)**: (`invsee_tasks.dsc:13-31`): `invsee_take` = `take slot from target` + `give to viewer`, no read-only mode, no `can_fit`, no ratelimit; close+reopen loop double-takeable. Title starts with `邑邑邑` → interacts with `gui_restore` (possible grant-wipe on close — verify). Offline-player path (`invsee_commands.dsc:17`) unverified. Not promoted: requires `invsee.admin` (staff). Impact is high for victims but attacker bar is staff perm, unlike the Very High set.
- **patdown** (`patdown_commands.dsc:21-28`): `usages:1` clickable with no `until:` timeout, no distance/online re-check at accept; inherits full steal UI. Aliases include `pd` (likely collision). Stays Medium.
- **vehicles — High (stays)**: spawn correctly consumes (`take iteminhand`, `vehicles_world.dsc:103`); `vehicle_id` from `item_in_hand.flag[vehicles]` used without null check (`tasks.dsc:12-67`). Pickup (`tasks.dsc:96-118`) else-branch references wrong inventory (`player` vs `owner`) and overwrites slot 18 when full/offline — triggerable via quit/server-start cleanup. Vehicle keys (`diamond_horse_armor` CMD 1-9) overlap `itemregistry` pattern but carry no `itemregistry` flag → may be nuked by registry guards (verify load order). Loss/corruption, not reliable mint — stays High.
- **apartments — Medium / Low (was Very High, partial fix 2026-11-23)** (`apartments_tasks.dsc:54-113`, `apartments_world.dsc:20-33,96-103`): injection fixed via `regex_matches` (`name ^[a-zA-Z0-9_]{1,16}$`, `id ^apt_[a-zA-Z0-9_+-]{0,28}$`, 32 max). `begin_edit` ether-stash model confirmed intentional. Clone-guard still incomplete (only `clicks item`, `wait 1t` cursor wipe) — noted, no fix per owner; laundering risk remains housing-gated.
- **wardrobe** (`wardrobe_world.dsc:9-33`, `tasks.dsc:80-88,131-135`): matches any inventory with `contains[鄇]` (not `menu_is` secret key), then trusts `context.item.flag[wardrobe]` as `skin_blob` → forged head = arbitrary blob. Vehicle check blocks apply/clear but not save/delete. Stays Medium (cosmetic impact, needs forged-flag proof).
- **guns** (`guns_world.dsc:6-11`): material + CMD!=0 + `guns_taser` flag, `ratelimit 1s`. No perm — item provenance is the control; confirm mint path is staff-gated. Stays Low.
- **grab/carry**: no inventory handling, no dupe. Carry accept correctly re-checks empty/vehicle/distance²≤25 + 10 s expiry (`carry_commands.dsc:43-52`) — good pattern to copy elsewhere. Stays Low.
- **lib/custom_block** (`lib/custom_block.dsc:14-35`): `create`/`destroy` do no consume/drop by design — every caller must. Furniture place doesn't (bug); vehicles does (correct).
- **lib/menu — Medium (was Very High, fixed 2026-11-23)** (`lib/menu.dsc:78-111`): owner confirmed dev-only library — all 9 `menu_open` callers hardcode `script:`, none from user input. `context.item` is server-side so hacked clients can't forge flags. Fixed dupe-assist: `if <context.click> != LEFT → stop` (Denizen `==` is case-insensitive, so `LEFT` covers `left`) after `determine cancelled`, plus `on player drags` cancel. Residual: no clicker-identity binding (baked `player` vs clicker), accepted.
- **lib/gui_restore — High (stays)** (`lib/gui_restore.dsc:10-93`): any `give` while a special GUI is open is wiped on close (`inventory clear` + restore pre-open `map_slots`); crash/kick path relies on join-restore; death handling unverified (potential permanent loss). Rate-limit 0.75 s + day-name null dance is fragile; nested opens handled via load-then-save (verify re-entrancy). `anvil_input` (`lib/anvil_input.dsc:42-56`) takes `context.item.display` as input, `run`s callback from `player.flag[anvil_input]` — callbacks must sanitize (length/charset not checked here); global `take flagged:anvil_input` is broad. Loss/corruption class — High, not Very High.

### Privilege / auth / commands
- **timebar**: Critical (fixed), see §0.1.
- **templatetools — Low (was Very High, fixed 2026-11-23)**: `fastcommandpop` typo fixed (`poop` → `pop`), `fastcommand` perm `distributeover` → `fastcommand` (add LP node). Creative-gate (`gamemode != creative → stop`) added to `ttpack/ttschematic/ttundo/ttsetcursor/that/distributeover/fastcommandpush/pop/execute` + schematic paste in `world.dsc`. 50k volume cap on `ttsetcursor`/`distributeover`. Push/execute + `announce to_console` intentional, OP-only by design.
- **buildworld**: `permission: buildworld.command.buildworld` + in-script `has_permission[buildworld.access]` — correct. World handler skips ops (`is_op → stop`); `buildworld_teleport` task has no internal check (caller-gated — keep it that way). Check portals/chorus bypass of `on teleports`. Stays Low.
- **liteprofilesutils — By-Design/Info (was Very High, re-tiered 2026-11-23)** (`liteprofilesutils_world.dsc:22-54,100-110`): owner confirmed LiteProfiles UUID-voodoo (kick/rejoin swaps GameProfile UUID). Op→all-alts + group re-sync from `lastseengroups` + monotonic `lastbestlimit` intentional. Demote quirk noted, no issues seen live. LP interceptor `execute as_player` noted, no change.
- **suspension / staffmessage**: perms correct (`suspension.command.suspension`, `staffmessage.*`). No `execute`. Verify who holds nodes. No change.
- **tabcomplete** (`tabcomplete_data.dsc:87-169`, `tabcomplete_world.dsc:6`): filter-only, but exposes `gamemode/invsee/ban/...`; op sees all. Tab-hiding ≠ blocking — verify underlying Essentials/Vanilla perms independently locked. No change.
- **invsee+patdown / mod_bypass / areashop patch / intro**: see table + §3. `mod_bypass` (`misc/mod_bypass.dsc:20-24`) opens/switches any container in 10 m on one perm. `areashop patch` (`:21-24`) `execute as_player "as rent/buy <region>"` + `as_server "as reload"` — trace `region` source. `intro` (`intro_interactions.dsc:86,100,140,143,210`) `execute as_player "rpname/setdesc/spawn"` + `as_server "lp user <name> parent add ..."` — fixed strings + MC-name charset make it currently safe, but relies on downstream validation; no replay guard (`intro:done` only at end). All stay Medium.

### Chat / social (low severity, mostly correct perms)
`chat` (22 cmds), `phones` (10 cmds, procedural `tab complete:` is valid), `radio` (6 cmds, `radioswap`/`radiopanic` double-check categories — good), `friends`, `attributes`, `height` (1 s ratelimit + 135–195 cm clamp), `settings` (strict type/min/max/regex in `settings_tasks.dsc:6-34` — good), `animations`, `stroll`, `rolls` (2–200 int check; note `roll.*` vs folder `rolls.*` naming mismatch — verify LP nodes match), `sports` (no commands, gamemode-gated entry), `announcers` (perms correct; `intercom/advert` global `announce` with no ratelimit vs `news` 60 s — spam risk; `collegeintercom` correctly filters `has_permission[announcers.see...]`), `character/findname` (correct perm but de-anonymizes RP→real name — privacy scope), `chestprotectinterop` (op bypass + only `regions.first.owners` checked — multi-region overlap unverified). No change.

---

## 3. Cross-cutting patterns (check in every lower-level pass)

1. `permission:` vs `permissions:` / `tab_complete:` — timebar fixed, zero `permissions:` remain. Templatetools wrong nodes fixed 2026-11-23 (`fastcommandpop`, `fastcommand`). Every new command must be grep-checked.
2. Tasks with no internal auth (`invsee_open/take`, `dailyrewards_collect_reward`, `autoshop_buy`, `settings_set`, `buildworld_teleport`, `furniture_menu_give`, `itemdb_give`) rely on caller gating + server-authoritative menu. 2026-11-23: menu hardened (left-only + drag-cancel), dailyrewards 5s ratelimit. Clicker-identity binding still open, accepted risk.
3. `execute as_player "<cmd> <interpolated>"` appears in payto, areashop patch, templatetools fastcommand, liteprofilesutils LP interceptor, apartments `rg`/`as`/`addfriend`, intro. Each needs arg-sanitization proof (MC names `[A-Za-z0-9_]` are safe; free-form durations/commands/regions are not). Templatetools + liteprofilesutils are the Very High instances.
4. Check-then-act TOCTOU: payto balance/distance, dailyrewards eligibility, invsee take→give, autoshop balance→take. Denizen single-thread mitigates but `~run` yields + clickables + `wait` reopen windows. Dealer claim/withdraw TOCTOU patched 2026-11-22 via `dealer_lock_collect` (30s) + `dealer_lock_withdraw` (10s) — see §7.
5. `is_op` bypasses in buildworld, chestprotectinterop, furniture break/place, itemregistry guards, tabcomplete, no_various_trolls — verify op membership is minimal. Liteprofilesutils auto-op-propagation makes this Very High, not routine.
6. `gui_restore` wipe semantics: any grant while a `邑邑邑`-titled GUI is open is deleted on close unless re-saved. Every `give` path that can coincide with a menu (invsee, vehicle pickup, resync, admin gifts) must be audited against this.

---

## 4. Open questions (need owner input before lower-level passes)

1. Furniture: is infinite placement intentional (creative build tool) or should each place consume 1 item? Who holds `furniture.customblock.place/break` — all players or builders only? (Promotion condition: can survival retain catalogue items?)
2. Dealer: answered — single-global-order + shared vault + fastest-clicker-wins intentional. Who should hold `dealer.command.withdraw` (currently nobody)? Audit log wanted?
3. Invsee/patdown: answered — take intentional, must route via itemregistry. Should patdown get a separate read-only viewer? Who holds `invsee.admin` vs `patdown.command`?
4. Dailyrewards/autoshop/menu: does `menu_open` (`lib/menu.dsc`) enforce server-side slot→definitions binding, clicker identity, and single-fire? Can any `*_buy / *_collect_reward / *_take` task be `run` directly by a player? (Blocks Very High menu fix.)
5. Templatetools: what are the intended nodes for `fastcommandpop` (`poop` typo?) and `fastcommand` (currently `distributeover`)? Who may push vs execute fastcommands? Is `that` (`inventory set slot:hand`) intended for its perm holders? Should stored commands be allowlisted instead of free-form?
6. Liteprofilesutils: is op-propagation to alts (`world.dsc:51-54`) + group sync on join intended? Can `lastseengroups`/`lastbestlimit` server flags be influenced by players? (Very High — needs re-approval even though by design.)
7. Vehicles/itemregistry: are vehicle `diamond_horse_armor` keys exempt from registry nuking? What should happen on `contains_item` false-negative — re-mint or ticket?
8. Apartments edit: should licensed/vehicle items be blocked from entering edit mode? Are console `rg`/`as` commands still needed given flag checks? Is creative-clone acceptable for builders, and how is survival laundering prevented?
9. Payto/dailyrewards: does Essentials reject negative/zero/scientific amounts? What are the daily/autoshop price caps? (Decides whether payto joins Very High.)
10. Anvil callbacks: do all `anvil_input` callbacks sanitize length/charset? Is death excluded from `gui_restore` restore (loss risk)?

---

## 5. Suggested next steps

- Done 2026-11-22: `timebar_commands.dsc:7` → `permission:`; dealer claim lock + withdraw lock (see §7).
- Very High first (in this order): (1) lib/menu allowlist + clicker/definition binding + drag/collect/hotbar guards, (2) dailyrewards re-validation + allowlist + ratelimit, (3) templatetools fastcommand allowlist-or-remove + perm-node fix + uncapped-edit caps, (4) apartments creative-clone guard + registry-tracker update + `rg` audit, (5) liteprofilesutils op-propagation re-approval + LP interceptor audit.
- Then High: payto `>0` + cap + re-check-at-execute (live-test negatives first); itemregistry transfer race; invsee view-vs-take split; furniture gamemode gate; vehicles slot-18 + `vehicle_id` null check; gui_restore death/nesting audit.
- Then per-module lower-level analyses in this order: (1) menu + dailyrewards + autoshop, (2) templatetools + liteprofilesutils, (3) apartments + itemregistry + vehicles, (4) furniture + dealer + payto, (5) invsee + patdown + misc, (6) chat/phones/radio/social.
- Each lower-level pass should include: full file reads, `menu_open`/`gui_restore` interaction proof, `execute` arg-flow trace, and a live repro on a test server (double-click spam, relog-during-menu, two-player race).

*No code was changed in this pass except §7 fixes — review only.*

---

## 6. Owner notes (2026-11-22 answers — incorporated, no code changed)

1. **Furniture infinite placement: intended iff in creative.** Downgrades the §0.2 infinite-place from "unconditional bug" to "missing gamemode gate in world handler". `furniture_commands.dsc:14-16` gates *menu access* to creative (unless op), but `furniture_world_custom_block` (`furniture_world.dsc:42-78`) only checks `furniture.customblock.place`, not gamemode. If a survival player ever holds a furniture item (kept across gamemode swaps, e.g. `apartments_begin_edit` stash, admin gift, `gui_restore` edge), they get infinite survival placement. Lower-level pass should verify: can survival players retain catalogue items, and should the place handler add `if <player.gamemode> != CREATIVE → stop` (with op exception matching command logic)?
2. **Dealer global vault + fastest-clicker-wins pickup: intentional.** The Critical "no owner check" and High "non-atomic claim race" in §1/§2 are therefore accepted game design, not bugs. Remaining hardening for lower-level pass: two simultaneous claims both passing before flags clear (`dealer_world.dsc:31-35`) still duplicates the *same* paid order into two inventories (payer paid once, two claimants receive) — if fastest-wins is intended, add a claim lock so exactly one winner gets it. Same for `withdraw` TOCTOU (`dealer_commands.dsc:64,67,124`). Fixed 2026-11-22, see §7.
3. **Patdown/invsee take: intentional, must route via itemregistry.** `invsee_take` (`invsee_tasks.dsc:13-31`) steal is accepted use ("see offending item → take it"). Lower-level pass should then verify the transfer path: `take slot → ~run itemregistry_update_tracker → give` with only 1 s `mid_transaction` guard is race- and loss-prone (spam-click, close/logout between take and give, `can_fit` not atomic, `gui_restore_load` wipe on close). Confirm licensed takes never duplicate or void.

---

## 7. Patch log (2026-11-22 follow-up — code changed)

- **Timebar gate fixed** (`timebar_commands.dsc`): `permissions:` → `permission:`, `tab_complete: <empty>` → `tab completions: 1: <list[1m|1h|1d]>`. Verified zero `permissions:` remain.
- **Dealer claim race fixed** (`dealer_world.dsc:18-44`): added `dealer_lock_collect expire:30s` (check-then-set with no yield between check and set, so acquire is atomic); `def.location` threaded through from event; forced `wait 3s` + `~run textbox_flush` after flavor text so `textbox_state:continue` (which otherwise waits for player click) can't hold the lock past the expiry; lock cleared after `dealer_loc/order/total_quantity` clear.
- **Dealer withdraw race fixed** (`dealer_commands.dsc:116-134`): added `waituntil <server.has_flag[dealer_lock_withdraw].not>` + `flag server dealer_lock_withdraw expire:10s`, cleared on every early `stop` and on success. Initial version had inverted `waituntil` (waited *for* the lock); corrected in same pass. No owner check by design (fastest-clicker-wins intentional, `dealer.command.withdraw` held by nobody); audit log deferred.
- **Rankup mistake-fix staged** (`rankup_tasks.dsc`): `rankup_get_active_path_surely` Grade11/12 now nested under `in_group[adult]`; `rankup_sync_school` demote branches corrected (Grade11 → remove 11+12 add 10; Grade12 → remove 10+12 add 11).

---

## 8. Patch log (2026-11-23 follow-up — committed as `e466d59` + menu `click` fix)

- **Menu dupe-assist fixed** (`lib/menu.dsc:88-110`): `determine cancelled` first, then `if <context.click> != LEFT → stop` (Denizen `==` is case-insensitive) + `on player drags` cancel. Verified: valid context is `<context.click>`, not `<context.click_type>` (docs: `case "click" -> new ElementTag(event.getClick())`; `click_type` is only the event-line switch). `LEFT` covers plain left; `SHIFT_LEFT`/right/number-key/collect blocked from running scripts but still cancelled. Note: `<context.click_type>` would resolve null and break all menus — fixed to `<context.click>`.
- **Dailyrewards spam fixed** (`dailyrewards_tasks.dsc:45`): `ratelimit <player> 5s` in `collect_reward`. No full re-validation per owner (bloat concern).
- **Templatetools fixed** (`templatetools_commands.dsc`, `world.dsc`): `fastcommandpoop` → `fastcommandpop`, `fastcommand` perm `distributeover` → `fastcommand`; `gamemode != creative → stop` on all world-modifying commands + schematic paste; 50k `we_selection.volume` cap on `ttsetcursor`/`distributeover`; `that` gained `source_type` + creative checks.
- **Apartments injection fixed** (`apartments_tasks.dsc`, `apartments_world.dsc`): `name.regex_matches[^[a-zA-Z0-9_]{1,16}$]`, `id.regex_matches[^apt_[a-zA-Z0-9_+-]{0,28}$]` on all `rg/addfriend/delfriend` paths. Clone-guard left as-is per owner.

---

## 9. Patch log (2026-11-30 follow-up — High items, uncommitted working tree + owner corrections)

- **Timebar** (`timebar_commands.dsc`, owner version kept): missing-arg + `duration` null guards only. No `source_type` gate, no max-delta clamp — per owner: command blocks disabled in prod, no plugin executes commands besides Denizen itself, and large adds are not a real risk. Tab completions unchanged (`1m|1h|1d`).
- **Furniture** (`furniture_world.dsc`, owner version kept, rechecked): noteblock place now `determine cancelled` unless `CREATIVE`; custom-block place requires `CREATIVE` (strict, no op bypass); custom-block break now checks `custom_block_at == null → stop` first, then `determine cancelled` unless `CREATIVE`, then perm check → `determine cancelled`. Survival can no longer break custom blocks at all (no orphan-data path). `on custom event id:worldedit_edit` op-announce handler removed. No ungated furniture path left.
- **Payto** (`payto_commands.dsc`): reject `<= 0`, cap `> 50,000,000` (owner raised from 1M), re-check `is_online` + balance inside clickable before `execute as_player "pay ..."`. No distance re-check per owner (Essentials `/pay` is the safety net). Scientific (`1e9`) still passes `is_decimal` but is caught by the cap.
- **Itemregistry** (`itemregistry_tasks.dsc`): `generate_item` now gives-then-tracks (was track-then-give, resync race window); `resync` double-checks `contains_item` after `wait 1t` and skips offline/missing player holders with op notice instead of minting. Menu `GIVE` reverted to raw `give` per owner (OP/admin-only, weird-but-correct). Transfer click/drop paths unchanged (`take → ~run update_tracker → give` is already blocking; 1s `mid_transaction` guard kept).
- **Invsee take** (`invsee_tasks.dsc`, owner version kept): null-`player` guard, `ratelimit 10t`, null/offline target guards, slot-mismatch re-open, `can_fit` pre-check. No clicker-identity bind per owner edit. Steal stays intentional; licensed takes still route via `itemregistry_update_tracker`.
- **Autoshop** (`autoshop_tasks.dsc`, owner version kept): null-`player` guard + existing `ratelimit 10t` only. Payment-order swap and clicker bind reverted per owner; give-before-take TOCTOU accepted as near-0 risk (Essentials handles `money take`).
- **Vehicles** (`vehicles_tasks.dsc`, `vehicles_world.dsc`, owner version kept + legacy migration): `vehicle_id` null-guard in `vehicle_create` + invalid-item narrate on spawn; pickup else-branch no longer overwrites slot 18 (old code used `<player.inventory>` instead of `<owner.inventory>` and clobbered the slot) — online-full narrates and keeps the vehicle, offline-full stashes `vehicles_pending` + destroys, restored on join with `can_fit` check. Join handler also migrates any legacy `vehicles_i_need_help` flag → `vehicles_pending` one-time (flag cleared after move; accepted risk: overwrites a concurrent `pending` value, but owner notes nobody carries the legacy flag). Recheck fix: migration used `has_flag` (boolean) instead of `flag` (value) — corrected, plus legacy-flag clear so it can't re-overwrite every join. `adjust server save` kept on stash/restore paths.
- **gui_restore** (`lib/gui_restore.dsc`): added `on player dies` + `on player respawns` → `gui_restore_load` so death drops pre-GUI inventory instead of wiped/empty state (dupe/loss). Wipe-on-close semantics otherwise unchanged — any `give` during an open `邑邑邑` GUI is still deleted by design; keep auditing all `give` paths (invsee, vehicle pickup, resync, admin gifts) against this.

Left open (needs live test / owner call, not changed): liteprofilesutils op-propagation (by-design), itemregistry take→yield→give close/logout loss window, `gui_restore_later` join-wipe (wardrobe clearitems only, harmless).

---

## 10. Patch log (2026-11-30 follow-up — Medium items, owner review decisions)

- **Patdown** (`patdown_commands.dsc`): removed `pd` alias; both clickables now `usages:1 until:60s`; accept re-checks `target.is_online`, same world, `distance <= 6` before `invsee_open`. No searcher-online re-check (owner edit stands).
- **Areashop patch** (`areashop_right_click_sign_patch.dsc`): `region.regex_matches[^[a-zA-Z0-9_+-]{1,32}$]` at task top + inside `purchase` clickable (closes `../` path traversal into `../AreaShop/regions/<region>.yml`).
- **Wardrobe** (`wardrobe_world.dsc`, `wardrobe_tasks.dsc`): title `contains[鄇]` → `strip_color == 邑邑邑邑鄇` + air/null guard; `has_flag[wardrobe]` gate; no blob-shape check per owner (malformed blobs fail client-side Mojang deserialize anyway, cosmetic only); vehicle checks on save/apply/delete/clear.
- **Dailyrewards** (`dailyrewards_tasks.dsc`): `collect_reward` null-guards, `ratelimit 5s`, recomputes `proc[dailyrewards_day]` and stops + re-opens menu on stale `day`; null-reward guard. NO clicker==baked check — dropped per owner, task trusts baked `<[player]>`.
- **Menu consumers** (`autoshop_tasks.dsc`, `itemdb_tasks.dsc`): clicker==baked guards REVERTED per owner — `autoshop_buy`, `itemdb_give`, `itemdb_menu` act purely on baked `<[player]>` and never reference linked `<player>` (clicker). Busted by decision, not by accident; dispatcher stays generic.
- **Dropped to 0/Info per owner, no code change**: autoshop give-before-take TOCTOU, mod_bypass (by-design staff tool), intro `execute` chain (downstream validates, laptop unreachable, replay harmless), itemdb mint (OP-only, no-dupes-by-display by design), apartments clone/hotbar laundering (risk 0 — `end_edit` wipes creative, drops/pickups cancelled).
