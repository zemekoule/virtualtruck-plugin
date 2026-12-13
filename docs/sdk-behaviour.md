# Co hra a SDK posílají (ověřeno ve hře)

Pozorování z dat pluginu v ATS a ETS2. Které kanály a události plugin čte, je v [`SDK.md`](../SDK.md); jak z nich server skládá zakázky, popisuje [telemetry-jobs.md v aplikaci](https://github.com/zemekoule/virtualtruck-app/blob/main/docs/telemetry-jobs.md).

## Zakázky

- **WoT zakázky:** `job.market: "external_contracts"` (s návěsem firmy) nebo `"external_market"` (vlastní návěs). `delivery.time` v konfiguraci je 4294967295, protože termín WoT běží v reálném čase, ne herním.
- **`delivery.time`:**
  - v konfiguraci zakázky = absolutní herní čas termínu (minuty),
  - v `job.delivered` = doba od převzetí do doručení v minutách: u WoT reálných, u ostatních herních (12 z 12 zakázek ATS i ETS2). U pozastavené WoT zakázky včetně doby pozastavení.
- **Zrušení:** `job.cancelled` chodí jen u interních zakázek (s `cancel.penalty`), u WoT ne – zrušení WoT zakázky vypadá v telemetrii stejně jako pozastavení. U autobusů hlásí zrušení `bus_job.cancelled` (SDK 1.17, plugin od 3.1.0, ověřeno na 1 zakázce) s `cancel.penalty`.
- **Pozastavená a obnovená externí zakázka** dostala v pluginu 1.5.0 nový identifikátor; plugin od 1.6.0 přiděluje původní (viz `CHANGELOG.md`).
- **`auto.load.used`:** u zakázek s návěsem firmy (`external_contracts`, `freight_market`, `quick_job`) vždy `true` (návěs se jen připojuje, 7 zakázek ATS i ETS2), u vlastního návěsu (`external_market`, `cargo_market`) znamená přeskočenou nakládku.
- **Pozdní doručení:** žádná událost při překročení termínu, `job.delivered` bez příznaku zpoždění, jen nižší `revenue` než `income` z konfigurace.
- **Po restartu hry** uprostřed zakázky hra po načtení profilu pošle konfiguraci rozjeté zakázky znovu.

## Návěs

- `trailer.connected`: bez návěsu `null`, u vlastního návěsu rovnou `true`, u návěsu firmy `false` od převzetí do připojení. Proč jednou `null` a jindy `false`, nevíme.
- Konfigurace `trailer` chodí už při výběru návěsu v garáži (před připojením) a znovu po naložení (`cargo.accessory.id`).
- Hra neposílá `brand`, jen `brand_id`. `name` je kód typu „A-SNZ-20“, který hra hráči neukazuje, význam neznámý. SPZ odpovídá hře, jen má úvodní mezery.
- Couvaná nakládka: skok herního času 25 min (jinak 35–36 min) a skok opotřebení návěsu (karoserie +0,2 %, podvozek +0,25 %).

## Jízda

- **Tankování ani spánek** nemají gameplay event. Ve stopě je tankování vidět jako nárůst `fuel`, spánek jako skok `game_time` (~600 min).
- **Trajekt** (ověřeno v ETS2): `player.use.ferry` s `pay.amount`; ve stopě jeden skok přes moře, herní čas +631 min, na palubě se odpočívá (`rest_stop` roste), `distance.km` plavbu nezapočítá.
- **Opotřebení** jízdou roste nejvýš ~0,002 % za 5 s (kola). Náraz se projeví skokem (např. kabina +1,2 %, podvozek +1,5 %, náklad +0,12 % během 5 s), pokuta za něj přijít nemusí.
- **Pokuty** (`player.fined`): viděno `red_signal`, `crash`, `avoid_sleeping`, `illegal_border_crossing`. Pokuta `avoid_sleeping` přišla jen při setkání s policií nebo radarem (u ostatních pokut neověřeno); samotné setkání s policií SDK nehlásí. Vážení žádnou událost nemá.
- **Celnice** (ETS2, Kaliningrad): SDK nepošle nic, jen zastavení a `speed_limit` 0. Jestli s ní souvisí pozdější pokuta `illegal_border_crossing`, z dat nevíme.
- **Rychlostní limit:** hodnota 0 i za jízdy, ojediněle −1 m/s. Co 0 znamená ve hře, nevíme.
- **Načtení savu** uprostřed jízdy: hra nepošle znovu konfiguraci ani žádnou událost, jen herní čas, tachometr, palivo a pozice skočí zpátky na stav savu.
- **Města:** `city_name` je z definice (ruská města azbukou, např. `Калининград`), hra ukazuje přeložený `city_name_localized`.
- **Osobní doprava** (`car_job`) je jen v ATS.
- **Neověřeno:** mýto, vlaky.

## Únava a přestávky

- **Únava** (`rest_stop`) se odpočítává 1:1 s herním časem. Chodí i při vypnuté únavě: ve volné jízdě stojí na 719, u rychlé zakázky skočí při převzetí na 840 a zastaví se na 719.
- **Povinná přestávka** (`mandatory_break`) se počítá jen u kamionu (u osobní dopravy celou dobu 840), odpočítává se od přesednutí. Při vypnutých přestávkách chodí celou dobu 840, vypnuté přestávky jsou tedy nejspíš vidět ze stopy.
- **Spánek** vynuluje `rest_stop` i `mandatory_break` na 840. Přestávka kratší než povinné minimum (313 min) nastaví `rest_stop` na 420, `mandatory_break` se nevynuluje a dál klesá.
- **Po vypršení** posílá hra záporné hodnoty (−7 = 7 min přes limit). Hra varuje při 56–58 min a 120 min.
