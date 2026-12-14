<!-- AGENTS-GENERATED-START -->

# VirtualTruck Plugin

Plugin pro macOS zaznamenává jízdy v Euro Truck Simulator 2 a American Truck
Simulator. Volitelně je odesílá do [VirtualTruck App](https://github.com/zemekoule/virtualtruck-app).
K práci na pluginu stačí tento repozitář. Při změně dat popiš také potřebnou
kontrolu API, uložené historie a zobrazení na webu.

## Vstupní body a vývoj

- [README](README.md) popisuje sestavení, nastavení a instalaci pro uživatele.
  **Plugin do hry nikdy neinstaluj ani ho z ní neodstraňuj.** Instalaci řeší
  uživatel. Nespouštěj `make install` ani `make uninstall`.
- Z kořene repozitáře spusť pro překlad mimo hru `make`. [Makefile](Makefile)
  vyžaduje Xcode Command Line Tools, `clang++`, C++17 a systémový libcurl.
  Výsledkem je `virtualtruck.so` pro x86_64, na Apple Silicon hra běží
  přes Rosettu. Zkompilovanou knihovnu nezařazuj do commitu.
- Vlastní implementace je v [virtualtruck.cpp](virtualtruck.cpp).
  Zachovej styl okolních callbacků, typy SCS a oddělení zápisu od síťového vlákna.
  `scs_sdk_1_17/` obsahuje cizí SDK s [vlastní licencí](scs_sdk_1_17/sdk_license.txt).
  Negeneruj tam instrukce. Rozliš verzi balíku SDK 1.17 a verzi telemetrického
  API `SCS_TELEMETRY_VERSION_1_01`, kterou přijímá `scs_telemetry_init`.
- Před přidáním dat porovnej [přehled SDK](SDK.md), příslušnou hlavičku
  v `scs_sdk_1_17/include/common/` a skutečnou registraci. [Pozorování](docs/sdk-behaviour.md)
  popisují chování hry, [changelog](CHANGELOG.md) hranice kompatibility.

## Rozdíly her

| Oblast | ETS2 | ATS |
| --- | --- | --- |
| `common.game_id` | `eut2` | `ats` |
| Společné druhy | nákladní zakázky a WoT | nákladní zakázky a WoT |
| Doložené zvláštnosti | `bus_job`, linky a zájezdy | `car_job`, osobní doprava |
| Zobrazení v aplikaci | km, km/h, l, € | míle, mph, US gal, $ |

- Ukládej jednotky SDK pro obě hry beze změny. Zejména rychlost v m/s,
  palivo v litrech a tachometr v km. Převody pro uživatele provádí aplikace.
  `wall` je reálný čas v sekundách. `game_time` je v herních minutách
  a před prvním údajem může být null. Neodvozuj den v týdnu ani pásmo z odhadu.
- Hru přebírej při inicializaci. Zachovej dělení `data/{game_id}/` pro soubory
  i rozjeté zakázky a stejnou hru v URL. Samotné ID zakázky hru neurčuje.
  Stav je oddělen podle hry, samostatné dělení podle profilu není doloženo.
- Dostupnost zvláštních kanálů ověř pro příslušnou hru. Společný callback
  neznamená, že obě hry posílají stejné konfigurace nebo události.
  Nevyplňuj chybějící údaje domněnkami.

## Od SDK k řádkům JSONL

| Změna | Co zkontrolovat ve `virtualtruck.cpp` |
| --- | --- |
| Inicializace a ukončení | `scs_telemetry_init`, `scs_telemetry_shutdown`, `unload` |
| Hodnoty kanálů | `truck_state_t`, `DAMAGE_CHANNELS`, registrace a `telemetry_store_*` |
| Formát JSON | `append_json_value`, `attributes_json`, `write_line` |
| Sestavení stopy | `telemetry_pause`, `telemetry_frame_end` |
| Identita | `job_states`, `JOB_IDENTITY_EXCLUDED`, `start_job`, `end_job` |
| Události | `telemetry_configuration`, `telemetry_gameplay_event` |
| Síť a obnova | `http_request`, `find_last_line`, `upload_file`, `upload_loop` |

`telemetry_frame_end` zapisuje body do `trace.jsonl` jen mimo pauzu a při
dostupné poloze. První bod může zapsat hned, protože `last_trace` začíná
na nule. U dalších bodů musí být rozdíl časů podle `time(NULL)` alespoň
pět sekund. Čte polohu x/y/z, rychlost, limit, palivo,
průměrnou spotřebu, tachometr, odpočinek, povinnou přestávku, připojení návěsu,
poškození nákladu a opotřebení vozu a prvního návěsu. Nezaměňuj null, nulu
a zápornou hodnotu. Neúspěšná registrace událostí přeruší start, úspěch
jednotlivých registrací kanálů současný kód nekontroluje.

`events.jsonl` obsahuje start s verzí, konfigurace a gameplay události.
U vozu a návěsů se zapisují vybrané atributy. Indexy atributů zůstanou
v názvech, například `source_stop.id[0]`. Zachovej korektní escapování,
zápis neplatných čísel jako null a dokončení každého řádku znakem nového řádku.

- `job` a `car_job` uzavírá `.delivered` nebo `.cancelled`. Autobus uzavírá
  `bus_job.completed` nebo od verze 3.1.0 také `bus_job.cancelled`.
  Před odstraněním stavu připoj k události příslušnou konfiguraci a ID.
  Zpracuj i další gameplay události včetně pokut a dopravy. Dostupnost
  mýta a vlaku ve hře je v pozorováních dosud neověřená.
- `job.state`, `car_job.state` a `bus_job.state` uchovávají otevřené identity.
  Při obnovení zachovej ID. Nové ID vychází z reálného času v sekundách.
  Ověř opakovanou konfiguraci, restart, pozastavení WoT a možné shody ID.
  Z identity vynechávej `cargo.loaded`, `bus.stages.current` a skutečné
  časy odjezdu a příjezdu, které se během zakázky mění.
- Rozliš termín v konfiguraci a `delivery.time` při ukončení.
  Podle pozorování jde u běžné nákladní zakázky o herní trvání, u WoT
  o reálné minuty, u auta o absolutní herní čas a u autobusu o dobu mezi
  skutečným odjezdem a příjezdem. WoT zrušení nemusí poslat událost.
- Výsledná `passenger.satisfaction` je atribut dokončené autobusové zakázky.
  SDK 1.17 nabízí i `bus_job.average_satisfaction`, verze 3.1.0 jej neodebírá.
  Hodnocení kurýra ATS pochází ze savu. Nepřidávej jej odhadem do telemetrie.

## Odesílání a výpadky

Od 3.0.0 jsou data v uživatelském Application Support pod `virtualtruck/`.
Bez konfigurace se pouze zapisuje lokálně. Do repozitáře ani výstupů
nevkládej skutečný `config`, přístupové údaje, logy nebo záznamy jízd.
Do 1.9.0 se plugin jmenoval `drivelog`. Při změně umístění chraň návaznost
řádků i rozjetých zakázek. Nepřesouvej uživatelská data bez pokynu.

1. Síť drž mimo callbacky hry. Vlákno s libcurl po cyklu čeká přibližně
   deset sekund. GET na `/api/ingest/{game}/{file}` vrací `last_seq`.
   `file` je `events` nebo `trace` bez přípony. Používej token pro ingest.
2. POST nese `seq` prvního řádku od jedničky a `lines` s nejvýše 1 000
   dokončenými řádky. Po obnovení se poslední známý řádek může odeslat znovu.
   Server očekává shodný překryv. Historii souborů neupravuj ani nezkracuj.
3. Nejdříve události, potom stopa do hranice velikosti zjištěné před odesláním.
   Když se přenos událostí zastaví, zablokuje i odesílání stopy.
   Při nedostupnosti a 5xx ponech data ve frontě. V `upload.log` hledej
   první ze série chyb, obnovení přenosu, jeho zastavení i opakované
   odesílání po 409 s nižším stavem serveru.
4. Při 409 s nižším stavem serveru se může odesílání vrátit zpět. Jiné
   odmítnutí nebo kratší lokální soubor zastaví přenos souboru do dalšího
   startu. Neobcházej konflikt vymazáním dat.
5. Při ukončení zastav a připoj vlákno, uvolni síťové prostředky a uzavři
   soubory. Nelze spoléhat na odeslání poslední dávky před ukončením hry.

## Ověření a verze

- Vlastní automatický testovací cíl v Makefile není. Po změně kódu ověř
  překlad a podle dostupného prostředí syntetické řádky pro obě hry, chybějící
  hodnoty, pozdní příchod stopy, opakování, 409, výpadek a ukončení.
  Na straně aplikace zkontroluj `IngestTest`, `JobComputationTest`, typy
  webu a čtení staré historie. Neprovedené herní testy výslovně uveď.
- U povolené kontroly jízdy porovnej `game.log.txt` odpovídající hry
  (verze, stav odesílání, `virtualtruck`, `sdk` a chyby z doby jízdy)
  s průběhem přenosu. Ověření v jedné hře nezobecňuj na druhou.
- Každá změna pluginu vyžaduje zvýšit `VIRTUALTRUCK_VERSION` a doplnit
  `CHANGELOG.md`. Nově využitá data SDK přesuň v `SDK.md` do „Používáme“.
  U samotných instrukcí bez změny pluginu ponech verzi podle schváleného rozsahu.

## Postup při změně

- Před významnou změnou navrhni plán. Zjisti, kdo data vytváří a kdo je čte.
  Zachovej kompatibilitu se staršími daty, případné výjimky prober předem.
- U společného kódu ověř ETS2 i ATS. U specializované funkce prověř i to,
  co se stane při použití s druhou hrou. Neodvozuj podporu z názvu souboru.
- Rozliš implementaci, pozorování ve hře a hypotézu. Ověřená pozorování
  zaznamenej s hrou, verzí a rozsahem ověření do příslušné dokumentace.
- Měň jen soubory úkolu. Bez výslovného zadání neupravuj další repozitáře.
  Chybí-li související projekt, uveď, co v něm zbývá zkontrolovat.
- Proveď relevantní kontroly a aktualizuj dotčenou dokumentaci. V závěru
  odděl provedené testy od doporučených a shrň dopady na obě hry i další projekty.

## Git a pull requesty

Tento postup platí i pro změny dokumentace.

1. Před prvním zápisem ověř kořen a stav repozitáře, příslušnost souborů,
   cílovou větev `main` a aktuální vzdálenou revizi. Zachovej cizí změny.
   Vytvoř samostatnou pracovní větev z aktuálního `main` nebo ověř existující
   větev téhož úkolu. Pokud to bezpečně nejde, v tomto repozitáři nezapisuj.
2. Nikdy nezapisuj přímo do cílové větve. Chráněná `main` vyžaduje PR i pro
   správce a při 0 požadovaných schváleních. Neobcházej ani nevypínej ochranu.
   Přímý push do `main`, smazání `main`, force push a přepis historie jsou zakázané.
3. Každý dotčený repozitář má vlastní větev, commity a PR. Po kontrolách
   projdi rozdíl včetně nových souborů a přidej jmenovitě jen schválené cesty.
   Vynech vnořené repozitáře, lokální data a tajné údaje. Ověř identitu autora.
   Commity i název PR piš anglicky podle Conventional Commits.
4. Nejdřív commit, potom samostatně kontrola změn a bezpečnosti. Před každým
   PR použij `/code-review` a `/security-review`, jsou-li dostupné. Jinak proveď
   obě kontroly ručně a uveď omezení. Ověř nálezy a ukaž je s opravami a návrhem PR.
5. Ověř vzdálený repozitář. Push, otevření i aktualizaci PR proveď jen
   s výslovným souhlasem uživatele pro danou akci, repozitář a větev.
   Odešli jen pracovní větev. Pokud už pro úkol existuje PR do `main`,
   aktualizuj ho. Jinak otevři nový PR do `main`. Při neúspěchu
   zachovej práci a popiš přesný stav. Ověř obě větve, seznam souborů a kontroly.
6. Tělo PR piš česky. Shrň účel, změny, provedené i vynechané kontroly,
   dopady na ETS2, ATS a další projekty a případné pořadí souvisejících PR.
   Do veřejných PR nevkládej soukromé odkazy ani interní údaje.
7. Připrav předání pro nezávislý audit před sloučením. Nezapínej automatické
   sloučení. Samotné schválení práce ani nulový počet recenzí neopravňují ke sloučení.
   Teprve na výslovný pokyn ke konkrétnímu PR znovu ověř cíl a kontroly
   a použij výhradně **Squash and merge**. GitHub po sloučení automaticky
   smaže vzdálenou pracovní větev. Lokální větev bez pokynu nemaž.

<!-- AGENTS-GENERATED-END -->
