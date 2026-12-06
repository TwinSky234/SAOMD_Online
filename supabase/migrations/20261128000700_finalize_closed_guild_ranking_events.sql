-- The binding captures the verified guild independently of transient room history.
alter table saomd.guild_ranking_runs drop constraint guild_ranking_runs_session_id_player_id_fkey;

select cron.schedule('award-closed-guild-rankings', '* * * * *', 'select saomd.close_guild_ranking_events()');
