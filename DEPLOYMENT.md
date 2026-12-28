# Publicatie — Zomer 2027

De repository `youripullens/vakantie` publiceert de site via GitHub Pages vanaf main, de root van de repository. Het custom domain is https://optijonko.nl/ (CNAME). De oude locatie `youripullens.nl/vakantie/` in `youripullens/Kerstlijstje` is alleen een doorverwijzing; bij verdere inhoudswijzigingen is kopiëren naar die repository niet nodig. De oude stem- en beheerlinks behouden hun URL-fragment. Zet Enforce HTTPS aan in GitHub zodra beschikbaar.

## Backend en beveiliging

De site gebruikt het bestaande, privé afgeschermde schema `vakantie_app` in Supabase Dashboard-Winkel. De Edge Function `vakantie-2027-voting` verwerkt uitsluitend vakantiedata via de service-only RPC's `vakantie_vote_api` en `vakantie_rate_limit`. Persoonlijke stemcodes en de beheercode worden alleen als hashes in de database bewaard; geheime sleutels staan niet in Git of frontendcode.

De limiter accepteert per minuut maximaal 60 verzoeken per herkenbare client en 300 totaal. Er worden dagelijks wisselende, met een serversleutel afgeleide clienthashes opgeslagen, geen ruwe IP-adressen, en oude vensters worden bij volgende activiteit na 10 minuten opgeschoond. IP-headers bieden slechts best-effort clientherkenning; de globale limiet staat los daarvan. Dit is applicatieniveau, niet een volledige netwerk-DDoS-beveiliging. De HTML gebruikt een CSP-meta-tag: uitsluitend eigen scripts/CSS, expliciete foto-hosts en een expliciet Supabase-endpoint. GitHub Pages ondersteunt hiermee geen header-only CSP-directieven zoals frame-ancestors.

De SQL-bestanden zijn documentatie van toegepaste migraties; niet opnieuw uitvoeren op productie. Admin kan stemmen sluiten en heropenen. Elke van 7 deelnemers kan 1 volledige rangschikking opslaan en later wijzigen.

Prijzen zijn indicaties uit de handmatige prijscheck van 28 december 2026. De stemming gebruikt drie actieve accommodaties en 3/2/1 punten. Afbeeldingen worden geladen vanaf advertentie- en reisbronnen; links kunnen veranderen.
