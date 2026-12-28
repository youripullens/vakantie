# Publicatie — Zomer 2027

De hoofdsite youripullens.nl heeft haar custom domain in de repository youripullens/Kerstlijstje. De publicatiekopie staat daarom in `Kerstlijstje/vakantie/` op main. De beoogde URL is https://youripullens.nl/vakantie/. DNS, CNAME en bestaande homepage zijn niet gewijzigd.

Deze repository is de aparte broncode-repository en kan privé blijven. Bij frontendwijzigingen moet de gewijzigde index.html, style.css en app.js ook naar de map vakantie/ in Kerstlijstje worden gekopieerd. Daar draait GitHub Pages automatisch bij elke commit. Er is bewust geen GitHub PAT of extra CI-secret aangemaakt.

De statische site bevat geen publieke Supabase-privésleutels. De Edge Function vakantie-2027-voting in Dashboard-Winkel verwerkt uitsluitend vakantiedata via de service-only RPC vakantie_vote_api. Geheimen (persoonlijke stemcodes en de beheercode) staan niet in Git. De SQL is documentatie; de migratie is reeds toegepast. Admin kan stemmen sluiten en heropenen. Elke van 7 deelnemers kan 1 volledige rangschikking opslaan en later wijzigen.

Prijzen zijn indicaties uit de handmatige prijscheck van 28 december 2026. De stemming gebruikt drie actieve accommodaties en 3/2/1 punten. Afbeeldingen worden geladen vanaf advertentie- en reisbronnen; links kunnen veranderen. Vervang ze desgewenst door eigen/licentiegeschikte foto's.