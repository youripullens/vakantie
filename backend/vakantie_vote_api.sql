-- Database migration applied on 2026-12-28. Documentation only; do not re-run on the live database.
-- Original setup is available in Git history. This version updates an existing initialized vakantie_app schema.
begin;
lock table vakantie_app.votes in access exclusive mode;
do $guard$ begin if exists(select 1 from vakantie_app.votes) then raise exception 'Unexpected votes detected; do not remove options until reviewed'; end if; end $guard$;
delete from vakantie_app.accommodations where slug='budapest-greentree';
update vakantie_app.accommodations set price_eur=3097, description='Een mooie, nieuwe villa met prachtig zeezicht, fijn meubilair en volgens de reviews uitstekende service. Chania heeft gezellige bars en restaurants, maar het is geen feestbestemming zoals Lloret. Kreta zelf heeft veel te bieden: stranden, natuur en activiteiten. Twee naburige huurvilla''s in een nieuwe villawijk buiten Chania; in de directe omgeving is nog weinig Een huurauto is nodig om Chania en de rest van Kreta te verkennen', price_note='26–31 juli 2027; huis met gratis annuleren, retourvlucht met carry-on 369 euro p.p.; 26–31 juli zonder gratis annuleren: € 2.795 totaal; 31 juli–5 augustus, 1–6, 2–7 of 3–8 augustus: circa € 3.500 per periode', booking_url='https://www.booking.com/hotel/gr/fantaseavillas.en-gb.html?checkin=2027-07-26&checkout=2027-07-31&group_adults=7&group_children=0&no_rooms=1&selected_currency=EUR&sb_price_type=total' where slug='crete-villa-lux';
update vakantie_app.accommodations set price_eur=3300, description='Een grote groene tuin met privézwembad en allerlei faciliteiten, midden in een mooie natuurlijke omgeving. Porto is een sfeervolle oude stad met veel te doen, en met een taxi zijn we er in ongeveer 15 minuten. Voor wandelingen en andere activiteiten buiten de stad is een huurauto prettig. Op het grote perceel staan twee huizen. De eigenaren wonen in het andere huis, in een hoek van het perceel. Volgens reviews komen ze niet in de gastentuin en zijn alle faciliteiten uitsluitend voor gasten. 3 slaapkamers, 2 badkamers en 4 tweepersoonsbedden Een huurauto is wenselijk voor activiteiten buiten de stad', price_note='31 juli–5 augustus 2027; huis met gratis annuleren, retourvlucht met carry-on 373 euro p.p.; 1–6, 2–7 of 3–8 augustus: circa € 3.300 per periode; Bij latere data zijn de vluchten ongeveer € 100 p.p. duurder', booking_url='https://www.airbnb.com/rooms/608709589346236067?adults=7&check_in=2027-07-31&check_out=2027-08-05' where slug='porto-village-villa-gracinda';
update vakantie_app.accommodations set price_eur=3770, description='Een grote, luxe villa met binnenzwembad. Een buitenzwembad is misschien fijner in de zomer, maar binnen maakt geluid tijdens het zwemmen minder uit. Budapest is een mooie stad met veel activiteiten, betaalbare cafés, restaurants en bars. Het centrum is redelijk dichtbij en er rijden ook nachtbussen. De villa ligt in een woonwijk. Geen feesten en na 23:00 buiten rekening houden met de buren: vooral niet luid praten in de tuin. Volgens de informatie bij de villa kunnen bij geluidsoverlast boetes tot € 500 gelden.', price_note='25–30 juli 2027; huis met gratis annuleren, retourvlucht met carry-on 343 euro p.p.; 4–9 augustus: € 4.970 totaal; Zonder gratis annuleren 10% goedkoper', booking_url='https://www.rentvillabudapest.com/' where slug='budapest-indoor-pool';
alter table vakantie_app.votes drop constraint votes_rank_check;
alter table vakantie_app.votes add constraint votes_rank_check check (rank between 1 and 3);
CREATE OR REPLACE FUNCTION public.vakantie_vote_api(p_action text, p_token text DEFAULT NULL::text, p_order text[] DEFAULT NULL::text[], p_name text DEFAULT NULL::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SET search_path TO ''
AS $function$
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
   if p_order is null or cardinality(p_order)<>3 or (select count(distinct x) from unnest(p_order) x)<>3 or
       (select count(*) from vakantie_app.accommodations where is_active and slug=any(p_order))<>3 then raise exception 'Kies elke villa precies één keer' using errcode='22023'; end if;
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
 from (select a.slug,coalesce(sum(4-v.rank),0) points,count(*) filter(where v.rank=1) firsts from vakantie_app.accommodations a left join vakantie_app.votes v on v.accommodation_id=a.id where a.is_active group by a.slug) s;
 end if;
 if admin_ok then select jsonb_agg(jsonb_build_object('name',p.display_name,'voted',exists(select 1 from vakantie_app.votes v where v.participant_id=p.id)) order by p.created_at,p.id) into members from vakantie_app.participants p; end if;
 return jsonb_build_object('name',n,'ranking',personal,'count',total,'open',opened,'results',totals,'members',members,'admin',admin_ok);
end;
$function$;
commit;
