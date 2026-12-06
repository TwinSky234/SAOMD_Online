# Historical banner recovery

The supplied decoded banner table contains 1,536 image/navigation records. Of these, 572 have type 1 and 118 have type 2. Grouping by type and the unresolved target field `f004` yields 536 character-banner references and 104 weapon-banner references. These counts are not a claim to cover every historical release or distinct campaign. The remaining records describe other navigation content.

`catalog/recovered_banners.json` preserves all 690 Scout-related source records and image variants within those 640 groups. Regenerate it with `python -m tools.recover_banner_catalog`.

The table stores id, image, f002, type, f004 and f005. It contains no pool membership, item weights, original prices, step rules or guarantees. A banner image filename is not evidence of its complete pool. Null fields in the recovered catalog mean unknown, not empty or free. Entries remain unplayable pending evidence.

The raw banner records were already imported into `saomd.master_records`; this catalog adds explicit recovery status and grouping without changing the working personal banner or wallet. The native bridge currently routes only the personal banner; merely inserting database rows would not make historical banners selectable.

Next input needed: historical lottery active-list/detail/rate responses or a structured archive with full pool membership per banner. Featured-character lists alone do not establish the off-banner pool. Each recovered pool needs source provenance, character-ID validation, prices and step-rule validation before publication under a new banner ID. Weapon pools additionally require an equipment result adapter.

A public discovery source is https://saomd.fanadata.com/banners/204 ; the retrieved page exposes its title and character section but no complete pool or rates. It is not used to invent membership.
