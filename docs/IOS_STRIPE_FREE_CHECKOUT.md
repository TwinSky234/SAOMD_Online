# Live zero-cost diamond checkout

User selection: live hosted Stripe Checkout, no card-entry requirement and no
real charge. Stripe account connection confirmed as
`SAOMD-Restoration_TwinSky234` (live). Connection alone does not provide a server
API key or deploy an iPhone update.

## Prepared source

`supabase/functions/saomd-stripe-shop` implements three server endpoints:

- `POST /start`: registered game credential, product ID and durable UUID only.
  The server sets one line item, quantity1, SGD unit_amount0. Requests cannot
  supply prices, quantities, owner IDs, redirect URLs or card information.
- `POST /webhook`: verify the exact request bytes with the official Stripe SDK,
  enforce timestamp tolerance, retrieve the authoritative session and expanded
  line items, and fulfill a completed live `no_payment_required` zero order.
  Unrelated Stripe sessions are ignored. A browser success redirect never grants.
- `POST /status`: authenticated recovery for the same game owner and session.
  It uses the same fulfillment transaction as the webhook.

Credits lock the existing player wallet and use the existing currency ledger.
Request identity, rather than only session ID, prevents double-crediting even
after Stripe's session-creation idempotency retention expires. Replays return
the current wallet without replacing newer Scout spending. No formation,
inventory, rank, skill, tutorial or quest state is modified by this flow.

Pack amounts5/25/50/125/250/360/700 are the existing reconstructed historical
standard catalogue. They are not a verified complete original iOS SKU/price list.
All Stripe prices are actually zero; unavailable historical prices are not
invented or shown as official prices.

## Server configuration

Store a separate narrowly restricted **live** Stripe key in the project's Edge
Function secrets as `STRIPE_SECRET_KEY`. Prefer an `rk_live_` key. It needs
Checkout Sessions read/write and the permissions required for inline Product /
Price creation. Never put this key in chat, the app, committed files or logs.
The connector's own authorization cannot be extracted or reused as this key.

Configure a signed Stripe webhook for
`https://dwttylsjxqgpukszxayf.supabase.co/functions/v1/saomd-stripe-shop/webhook`
and store its signing secret as `STRIPE_WEBHOOK_SECRET`. Listen for
`checkout.session.completed` and `checkout.session.async_payment_succeeded`.
The latter is still subjected to the strict no-payment-required free-order
checks; this function does not support paid orders or subscriptions.

Deploy with `verify_jwt:false`: the function authenticates app requests with the
existing game credential and webhooks with Stripe signatures. Return pages are
static, contain no account information, and cannot credit an order. No schema
change is introduced. No deployment, key provisioning, webhook creation or live
checkout has occurred yet.

## Verification and remaining client work

### Deployment update — 30 October 2026

The function is now deployed on SAOMD as version2 (function ID
f604c6c2-ceb0-4156-bad5-a7b2fb94f030). The live webhook endpoint
we_1UWD8IHJjR1dP220rG5kGtfa was created, enabled for the two documented Checkout
events, and pinned to API2026-09-30.endive. The returned signing secret was NOT
printed, committed, saved locally or placed in the IPA.

Public `/health` reports only configuration booleans, never values and never
makes Stripe API calls. Following the user's secret updates, health returns200:
live key=true, webhook secret=true, test key=false. Unauthenticated `/start`
returns401, unsigned `/webhook` returns400. The function is now configured;
these checks do not verify the actual Stripe key's permissions, that the signing
secret matches the created destination, or a completed hosted order. No live
session/order or game credit has been created.
These facts supersede the earlier pre-deployment paragraph above. A configured
flag alone will still not prove that real Checkout permissions are valid.

- Deno type check passed with pinned Stripe23.0.0 and postgres3.4.9. Stripe23.1.0
  was published within Deno's minimum dependency age and was not used; that
  protection was retained.
- Eight Node contract/transaction tests passed, including concurrent duplicate
  fulfillment, cross-owner rejection, changed-price rejection, malformed line
  items, replacement-session replay, overflow and formation preservation.
- Two Deno tests using the actual Stripe SDK passed signature validation,
  modified-byte/wrong-key rejection and stale-signature rejection.
- SQL tests use a transaction fixture, not the live database. A real registered
  account, configured key, deployed function and signed live webhook must still
  be verified before calling this integration functional.

The backend client now exposes explicit start, restart recovery and terminal
acknowledgement methods. The request UUID is durably saved before HTTP; retries
reuse it. Returned sessions/URLs/owner/zero amount and completed wallet receipts
are validated. Status recovery reads the server's current wallet, never credits
locally, and cannot discard an open/uncertain order. Only a terminal order can be
acknowledged before another purchase. The journal contains no Stripe secrets or
game credentials. Synthetic transport tests are included in the macOS build.

macOS validation completed successfully in build41043997302, mirror commit
24b6bb1737cc07738cf2542c9ce37924c40a7d8a, canonical source
6bc54190c7b2b5d991036c09b473caa3311b4509. The new transport test passed97
assertions, existing co-op transport passed121, and all81 PASS-labelled test
programs plus the download-screen test completed before ARM64 bridge linking.
The bridge was compiled and retained in the private build release; it is not a
new installed IPA. The8 Node contract tests and2 Stripe signature tests also
passed locally after the configuration change. Neither these synthetic tests
nor the health probe complete an actual live Checkout order.

The next source batch now wires the original Town Shop widget to an iOS pack
list and SFSafariViewController. The widget's offline branch skipped native
touch registration; the adapter uses its original Widget callback-assignment
function946380 and replaces only this button's callback after initWidget61377c.
Town layout selectors1/3 are affected; Quest selector2 remains unchanged. It
hides the old Announce widget, restores Shop, and shows Mission only when its
original/saved-progress gate permits. No Scout footer handler is redirected.

Orders save before HTTP and resume on app activation, Safari Done or Refresh.
Only an authenticated completed-order result permits a fresh `/me` wallet read;
the same live API/UserInfo/owner/wire must still match. The original setter407734
updates the wallet and emits its original event. It changes only field620;
formation witnesses are compared before/after. The receipt is acknowledged only
after wallet readback, then a Receive popup shows the actual granted amount.
Cancelled/open orders remain pending and can be resumed; expired orders release
the slot without credit. No browser redirect credits an order.

The Shop page may be closed while HTTP is pending; the durable journal remains
recoverable. A per-page native wallet epoch refuses an older `/me` response if
an in-flight Scout/claim changed the native balance. A subsequent Refresh reads
the server again. Local interleaving/readback tests passed; this is not a local
diamond increment or a replacement of the account profile/formation.

The Town, widget/touch ABI, button RTTI and wallet-event native pins passed the
read-only verifier `tools/verify_ios_town_shop.py`. Final source6ee1716 passed
macOS build41047699465/job124035742404, all82 PASS-labelled programs plus
DownloadScreen and ARM64 UIKit/SafariServices linking. A real device/Stripe
order test is still required. This adds signed hook45;
the installed44-hook Test24 cannot gain these UI changes from server settings.
No IPA was packaged or installed for this checkout. The rest of the iOS restoration remains tracked
in `IOS_PORT_STATE.md`; a successful compile does not establish gameplay parity.
