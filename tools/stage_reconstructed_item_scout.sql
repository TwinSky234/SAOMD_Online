-- Reserve receipt identities for the reconstructed item Scout endpoint.
-- Campaign windows are published separately through ios_content_packs.
with rules (item_id, name) as (values
    (30006, 'Assault Team Record Crystal Scout'),
    (60051, 'Countdown 1 Ticket Scout'),
    (60052, 'Countdown 1 Ticket Plus Scout'),
    (60053, 'Countdown 1 Ticket VIP Scout'),
    (60181, 'Countdown 2 Ticket Scout'),
    (60182, 'Countdown 2 Ticket Plus Scout'),
    (60183, 'Countdown 2 Ticket VIP Scout'),
    (61301, 'Countdown 3 Ticket Scout'),
    (61302, 'Countdown 3 Ticket Plus Scout'),
    (61303, 'Countdown 3 Ticket VIP Scout')
)
insert into saomd.banners (id, name, cost, active, registered_live_draw_enabled, rules_note)
select 'reconstructed-item-scout-' || item_id, name, 0, false, false,
    'Reserved for the reconstructed item Scout endpoint and its own scheduled window.'
from rules
on conflict (id) do nothing;
