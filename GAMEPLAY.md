# Gameplay Reference

This document is intended to be a “source of truth” overview of the current cards, ball mods, and shop buffs as defined in the balance data under `data/balance/`.

## Cards
Card definitions live in `data/balance/cards.tres`.

### Saving Cards
Unplayed cards stay in your hand between volleys in the same fight. Each planning phase adds up to four new cards by default, with a maximum of seven cards in hand. If you save five cards, you draw two. Forfeiting reserve launches keeps your cards.

Pressing `Tab` during planning discards your hand, applies threat damage and starts a new turn.

### Starting Deck
From `starting_deck` in `data/balance/cards.tres`:
- Punch x4
- Twin Launch x2
- Guard x2
- Rally x1
- Focus x1

### Card Pool
The reward/shop pool is `card_pool` in `data/balance/cards.tres` (Wound is excluded).

### Card List
The catalog has 26 playable reward cards and one curse. Some require an unlock. Rarity weights are 5 for common, 3 for uncommon and 1 for rare. Exhaust removes a card for this fight. A workshop upgrade applies to one copy for the rest of the run.

| Card | Energy | Rarity | Effect | Upgraded effect |
| --- | --- | --- | --- | --- |
| Barrage | 2 | rare | +2 launches and +1 damage. Exhaust. | +3 launches and +1 damage. Exhaust. |
| Bomb | 2 | uncommon | Destroy up to 3 random bricks. | Destroy up to 4 random bricks. |
| Capacitor | 1 | common | Gain 2 extra energy next turn. | Gain 3 extra energy next turn. |
| Cascade | 3 | rare | Every third break this volley blasts nearby bricks for 1. | Every third break this volley blasts nearby bricks for 2. |
| Charge | 1 | uncommon | +1 damage. Retain for +1 per volley, 3 times. | +2 damage. Retain for +1 per volley, 3 times. |
| Focus | 0 | uncommon | +1 energy this turn. | +2 energy this turn. |
| Fortify | 2 | uncommon | Gain 12 block. Keep unused block for one more turn. | Gain 16 block. Keep unused block for one more turn. |
| Guard | 1 | common | Gain 5 block this turn. | Gain 8 block this turn. |
| Haste | 1 | common | Paddle moves faster for 2 turns. | Paddle moves faster for 3 turns. |
| Last Stand | 1 | common | Gain 4 block. Triple at half HP or less. | Gain 6 block. Triple at half HP or less. |
| Magnet | 2 | common | Pull bonus balls within 210 px toward the paddle this volley. | Pull bonus balls within 310 px toward the paddle this volley. |
| MOAB | 3 | rare | Destroy up to 10 random bricks. | Destroy up to 12 random bricks. |
| Overclock | 1 | rare | Double ball speed and damage this volley. | 0 EN. Double ball speed and damage this volley. |
| Parry | 1 | common | Block wounds this volley. | 0 EN. Block wounds this volley. |
| Punch | 1 | common | +1 volley damage. | +2 volley damage. |
| Purge | 1 | uncommon | Remove regen from up to 3 random bricks. | Remove regen from up to 5 random bricks. |
| Quickdraw | 1 | common | Gain 3 block and draw 1. | Gain 5 block and draw 1. |
| Rally | 0 | uncommon | Draw 2 cards. | Draw 3 cards. |
| Ricochet | 2 | common | Each catch stacks +1 damage on that ball this volley. | Each catch stacks +2 damage on that ball this volley. |
| Riposte | 2 | rare | Discard Parry. Destroy a random brick per Wound blocked. | 1 EN. Discard Parry. Destroy a random brick per Wound blocked. |
| Salvage | 1 | uncommon | +2 gold per bonus ball catch this volley. | +3 gold per bonus ball catch this volley. |
| Shield Bash | 1 | uncommon | Spend 5 block for +2 volley damage. | Spend 5 block for +3 volley damage. |
| Sloth | 1 | common | Slow balls this volley. | 0 EN. Slow balls this volley. |
| Twin Launch | 1 | uncommon | Gain an extra launch this volley. | Gain 2 extra launches this volley. |
| What Doesn't Kill Us | 1 | uncommon | Remove a Wound from hand for 2 energy. | Remove a Wound from hand for 3 energy. |
| Widen Paddle | 1 | common | Widen paddle for 2 turns. | Widen paddle for 3 turns. |
| Wound | 1 | curse | Pay 1 energy to remove it from your deck. | — |

## Ball Mods
Ball mod definitions live under `ball_mods` in `data/balance/basic.tres`.

| ID | Name | Cost | Description |
| --- | --- | --- | --- |
| `explosive` | Explosives | 50g | Explode bricks on hit. |
| `spikes` | Spikes | 50g | Ignore brick shields on hit. |
| `miracle` | Miracle | 75g | One floor bounce per ball. |

Notes:
- Mods are purchased as charges (e.g. `x2`) and selected in the Mods panel; selection applies to active balls.
- The “Persist” toggle keeps the selected mod active while charges remain.

## Shop Buffs
Buff costs and values are configured in `shop_data` in `data/balance/basic.tres`.

- Upgrade starting hand: `60g` (+1), capped by `max_hand_size` (default `7`).
- Vitality: `60g` (+25 max HP, heal 30).
- Surge: `70g` (+1 max energy), capped at +2 total.
- Wider Paddle: `60g` (+10 width).
- Paddle Speed: `60g` (+10%).
- Reserve Ball: `85g` (+1 per volley), capped at +1 total.
- Shop Discount: `50g` (-10% prices), up to 5 purchases per run.
- Shop Scribe: `45g` (+1 card on shop entry and each reroll), capped by shop max card offers (default `7`).

## Shop Actions (Defaults)
- Card price: `40g`
- Remove a card: `30g` on confirmation. Canceling is free.
- Reroll cards: base `20g`, scales by `1.8^rerolls`


## Reading a volley

Threat is the sum of surviving brick HP times the encounter multiplier, rounded once. Incoming subtracts block, down to zero. While a regular ball is in flight, the forecast includes one drop’s regeneration and pending reinforcements. Regular balls can trigger growth above the original HP. The board settles damage only after your launches run out, you forfeit, or you skip planning. A red lethal indicator warns that the forecast would consume all remaining HP.

Hover or focus a card for the projected change. Gray cards explain unmet requirements. HELD marks cards you saved. Launch damage is the starting damage of a fresh ball. Overkill carries leftover damage forward. A return restores base damage and applies Ricochet stacks for that ball. Press `I` to pause and inspect recent changes, relics and permanent bonuses.

## Route choices

- A workshop offers a full heal and removal of up to five Wounds, one upgrade, or one permanent removal.
- Events offer safe salvage or a trade. Challenges offer an optional elite with 25% extra threat for 45 additional gold and a relic.
- Elite victories award unique relics. Cold steel grants 3 block per turn. Spark coil grants 1 energy on the first turn. Prism adds a reward option. Siphon pays 2 gold per bonus catch. Echo bell grants 4 block on the first catch each turn. Live ember adds 1 damage per launch.
- The Warden rotates through four shield faces and an exposed interval. The Leviathan alternates exposed wings as the rows drift. Clear its left guards to expose the core. The Crown ignites surviving guards at half strength, then links its two exposed cores.
- Orange sparks damage adjacent bricks for 2. Paired rings echo 1 damage. Break a green reinforcement brick before a drop to prevent a new guard.

## Saving and replay

The game checkpoints at the map. After restarting, Continue returns to that checkpoint. Leaving during a room can replay that room. Finishing or abandoning a run clears its checkpoint. Run History retains up to 30 completed results and can start a fresh attempt with the same seed. Winning unlocks Expert with 20% more threat and 12% faster balls.
