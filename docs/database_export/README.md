# Izvoz relaciona baze podataka

Folder sadrži izvoz šeme i CSV podataka projekta Behemot.exe.

## Sadržaj

- `schema.sql` – kompletna struktura tabela, indeksa, triggera i RLS politika
- `profiles_rows.csv` – izvezena tabela `profiles`
- `positions_rows.csv` – izvezena tabela `positions`
- `follows_rows.csv` – tabela nema trenutno dostupnih redova
- `splits_rows.csv` – tabela nema trenutno dostupnih redova

CSV fajlovi predstavljaju tablične podatke. Za reinstalaciju kompletne baze koristi se `schema.sql`.

## Napomena

Tabela `feedback` nije pronađena na trenutno konfigurisanom Supabase projektu, pa nije moguća njena CSV preuzeta verzija. Ako tabela postoji samo lokalno ili je naknadno dodata, ponovo pokrenuti SQL šemu i izvesti tabelu iz Supabase Table Editor-a.

## Supabase izvoz

Za buduće izvoze iz Supabase Dashboard-a:

1. Otvoriti **Database** → **Tables**.
2. Za svaku tabelu otvoriti pregled podataka i koristiti **Export** → **CSV**.
3. Za strukturu baze otvoriti **SQL Editor** i pokrenuti `schema.sql`.
4. Za puni dump šeme i podataka koristiti **Supabase CLI** ili `pg_dump` sa vezom baze.
