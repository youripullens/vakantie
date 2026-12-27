create table vakantie_app.settings (
 id boolean primary key default true check(id),
 voting_open boolean not null default true,
 admin_hash text
);
alter table vakantie_app.settings enable row level security;
insert into vakantie_app.settings(id) values(true);
revoke all on schema vakantie_app from public, anon, authenticated;
revoke all on all tables in schema vakantie_app from public, anon, authenticated;
grant usage on schema vakantie_app to service_role;
grant select,insert,update,delete on all tables in schema vakantie_app to service_role;

update vakantie_app.accommodations a set name=d.name,price_eur=d.price,price_note=d.note,description=d.description,booking_url=d.url
from (values
 ('crete-villa-lux','Fantasea Villas — Villa Lux',3433,'Excel: 25 juli, vlucht €363 p.p.','Infinity pool met zeezicht; 4 slaapkamers; huurauto nodig; gratis annuleren tot 14 dagen vooraf.',''),
 ('porto-village-villa-gracinda','Village Villa Gracinda',3214,'Excel: 31 juli, vlucht €302 p.p.','3 slaapkamers, eigen zwembad en speelruimte; eigenaren wonen in tweede woning op het perceel. Toeristenbelasting €15 p.p.','https://www.airbnb.com/rooms/608709589346236067'),
 ('budapest-indoor-pool','Private Villa with Indoor Pool',3410,'Eigen check: €3800 met annuleren; vlucht €252 p.p. (25 juli in Excel).','7 slaapkamers volgens laatste check; verwarmd binnenzwembad, hot tub en wellness; geluidsregels.','https://www.booking.com/hotel/hu/dream-homes-private-villa.html'),
 ('budapest-greentree','Villa GreenTree',1800,'Eigen check: huis €1800; vlucht €195 p.p. (3 augustus in Excel).','3 slaapkamers plus slaapbank; privézwembad, sauna en bubbelbad; strenge geluidsregels vanaf 22:00.','https://villagreentree.hu/de/en/')
) d(slug,name,price,note,description,url) where a.slug=d.slug;

create function public.vakantie_vote_api(p_action text, p_token text default null, p_order text[] default null, p_name text default null)
returns jsonb language plpgsql security invoker set search_path = '' as $$
declare
 h text;
 u uuid;
 n text;
 opened boolean;
 admin_ok boolean;
 total int;
 personal jsonb;
 totals jsonb;
 members jsonb;
begin
 select voting_open, (admin_hash is not null and admin_hash=encode(sha256(convert_to(coalesce(p_token,''),'UTF8')),'hex'))
 into opened,admin_ok from vakantie_app.settings where id=true;
 h:=encode(sha256(convert_to(coalesce(p_token,''),'UTF8')),'hex');
 select id,display_name into u,n from vakantie_app.participants where invite_code_hash=h;
 select count(distinct participant_id) into total from vakantie_app.votes;
 if p_action='progress' then return jsonb_build_object('count',total,'open',opened); end if;
 if p_action in ('admin','close','open') then
   if not coalesce(admin_ok,false) then raise exception 'Ongeldige toegangscode' using errcode='28000'; end if;
   if p_action in ('close','open') then
      update vakantie_app.settings set voting_open=(p_action='open') where id=true returning voting_open into opened;
   end if;
 elsif u is null then raise exception 'Ongeldige stemcode' using errcode='28000';
 elsif p_action='save' then
   select voting_open into opened from vakantie_app.settings where id=true for share;
   if not opened then raise exception 'Stemming gesloten' using errcode='22023'; end if;
   if p_order is null or cardinality(p_order)<>4 or (select count(distinct x) from unnest(p_order) x)<>4 or
       (select count(*) from vakantie_app.accommodations where is_active and slug=any(p_order))<>4 then raise exception 'Kies elke villa precies één keer' using errcode='22023'; end if;
   perform 1 from vakantie_app.participants where id=u for update;
   if p_name is not null and char_length(btrim(p_name)) between 1 and 40 then
      update vakantie_app.participants set display_name=btrim(p_name) where id=u returning display_name into n;
   end if;
   delete from vakantie_app.votes where participant_id=u;
   insert into vakantie_app.votes(participant_id,accommodation_id,rank)
   select u,a.id,o.pos::smallint from unnest(p_order) with ordinality o(slug,pos) join vakantie_app.accommodations a on a.slug=o.slug;
 elsif p_action<>'load' then raise exception 'Onbekende actie' using errcode='22023';
 end if;
 select count(distinct participant_id) into total from vakantie_app.votes;
 select jsonb_agg(a.slug order by v.rank) into personal from vakantie_app.votes v join vakantie_app.accommodations a on a.id=v.accommodation_id where v.participant_id=u;
 if personal is not null or admin_ok or not opened then
 select jsonb_agg(jsonb_build_object('slug',s.slug,'points',s.points,'firsts',s.firsts) order by s.points desc,s.firsts desc,s.slug) into totals
 from (select a.slug,coalesce(sum(5-v.rank),0) points,count(*) filter(where v.rank=1) firsts from vakantie_app.accommodations a left join vakantie_app.votes v on v.accommodation_id=a.id where a.is_active group by a.slug) s;
 end if;
 if admin_ok then select jsonb_agg(jsonb_build_object('name',p.display_name,'voted',exists(select 1 from vakantie_app.votes v where v.participant_id=p.id)) order by p.created_at,p.id) into members from vakantie_app.participants p; end if;
 return jsonb_build_object('name',n,'ranking',personal,'count',total,'open',opened,'results',totals,'members',members,'admin',admin_ok);
end;
$$;
revoke all on function public.vakantie_vote_api(text,text,text[],text) from public,anon,authenticated;
grant execute on function public.vakantie_vote_api(text,text,text[],text) to service_role;
notify pgrst, 'reload schema';