alter table saomd.notices
  drop constraint notices_category_check,
  add constraint notices_category_check
    check (category in ('news', 'event', 'maintenance', 'update', 'bug'));
