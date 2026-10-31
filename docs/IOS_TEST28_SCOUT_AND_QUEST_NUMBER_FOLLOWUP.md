# Test28 follow-up, 1 November 2026

Read-only USB diagnostics from installed build60930 are retained locally at
outputs/ios-test28-integration/latest-scout-status.json (outside the repository).

The Scout list reports phase `delivered`, one catalogue, zero missing artwork
and zero failures. The user confirms the Scout posters now display.
`account_menus.draw_hook_active` is false. Source inspection confirms that
ScoutDrawService has no caller in the installed account menu runtime. Therefore
this build supports catalogue browsing, not a completed draw integration.
Do not describe this as an account block or claim a pending draw was checked:
the diagnostic does not include the transaction journal.

The Town screenshot still lacks the promotional Scout banner/shortcut. The
current BannerWidget listener restores Shop/Mission only; it does not hydrate
the promotional banner catalogue. This is separate from TopLotteryUI artwork.

Pending, unshipped quest-number correction uses the exact `tag` from each of
the 249 original main-story quest records (including `Quest 1-1`, `Quest 2-1`
and `Story 2-2`). It observes the original QuestSelectButton refresh2d8150 and
restores text_quest_number only after checking its class, quest and difficulty.
The original lookupedf0 and Text::setString9ba97c are used. No quest, account,
formation, objective or reward is mutated by this display correction.
Portable projection/label assertions pass on Windows. Full native ABI regression,
Apple compilation, 53-hook graft validation and physical UI confirmation remain.
No Test29 IPA has been produced or installed.
