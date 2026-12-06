-- Build 61105 validates the original Guild Ranking final-stage IDs before submitting a clear.
update saomd.ios_content_packs
set min_client_build=61105
where kind='ranking' and status='published' and enabled and starts_at>statement_timestamp()
  and min_client_build=61104 and original_content_id between 490101 and 491601
  and (original_content_id-490101)%100=0;
