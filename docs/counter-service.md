# Behind the bar — playable counter milestone

## What to play

Run the project normally (F5): `CounterMain.tscn` is now the main scene.
The original `Main.tscn` dashboard can still be run with F6 as a legacy comparison.
The reference viewport is 1440 × 960 and scales with the window.

1. Open the doors. Each new group highlights its table. Click a staff portrait to assign it.
2. During service, the assigned server appears at the counter with an order and payment. Click each coin on the mat or use Collect all (Space). Pickup stages funds for change; settlement posts the sale.
3. Click bottle controls to place individual servings in the tray. Click a mug to return it.
4. Count out 1-, 2- or 5-gold coins. The ticket shows the bill and payment; calculate change yourself.
5. **Serve & settle** commits the transaction and resumes service. Wrong items
   leave the order open with corrective feedback and spend nothing.
6. Resolve rowdy-table choices, then arrange staffing and advance the next hour.
7. Close at 1am and review results. New Night asks before discarding an active night.

Keyboard: **1–5** add the corresponding product; **Q/W/E** add 1/2/5 gold;
**Backspace** removes the latest coin; **Enter** serves; **Space** advances an idle hour.
Buttons also support normal keyboard focus. Click tables to inspect occupancy,
server, satisfaction and rowdiness; between hours select a staff portrait to reassign.

The floor's small bars represent rowdiness toward the 15-point crisis threshold.
Staff bars show current stamina. Highlighted tables need input or have the active order.
The latest description stays visible and earlier events are available on demand.

## Transaction rules

Counter service is opt-in on `Simulation.counter_service_enabled`; the new scene enables
it. The legacy automated path stays available for comparisons and regression checks.
`AWAITING_ORDER` is a genuine simulation phase: advancing time, another table, or a
choice cannot bypass a pending order. Order IDs include night, hour and unique visit ID.

Demand uses the existing hourly quantity and price rules. Roughly a quarter of groups choose exact denominations. Others use just enough gold coins to cover the bill, including exact multiples of five. A bill of nine receives nine or ten. By default, short change gives −2 satisfaction and +3 rowdiness; excess change is pocketed. Sales reflect cash kept. Start each night with 16 singles, 12 twos and 6 fives (70 gold). The header shows settled value. Coin buttons include incoming tender and exclude staged change. Settlement records both coin mixes. If no exact combination exists, the server can break coins next door without losing the order. Each successful trip costs one extra stamina at hour end and immediately adds one rowdiness to every other occupied table assigned to that server. The popup names affected tables. No cash fee. Copper, silver and gold are worth 1, 2 and 5; stacks show up to ten layers with exact counts underneath.

The tray is a reversible preview. Only accepted settlement deducts stock, credits sales,
updates consumption and satisfaction, resolves the table's event, and writes a receipt.
Each receipt records order/visit ID, quantity, tender, change, sale and whether declined.
Duplicate and stale submissions cannot post twice. Receipts reset with the night.

If stock is short, the ticket requests the available amount and refunds the remainder.
Zero stock can be settled with a full refund. **Cannot serve** declines any order,
returns all payment, spends no inventory, and applies the existing failed-service penalty.
Exact-stock fulfillment earns the normal +1 service satisfaction. The old free-round
message now reports actual deltas, and using its final stock item is no longer penalized
when the promised round was completely supplied. Free rounds remain direct table
interventions, not a second manually prepared order.

No real-time countdown: simulation time pauses for every assignment, order and decision.
The pulsing NEW marker locks assignment to the incoming visit. Departing groups clear before admissions in normal speed.

## Validation

Godot 4.5 stable: 735 existing simulation checks, 74 legacy UI checks, and 50 new counter
checks pass (859 total). New coverage includes wrong/negative/noninteger quantities,
wrong change, duplicate/stale orders, stock conservation, receipts, shortages, declines,
restart, scene button signals, and ten complete seeded counter nights.

The real viewport was rendered using Godot's OpenGL compatibility renderer and inspected.
The serving action was moved into the fixed footer after the first layout check revealed
it below the fold. `tests/capture_counter.gd` reproduces a populated demonstration view
with staged items; it is a visual fixture, not a naturally played save game.

Native exports have not been rebuilt for this milestone. Run from the Godot editor.

## Next decisions, after a playtest

The broader direction is a keeper serving at the bar in an occupied city: orders,
physical transfers of goods and money, staff loyalties and resistance funding. This
build keeps the current fantasy roster and establishes the counter transaction seam.
It does not choose a historical country or implement faction currencies yet.

Suggested next bounded build: a second fictional currency,
and a night ledger. Decide denomination/exchange rules before introducing resistance
transactions. Then consider order patience, staff mistakes, loyalty consequences and
multi-night persistence. Optional LLM narration should receive already-resolved events;
it must not determine payments or mutate the economic ledger.

## Preview

![Real Godot viewport with a staged demonstration order](screenshots/counter.png)

## Staff stamina

Before advancing the hour or while assigning arrivals, look for the orange exhaustion warning on each staff card. It reflects current assignments, so check again after adding tables. Reassign between hours or use House ale once per server each night. This consumes one cheap ale and restores up to two stamina immediately, without changing time, assignments or sales. Already exhausted staff must rest normally.

## Implemented: coin feedback

- [x] Give copper, silver and gold distinct metallic pickup and payout sounds; soften overlapping sounds on Collect all.
- [x] Animate incoming coins landing on the corresponding drawer stacks, with a short bounce. Reverse the motion for change and undo. Keep the ledger independent of animation timing.

## Staff specialties and tense tables

Lysa, Mimi and Brakka start with 5, 7 and 9 stamina respectively. Hover a roster or counter portrait to inspect charm, service, stamina, assignments and tips. Select a table for its current event chance.

From 10 to below 15 rowdiness, a staffed table offers Talk them down. Chance in percent is 10 + 10 × charm + 5 × satisfaction − 15 for occupation officers only (satisfaction capped at ±4, final chance 10–95%). Success removes 4 rowdiness; failure costs 1 satisfaction. At 15 removal takes precedence. No stock is consumed by talking.

## Guest archetypes

The assignment ticket and selected table tooltip explain each party's trait. Origins and allegiance are independent future decisions. Staff checks no longer use fantasy race modifiers.

| Guests | Order | Trait |
| --- | --- | --- |
| Laborers | Cheap ale | A fully supplied free round reduces rowdiness by 4 instead of 3. |
| Merchants | Cheap wine | Short change costs 3 satisfaction instead of 2. |
| Veterans | Strong ale | +0.5 rowdiness per service hour above the normal rate. |
| Nobles | Mead | An incomplete staffed order costs 1 extra satisfaction. |
| Occupation officers | Good wine | Talk them down takes a 15 percentage point penalty before clamping. |

## Reading the floor

Faces show satisfaction (−2 or lower, −1, 0, +1, +2 or higher). The separate 15-segment meter shows rowdiness. One warning mark appears at 10, two at 13; removal still occurs at 15 during service. Hover for the underlying values and trait. Watch for a rising or shaking face, up/down chevrons for noise and a coin on tipped departures. Assignment cards preview Talk down at the party's current satisfaction, not a general success rating.

For a visual fixture run `godot --script tests/capture_counter.gd` with a display. It prints the path to counter.png. Table 4 should look delighted and dangerous at the same time. Preserve both numeric values independently for future narrative events.

Open Field guide (F1) for the icon legend, guest sprites and traits, staff rules and counter shortcuts. History opens earlier events separately. Both pause movement and automatic progression while open. Standalone windows start at the native 1440 × 960 resolution.

## Implemented: settings menu

- [x] Add in-game settings for window resolution, fullscreen/windowed mode (F11), pixel-art filtering, animation speed, and separate music and sound effects volumes. Save preferences between sessions.

Settings are saved in user://tavern.cfg. F11 toggles fullscreen outside dialogs. The Music bus is ready for future tracks; only coin effects currently produce sound. The drawer stays visible during payment. Movement speed affects walking and coin flights, not the simulation clock. Fast walks remains a separate shortcut.
