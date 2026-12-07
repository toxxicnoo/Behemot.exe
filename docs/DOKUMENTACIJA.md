# Behemot.exe – Dokumentacija softverskog rešenja

## 1. Ime rešenja i tim

**Naziv aplikacije:** Behemot.exe  
**Naziv projekta:** RunTrack — Beogradski maraton  
**Naziv repozitorijuma:** Behemot.exe  
**Naziv tima:** Behemot

**Doprinosioci evidentirani u Git repozitorijumu:**
- Ljuba Bašić
- Marko Ostojić

**GitHub repozitorijum:** https://github.com/toxxicnoo/Behemot.exe.git

## 2. Opis rešenja

Behemot.exe je mobilna aplikacija za praćenje Beogradskog maratona. Rešenje razlikuje dva tipa korisnika:

- **Trkači** mogu da prate svoju stazu, pređenu distancu, tempo, proteklo vreme i prolazna vremena.
- **Navijači** mogu da dodaju trkače po BIB broju, prate ih na mapi i vide trenutno stanje njihove trke.

Aplikacija prikazuje staze za 10 km, polumaraton i maraton. Ruta se učitava iz GPX datoteka ili iz ugrađene geografske aproksimacije, uz označene okrepne stanice i fan zone. Odabrana staza, pozicija trkača i podaci o vremenu prikazuju se u jedinstvenom mobilnom interfejsu.

Sistem radi u režimu sa Supabase backendom kada su konfigurirani URL i javni ključ. Kada backend nije dostupan ili kredencijali nisu postavljeni, aplikacija nudi demo režim koji omogućava korišćenje glavnih ekrana bez mrežne autentifikacije i baze.

## 3. Funkcionalnosti softverskog rešenja

### 3.1 Registracija i prijava korisnika

Korisnik se registruje ili prijavljuje putem e-mail adrese i lozinke. Prilikom registracije bira ulogu:

- trkač,
- navijač.

Trkač može da unese startni broj BIB i stazu koju preuzima. Navijač može da unese ili izabere BIB trkača kojeg želi da prati.

Forme sadrže validaciju obaveznih polja, format e-mail adrese i minimalnu dužinu lozinke. Prijavljeni profil čuva ime/nadimak, ulogu i relevantne BIB podatke. Nakon prijave aplikacija prikazuje odgovarajući ekran za trkača ili navijača.

### 3.2 Praćenje staze trkača

Trkaču se prikazuju:

- odabrana disciplina i ukupna dužina staze,
- pređena distanca,
- trenutni tempo,
- proteklo vreme,
- mapa trase,
- prolazna vremena,
- prognoza vremena za Beograd,
- opcije za deljenje i SOS signal.

Trkač može da promeni stazu između 10 km, polumaratona i maratona. Pozicija na stazi prikazuje napredak u odnosu na ukupnu dužinu rute. Demo režim koristi simulator pozicije, dok mrežni režim može slati ažuriranu poziciju u Supabase.

### 3.3 Praćenje trkača po BIB-u

Navijač može da:

- doda trkača unosom startnog broja,
- ukloni trkača iz liste praćenja,
- vidi pređenu distancu i tempo,
- prati napredak trkača na procentualnoj skali,
- odabere trkača i prikaže ga na zajedničkoj mapi,
- pošalje poruku podrške za odabrani BIB,
- primi ažuriranje pozicija u režimu uživo.

Pozicije starije od dva minuta označavaju se kao nedostupne. To sprečava prikaz zastarelih podataka kao trenutnog stanja.

### 3.4 Mapa, GPX staze i fan zone

Mapa prikazuje:

- stvarnu geografsku rutu iz GPX datoteke,
- ugrađenu aproksimaciju ako GPX ne može da se učita,
- start i cilj,
- okrepne stanice,
- fan zone,
- trenutnu poziciju trkača.

Aplikacija podržava sledeće staze:

| Staza | Dužina |
|---|---:|
| 10 km | 10 km |
| Polumaraton | 21,1 km |
| Maraton | 42,2 km |

Izbor staze osvežava mapu, ukupnu distancu i položaj relevantnih okrepnih stanica i fan zona.

### 3.5 Vremenska prognoza

Aplikacija koristi Open-Meteo geokodiranje i vremenski API za prikaz trenutnih vremenskih uslova u Beogradu.

Prikazuje se:

- temperatura,
- osećajna temperatura,
- vremenski uslov,
- brzina vetra,
- lokacija.

Ako API ne odgovori u roku od 10 sekundi ili vrati grešku, aplikacija prikazuje odgovarajuću poruku umesto lažnih vremenskih podataka.

### 3.6 Prolazna vremena

Rešenje čuva prolazna vremena trkača prema pređenoj kilometraži i ukupnom proteklom vremenu. Iz tih podataka računa se tempo po kilometru, na primer:

`4:48 /km`

Podaci o prolaznim vremenima mogu da se učitaju iz Supabase baze i sačuvaju za prijavljenog trkača.

### 3.7 Povratne informacije

Autentifikovani korisnik može da pošalje povratnu informaciju sa izabranom kategorijom i tekstualnom porukom. Sistem čuva korisnički identifikator, kategoriju i poruku u Supabase bazi.

## 4. GitHub repozitorijum

**Link:** https://github.com/toxxicnoo/Behemot.exe.git

Repozitorijum sadrži Flutter aplikaciju, Next.js pomoćni web sloj, dokumentaciju baze podataka i testove.

## 5. Tehnologije korišćene

### Mobilna aplikacija

- Flutter SDK
- Dart
- Material Design
- Google Fonts
- flutter_map
- latlong2
- HTTP paket

### Backend i baza podataka

- Supabase Auth
- Supabase PostgreSQL
- Supabase Realtime
- Row Level Security

### Spoljašnji servisi

- Open-Meteo API za vremensku prognozu i geokodiranje
- OpenStreetMap sloj preko flutter_map komponente

### Pomoćni web sloj

- Next.js 16
- React 19
- TypeScript
- Tailwind CSS
- shadcn/base UI komponente
- pnpm

### GPX i geografski podaci

- GPX fajlovi za staze od 10 km, polumaratona i maratona
- Geografske tačke staze i izračunavanje položaja po pređenoj dužini
- Ažuriranje i prikaz tačaka starta, cilja, okrepa i fan zona

## 6. Arhitektura rešenja

### 6.1 Funkcionalni slojevi

| Sloj | Odgovornost |
|---|---|
| Prezentacija | Flutter ekrani, navigacija, forme i mape |
| Modeli | BIB profil, staza, pozicija, prolazna vremena i vremenski podaci |
| Servisi | Autentifikacija, pristup bazi, realtime i vremenski API |
| Repozitorijum | CRUD operacije nad Supabase tabelama |
| Perzistencija | Supabase PostgreSQL i lokalni demo režim |

### 6.2 Organizacija projekta

| Putanja | Sadržaj |
|---|---|
| `/flutter_auth/lib/` | Glavna Flutter aplikacija |
| `/flutter_auth/lib/screens/` | Ekrani prijave, trkača i navijača |
| `/flutter_auth/lib/models/` | Modeli staze i GPX podataka |
| `/flutter_auth/lib/services/` | Supabase, vreme i poslovni servisi |
| `/flutter_auth/lib/widgets/` | Navigacija, mape i zajedničke komponente |
| `/flutter_auth/assets/gpx/` | Zvanične ili testne GPX rute |
| `/flutter_auth/supabase/schema.sql` | Šema baze i sigurnosne politike |
| `/flutter_auth/test/` | Widget i servisni testovi |
| `/app/` i `/components/` | Next.js deo repozitorijuma |

## 7. Struktura podataka

Glavni Supabase entiteti su:

- `profiles` – korisnički profil, uloga, BIB i odabrana disciplina,
- `positions` – aktuelna pozicija trkača,
- `follows` – veza navijača i praćenog BIB-a,
- `splits` – prolazna vremena trkača,
- `feedback` – povratne informacije korisnika.

Tabele imaju RLS pravila prema ulozi i identitetu prijavljenog korisnika. Trkač može da upisuje svoje pozicije i prolazna vremena, navijač čita javne pozicije i upravlja sopstvenom listom praćenja.

## 8. Testiranje i kvalitet

Postojeći testovi pokrivaju:

- tok registracije i prijave,
- razliku između trkača i navijača,
- validaciju autentifikacije,
- promenu staze i rad sa mapom,
- BIB praćenje,
- parsiranje GPX podataka,
- Open-Meteo odgovor i obradu grešaka,
- demo režim bez mreže.

Preporučeno je pokretati Flutter testove pre svake objave i proveriti:

- demo režim bez Supabase kredencijala,
- prijavu i registraciju sa pravim Supabase nalogom,
- realtime ažuriranje pozicije,
- RLS politike za sve tabele,
- responsive prikaz na različitim veličinama ekrana,
- učitavanje GPX ruta i greške nad nepovezanom mrežom.

## 9. Zaključak i dalji razvoj

Behemot.exe predstavlja mobilnu platformu za praćenje trke, trkača i navijača u okviru Beogradskog maratona. Kombinacijom Flutter interfejsa, geografskih ruta, Supabase-a i vremenskog API-ja rešenje omogućava i aktivno praćenje trke i ulogu publikatora koji prati nekoliko trkača.

Preporučeni sledeći koraci:

- povezivanje pravog GPS-a umesto simuliranog kretanja,
- slanje stvarnog SOS signala i lokacije hitnim službama,
- prikaz i sinhronizacija pozicije više trkača u jednoj sesiji,
- proširenje push obaveštenja,
- dodavanje administrativnog pregleda povratnih informacija,
- proširenje automatizovanih testova i CI procesa,
- objava Android, iOS i web verzije uz jasne build konfiguracije.
