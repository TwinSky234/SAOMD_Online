DO $$ BEGIN IF to_regclass('public.banners') IS NOT NULL THEN ALTER TABLE public.banners ENABLE ROW LEVEL SECURITY; REVOKE ALL ON public.banners FROM PUBLIC,anon,authenticated; END IF; END $$;
