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
  SDK neupravuj. Rozliš verzi balíku SDK 1.17 a verzi telemetrického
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
  Stav se dělí podle hry a typu zakázky. Profily téže hry ho sdílejí.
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

V `telemetry_frame_end` rozliš první bod při dostupné poloze mimo pauzu
od dalších bodů, pro které platí `TRACE_INTERVAL_S`. U kanálů ověř registraci
v `scs_telemetry_init` a rozlišuj null, nulu a zápornou hodnotu.

`events.jsonl` obsahuje start s verzí, konfigurace a gameplay události.
U vozu a návěsů se zapisují vybrané atributy. Indexy atributů zůstanou
v názvech, například `source_stop.id[0]`. Zachovej korektní escapování,
zápis neplatných čísel jako null a dokončení každého řádku znakem nového řádku.

- Při změně identity zachovej ID po obnovení zakázky. Ověř `job_states`,
  `JOB_IDENTITY_EXCLUDED` a návaznost konfigurace na koncovou událost.
- Význam `delivery.time`, zrušení WoT a chování mýta či vlaku ověř
  v [pozorováních ze hry](docs/sdk-behaviour.md). Dostupnost hodnocení
  a spokojenosti ověř podle [SDK](SDK.md) a registrace ve `virtualtruck.cpp`.
  Chybějící údaje do telemetrie nedopočítávej odhadem.

## Odesílání a výpadky

Skutečnou historii JSONL a soubory `*.state` ručně neupravuj, nezkracuj
ani nemaž. Do Gitu ani výstupů nevkládej skutečný `config`, přístupové údaje,
logy nebo záznamy jízd. Při změně umístění chraň návaznost řádků a stav zakázek.

- Síť drž mimo callbacky hry. Používej jen token pro ingest.
  Pro `events` a `trace` ověř v `upload_file`
  pořadí podle hry a souboru. `seq` je číslo prvního řádku dávky v souboru,
  řádky se číslují od 1. Dávka obsahuje nejvýše 1 000 úplných řádků.
- Po GET i po 409 s nižším stavem serveru ověř `find_last_line`.
  Pro `last_seq > 0` začíná další dávka znovu řádkem `last_seq` kvůli
  kontrole shody. Pro nulu začni řádkem 1. Kratší místní soubor nebo
  neřešitelný konflikt zastaví přenos souboru do dalšího startu.
- Zachovej přednost událostí před stopou. Zastavení přenosu událostí
  blokuje i stopu. Při výpadku či 5xx ponech data ve frontě.
  V `upload.log` hledej první chybu, obnovení, opakování i zastavení.
- Při ukončení připoj síťové vlákno a uzavři soubory. Na odeslání poslední
  dávky před ukončením hry nelze spoléhat.

## Ověření a verze

- Překlad ověř pomocí `make`. Pro spouštění mimo hru vždy nastav `HOME`
  na nový prázdný dočasný adresář. Plugin z něj odvozuje cestu k frontě
  i konfiguraci odesílání. Chování ve hře ověřuje uživatel.
  Uveď, které testy neproběhly.
- Při změně formátu uveď, co ověřit v aplikaci pro ETS2 a ATS
  (příjem, výpočet zakázek, web a čtení staré historie).
- U povolené kontroly jízdy porovnej `game.log.txt` odpovídající hry
  (verze, stav odesílání, `virtualtruck`, `sdk` a chyby z doby jízdy)
  s průběhem přenosu. Ověření v jedné hře nezobecňuj na druhou.
- Při změně `virtualtruck.cpp` zvyš `VIRTUALTRUCK_VERSION` a doplň
  `CHANGELOG.md`. Čistě dokumentační změna verzi nemění.
  Nově využitá data SDK přesuň v `SDK.md` do části „Používáme“.

## Git a pull requesty

- Ověř stav a aktuální `main`. Pracuj na samostatné větvi. Do chráněné
  `main` patří změny včetně dokumentace jen přes PR, i pro správce.
  Neobcházej ochranu, nepoužívej force push, nepřepisuj historii a nemaž `main`.
- Commity a název PR piš anglicky podle Conventional Commits, tělo PR česky.
  Zahrň jen soubory úkolu. Chraň místní data a soukromé údaje.
- Push pracovní větve, otevření či aktualizaci PR, sloučení a vytvoření
  značky proveď jen na výslovný pokyn pro danou akci a cíl. Nezapínej
  automatické sloučení. Před sloučením ověř cíl a kontroly konkrétního PR.
  Použij jen **Squash and merge**.
