# Guild raffles

Migration: `V20261222_007__guild_raffles.sql` (expand only, no DML).

| Table | Written by |
| --- | --- |
| `guild_raffles` | API |
| `guild_raffle_entries` | Coddy (enter and leave) |
| `guild_raffle_winners` | API |

## Semantics

- Every change locks the `guild_raffles` row first, then balances. Entries are
  accepted only while `status='OPEN'` and `ends_at` is in the future.
- Coins: entering charges `entry_price` from `user_economy`; leaving before the
  end or a cancellation returns exactly `paid_amount`. After the draw, the coins
  paid leave circulation. `prize_coins` is credited in the draw transaction.
- A temporary role prize becomes a `MANUAL` grant in `user_temp_roles`; the
  existing reconciler applies and removes it.
- A redraw takes back the automatic prizes and records who asked and why.
- `announcement` is claimed (`SENDING`) before Discord is called and is never
  replayed when the outcome is unknown.

## Deployment order

1. Apply this migration (current API, Coddy and Front ignore the new tables).
2. Coddy (publishing, entry button).
3. API (management and draw).
4. Front.

Rollback = previous versions; the tables can stay. Raffles already open would
stay without a draw until the API returns.
