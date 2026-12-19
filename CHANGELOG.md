# Změny v aplikaci TJ Unie Hlubina

Přehled všech změn od nejnovější po nejstarší. U každé verze je napsáno, co je nové, co se opravilo a co je potřeba udělat v Supabase.

Po každé změně databáze spusťte v **Supabase → SQL Editor** celý soubor `schema.sql` (je bezpečné spouštět ho opakovaně) a v aplikaci obnovte stránku (Ctrl+F5).

---

## 19. 12. 2026 (zdravotní prohlášení rodičů online)

- Rodič v aplikaci **podepíše čestné prohlášení o zdravotní způsobilosti dítěte**: přečte text, zaškrtne souhlas s prohlášením a výslovný souhlas se zpracováním zdravotních údajů, napíše celé jméno a podepíše se prstem nebo myší. Volitelně vyplní alergie a pravidelně užívané léky (alergie se zapíšou do údajů hráče, léky se připíšou ke zdravotním omezením).
- Dokud prohlášení chybí (nebo když do 30 dnů vyprší), vidí rodič na **Přehledu** upozornění s tlačítkem **Podepsat**. Karta „🩺 Zdravotní prohlášení“ je i na záložce **Hráč** a **Dokumenty & platby** – tam si ho rodič zobrazí jako PDF nebo souhlas odvolá.
- Prohlášení **platí 1 rok**, pak ho rodič podepíše znovu. Uloží se jméno, čas, účet rodiče, dítě, verze textu, podpis, IP adresa a prohlížeč.
- **Trenér kategorie, šéftrenér a vedení** vidí u hráče stav (podepsáno – platí do, brzy vyprší, vypršelo, odvoláno, chybí), alergie a léky z prohlášení a tlačítko **📄 PDF prohlášení**. V seznamu hráčů je počet podepsaných a u hráče bez platného prohlášení červené „bez zdrav. prohlášení“. Trenéři dostanou upozornění, když rodič podepíše nebo souhlas odvolá. Ostatní rodiče nevidí nic.
- Znění prohlášení je v databázi (tabulka `health_decl_text`, verze `2026-12`). **Před ostrým použitím ho prosím nechte přečíst právníka nebo vedení klubu.** Nové znění = nový řádek s novou verzí; už podepsaná prohlášení si drží svou verzi.

**V Supabase:** spustit `schema.sql` (nové tabulky `health_decl_text`, `health_declarations` a funkce `sign_health_declaration`, `revoke_health_declaration`). Do té doby se funkce v aplikaci neukazuje.

---

## 19. 12. 2026 (náhled i u starších videí)

- Video, které nemá náhled od odesílatele (poslané starší verzí aplikace, nebo jeho prohlížeč obrázek vyrobit neuměl), dostane náhled i s délkou **přímo v zařízení, které chat zobrazuje**. Stáhne se jen začátek videa a obrázek se uloží do paměti zařízení, takže se to dělá jen jednou.

**V Supabase:** nic.

---

## 19. 12. 2026 (náhled videí v chatu)

- Video poslané do chatu (chat kategorie, chat trenérů i soukromé zprávy) se ukáže **jako na WhatsAppu**: obrázek z videa s tlačítkem **▶**, délkou a velikostí (např. „🎬 0:37 · 8,2 MB“). Klepnutím se video přehraje přes celou obrazovku, tlačítko **⬇ Uložit** ho stáhne do telefonu.
- Náhled vyrobí telefon odesílatele při výběru videa (je vidět už nad polem pro zprávu) a uloží ho vedle videa. Ostatním se stáhne jen malý obrázek, samotné video až po klepnutí.
- Starší videa a videa, ze kterých prohlížeč náhled vyrobit neumí (např. některá MOV z iPhonu v Chromu), mají tmavou dlaždici s ▶ – přehrát jdou stejně.
- Zpráva jen s videem má v upozornění text „🎬 Video“.

**V Supabase:** spustit `schema.sql` (příloha smí mít délku videa `d` a úklid souborů nemaže náhledy videí). Do té doby se video pošle s náhledem, jen bez délky.

---

## 15. 12. 2026 (uzávěrka omluv a čas omluvy)

- Rodič může u **tréninku** potvrdit účast nebo dítě omluvit **nejpozději 30 minut před začátkem**. Pod tlačítky je napsáno „Potvrdit nebo omluvit lze do 16:30“, po uzávěrce se tlačítka zamknou a objeví se „🔒 Potvrzení a omluvy jsou uzavřené“. Hlídá to i databáze, takže to nejde obejít. Trenér může docházku měnit dál.
- Trenér u každé odpovědi rodiče vidí, **kdy přišla** (např. „✖ Omluven – Nemoc · po 15.12. 14:32“).
- Zápasy uzávěrku nemají (tam platí nominace a sraz).

**V Supabase:** spustit `schema.sql` (nový sloupec `attendance.responded_at`, funkce `response_deadline`, upravený trigger `attendance_guard`).

---

## 11. 12. 2026 (týdny i dozadu)

- Přepínač týdnů **‹ ›** v Přehledu (rodič), Trénincích a Zápasech (trenér) jde teď posunout i **až o 4 týdny dozadu** (Minulý týden, Před 2 týdny …), dopředu dál až o 4 týdny. Hodí se třeba na doplnění docházky nebo kontrolu, co se hrálo.
- Návrat na aktuální týden zůstává pod tlačítkem **↩ Zpět na tento týden**.
- Do minulých týdnů se zpětně nedoplňují tréninky z rozvrhu hřišť, ukáže se jen to, co v aplikaci opravdu bylo.

**V Supabase:** nic.

---

## 11. 12. 2026 (ankety v chatu)

- V chatu kategorie i v chatu trenérů jde vytvořit **anketu**: tlačítko **📊** vedle pole pro zprávu otevře formulář (otázka, 2 až 10 možností, volitelně „Jde vybrat víc možností“). Ostatní dostanou upozornění jako na novou zprávu.
- V anketě se hlasuje klepnutím na možnost, dalším klepnutím na tutéž možnost se hlas zruší (u jedné odpovědi klepnutí na jinou možnost hlas přesune). U každé možnosti je počet hlasů a pruh, klepnutím na počet se ukáže, **kdo hlasoval**.
- Anketu může **ukončit** její autor, trenér kategorie a správce. Po ukončení už hlasovat nejde, výsledky zůstanou vidět.
- Šéftrenér mládeže může v chatu anketu vytvořit a hlasovat (stejně jako psát zprávy), cizí ankety neukončuje.

**V Supabase:** spusťte celý `schema.sql` (nový sloupec `chat_messages.poll`, tabulka `chat_poll_votes`, funkce `chat_poll_vote` a `chat_poll_close`).

---

## 11. 12. 2026 (FAČR ID u hráčů)

- **Nové:** u každého hráče se ukazuje jeho **FAČR ID** (registrační číslo z is.fotbal.cz), nebo červeně **„Neregistrován“**, když ID není vyplněné. Vidí ho trenér v seznamu hráčů i v kartě hráče a rodič v profilu dítěte.
- Trenér kategorie (a vedení) ID doplní v kartě hráče → Základní údaje → **FAČR ID** (jen číslice, ukládá se automaticky). U pole je odkaz na vyhledávání členů na is.fotbal.cz.
- **Import hráčů z Excelu** má nový nepovinný sloupec **FAČR ID**. Hráčům, kteří už v aplikaci jsou, se ID jen doplní – takže stačí nahrát klubovou tabulku se jmény a ID a vyplní se všem najednou.
- Výkaz do Excelu má sloupec FAČR ID.

**V Supabase:** spusťte celý `schema.sql` (nový sloupec `players.facr_id`). Dokud ho nespustíte, aplikace FAČR ID neukazuje a nic se nerozbije.

---

## 11. 12. 2026 (chat: kdo reagoval)

- Klepnutím na reakce pod zprávou (👍 3, 👎 1) se otevře okno **Kdo reagoval**: seznam lidí a u každého, jakou reakcí reagoval. Nahoře jsou záložky **Vše / 👍 / 👎** s počty, vaše reakce je první a jde ji tam klepnutím odebrat.
- Přidat nebo změnit reakci jde dál přes malé **+** u času zprávy.

**V Supabase:** nic.

---

## 16. 11. 2026 (bezpečnost: přílohy v chatu)

- **Opraveno:** přes upravenou přílohu zprávy (rozměry fotky, velikost souboru) šlo do chatu vložit kód, který by se spustil ostatním, kteří chat otevřou. Aplikace teď rozměry a velikost bere jen jako čísla a databáze přílohu s neplatnými údaji (jiné klíče, ne-čísla, nepovolený typ souboru) odmítne.

**V Supabase:** spusťte celý `schema.sql` (nová kontrola příloh v `msg_att_check`).

---

## 16. 11. 2026 (záložka Trenéři i pro správce)

- Správce má také záložku **🧢 Trenéři** (hned za Docházkou): docházka trenérů za zvolený měsíc, přepínání měsíců šipkami, filtr kategorie a výkaz do Excelu.

**V Supabase:** nic.

---

## 16. 11. 2026 (fotky a soubory v chatu)

- Do chatu kategorie, chatu trenérů i soukromých zpráv jde přidat **fotku nebo soubor**: tlačítko **📎** vedle pole pro zprávu (na telefonu nabídne fotoaparát, galerii i soubory). Před odesláním je vidět náhled, křížkem jde příloha zrušit; text ke zprávě je nepovinný.
- Fotka se před odesláním **zmenší** (delší strana max. 1600 px, JPEG), takže zabere zhruba 200–400 kB a šetří data v telefonu. Zmenšením zmizí i údaje o poloze uložené ve fotce.
- Ve zprávě se fotka ukáže jako náhled, klepnutím se otevře přes celou obrazovku (tlačítko Uložit). Soubor je odkaz: PDF, video a text se otevřou v prohlížeči, Word/Excel apod. se stáhnou pod původním názvem.
- Povolené jsou fotky, PDF, Word, Excel, PowerPoint, OpenOffice, text/CSV, ZIP, video MP4/MOV a zvuk, nejvýš **10 MB** na soubor.
- Přílohy leží v soukromém úložišti Supabase **chat**. Vidí je jen ten, kdo vidí daný chat (rodiče a trenéři kategorie, v chatu trenérů jen trenéři, u soukromé zprávy jen odesílatel a příjemce). Nahrát jde jen do chatu, kam smí uživatel psát; hlídá to databáze.
- Když automatické mazání chatu smaže staré zprávy, aplikace Správce po přihlášení smaže z úložiště i jejich přílohy.

**V Supabase:** spustit celý `schema.sql` v SQL Editoru (přidá sloupec pro přílohy, úložiště **chat** a jeho pravidla přístupu). Nic dalšího se ručně nastavovat nemusí.

---

## 16. 11. 2026 (upozornění pro šéftrenéra mládeže)

- Šéftrenér mládeže si v **Nastavení → Upozornění z kategorií** vybere kategorie (např. jen U9 a U11) a co z nich chce dostávat: nové tréninky a zápasy, zrušení a změnu času, výsledky zápasů a turnajů, omluvenky hráčů a zprávu, že trenér nepřijde. Vše je ve výchozím stavu vypnuté.
- Nové akce, zrušení, změny a výsledky hlásí databáze sama, i když trenér rodiče neupozornil. Tréninky vzniklé z rozvrhu hřišť se nehlásí, jen ručně přidané.
- Klepnutí na upozornění přepne aplikaci na jeho kategorii.

**V Supabase:** spustit celý `schema.sql` v SQL Editoru.

---

## 16. 11. 2026 (role Šéftrenér mládeže)

- Nová role **Šéftrenér mládeže**. Vidí všechno jako trenér kategorie (tréninky, zápasy, docházku, hráče, rodiče, poznámky, rozvrh hřišť, chat), ale **nic neupravuje**: tlačítka pro přidání, zrušení či smazání tréninku a zápasu, docházku, nominace, výsledky a úpravy hráčů nevidí a pole má zamčená. Zápis mu zakazuje i databáze (RLS), nejen aplikace.
- Kategorii přepíná v hlavičce stejně jako Správce.
- Nová záložka **🧢 Trenéři**: docházka všech trenérů za zvolený měsíc (účast v %, počet tréninků, zápasy, hodiny, data absencí), šipkami ‹ › se přepíná na jiné měsíce, filtr podle kategorie a výkaz do Excelu.
- Smí psát do chatů kategorií a soukromé zprávy trenérům, vedení i rodičům.
- Účet zakládá Vedení nebo Správce v záložce **Uživatelé** (role „Šéftrenér mládeže“, bez kategorie).

**V Supabase:** spustit celý `schema.sql` v SQL Editoru a znovu nasadit Edge Function **admin-users** (nový kód z `admin-users-edge-function.ts`).

---

## 16. 11. 2026 (reakce jako na WhatsAppu)

- Pod zprávou už nejsou pořád vidět oba palce. Vpravo dole vedle času je jen malé **+**. Po klepnutí se ukáže nabídka **👍 👎**, klepnutím na palec se reakce uloží a nabídka zavře.
- Na zprávě se ukazují jen reakce, které někdo dal, s počtem (např. 👍 3). Klepnutím na ni přidáte nebo zrušíte svoji stejnou reakci.
- Klepnutí kamkoli jinam nabídku zavře.

**V Supabase:** nic.

---

## 16. 11. 2026 (reakce v chatu)

- Pod každou zprávou v **💬 Chatu** kategorie (i v chatu trenérů) jsou tlačítka **👍** a **👎** s počtem reakcí. Počty vidí všichni v chatu.
- Každý může mít u zprávy jen jednu reakci: druhým klikem na stejný palec ji zruší, klikem na druhý palec ji změní. Vaše reakce je zvýrazněná.
- Po najetí myší (na telefonu podržením) se ukáže, kdo reagoval.
- Reakce se ostatním objeví hned (bez obnovení stránky). Se smazáním zprávy se smažou i reakce.
- Při klepnutí na reakci u starší zprávy už chat neodskočí dolů.

**V Supabase:** spusťte v SQL Editoru celý `schema.sql` (přidá tabulku `chat_reactions` s pravidly přístupu). Dokud to neuděláte, reakce se nedají uložit.

---

## 16. 11. 2026 (záložka Hráči)

- Záložka **Soupiska** se jmenuje **Hráči**.
- Seznam hráčů je přehlednější: menší karty, na počítači jsou 2–3 hráči vedle sebe, na telefonu zůstává jeden pod druhým.
- **Řazení**: abeceda (podle příjmení), docházka (nejlepší nahoře), ročník (nejstarší nahoře), číslo dresu. Opakovaný klik obrátí pořadí.
- **Filtr**: podle ročníku a podle docházky (zelená / žlutá / červená pásma).

**V Supabase:** nic.

---

## 16. 11. 2026 (přepínání týdnů)

- V **📅 Přehledu** (rodič) a v **⚽ Trénincích** a **🏆 Zápasech** (trenér) je pod nadpisem lišta **‹ Tento týden 16. 11. – 22. 11. ›**. Šipkou › se přejde na příští týden a dál (až 4 týdny dopředu), šipkou ‹ zpět. Tlačítko **↩ Zpět na tento týden** vrátí aktuální týden.
- Výchozí zůstává aktuální týden Po–Ne, nový týden se sám přepne v pondělí.
- Tréninky z rozvrhu hřišť se pro budoucí týden vytvoří, jakmile ho někdo otevře. Trenér v budoucím týdnu může trénink zrušit nebo přidat zápas či trénink ručně.
- Karta „nejbližší akce s odpočtem“ se ukazuje jen u aktuálního týdne. Po přechodu na jinou záložku (Chat, Hráč…) se aplikace vrátí na aktuální týden.

**V Supabase:** nic.

---

## 8. 11. 2026 (mezera pod tlačítkem zpět)

- Tlačítko **← Zápasy** (a další tlačítka zpět jako ← Tréninky, ← Zpět na zápas) už není nalepené na kartu pod ním, je pod ním malá mezera.
- Žádná změna v Supabase.

## 8. 11. 2026 (úprava utkání turnaje)

- V okně turnaje má každé zapsané utkání tlačítka **✏ Upravit** a **🗑 Smazat**. Trenér může opravit soupeře, skóre, doma/venku i střelce – i po ukončení turnaje.
- Hráčům se góly v profilu přepočítají: při úpravě se přičte/odečte jen rozdíl, při smazání utkání se jeho góly odečtou.
- U každého utkání je vidět, kdo dal góly (trenér i rodiče), a pod utkáními souhrn „Střelci celkem“.
- Formulář nového utkání se otevírá přímo v kartě turnaje.

**V Supabase:** nic.

---

## 7. 11. 2026 (týden až od pondělí)

- Týdenní přehled ukazuje **aktuální týden (Po–Ne) až do neděle**. Nový týden se přepne až v pondělí, takže o víkendu rodiče i trenéři vidí sobotní a nedělní akce (např. turnaj).

**V Supabase:** nic.

---

## 3. 11. 2026 (počasí u akcí)

- **🌤 Počasí** se u tréninků a akcí v hale už nezobrazuje.
- U **zápasů a turnajů** může trenér počasí zapnout nebo vypnout – při přidání zápasu i v detailu zápasu (přepínač „Zobrazit počasí“). Výchozí je zapnuto.

**V Supabase:** spusťte v SQL Editoru:
`alter table public.events add column if not exists weather boolean not null default true; notify pgrst, 'reload schema';`

---

## 3. 11. 2026 (co s sebou jako poznámka)

- **🎒 S sebou** se rodičům u akce ukazuje jen jako poznámka od trenéra. Odškrtávání „sbaleno“ je pryč.

**V Supabase:** nic.

---

## 3. 11. 2026 (sraz na prvním místě, správce mezi trenéry)

- U zápasu je teď hlavní **čas srazu** (velkým tučným písmem) a výkop je vedle menším písmem: v seznamu zápasů, v detailu zápasu, v kalendáři rodičů a na kartě „Dnes“ (tam běží i odpočet do srazu).
- **Správce** se ostatním uživatelům neukazuje mezi trenéry (ani v „Přijdou trenéři“, ani u akcí, které založil). Svou účast vidí jen on sám.

**V Supabase:** spusťte znovu celý `schema.sql` (upraví, kdo vidí účast trenérů, a u akcí založených správcem smaže jméno „Správce“ z pole trenér).

---

## 3. 11. 2026 (sraz a výsledek zápasu)

Zápas má čas srazu a po zápase se ukončí: trenér potvrdí docházku nominovaných a okno zápasu se změní na výsledek.

**Potřeba udělat v Supabase:** spustit celý `schema.sql` (přidá u zápasů sloupce `meet_place`, `finished` a `lineup`). Dokud se nespustí, nepůjde přidat zápas ani ho ukončit.

- **Sraz:** u nového zápasu trenér napíše čas výkopu a klepne, kolik minut předem je sraz (30 / 45 / 60 / 90 min). Čas srazu se doplní sám, jde ho přepsat ručně a lze přidat místo srazu (např. u šaten). V detailu zápasu je tlačítko **✏ Změnit výkop a sraz**; při změně výkopu se sraz přepočítá. Rodiče vidí sraz v kalendáři i na kartě nejbližší akce.
- **🏁 Ukončit zápas** (nahrazuje tlačítko „Výsledek“): mřížka fotek jen s nominovanými hráči (bez nominace celá kategorie), klepnutím Přítomen → Omluven → Neomluven jako u tréninku. Předvyplněno je „Přítomen“, u omluvených „Omluven“. Jde přidat i hráče mimo nominaci. Pak skóre (tlačítka − / +), doma/venku a střelci (jen z přítomných).
- Po uložení se okno zápasu změní na **výsledek**: skóre s označením Výhra / Remíza / Prohra, střelci, kdo hrál, kdo chyběl (vidí jen trenér) a trenéři. Trenér může výsledek i docházku opravit tlačítkem **✏ Upravit výsledek nebo docházku**; hráčům se přičte jen rozdíl.
- Rodič místo tlačítek „Zúčastní se / Omluvit se“ uvidí u odehraného zápasu výsledek a jestli dítě hrálo a kolik dalo gólů. Klepnutím se otevře celé okno výsledku.
- Odehraný zápas se přičte hráčům, kteří byli přítomni (dřív všem nominovaným). U turnaje se odehraný zápas přičte jednou při ukončení turnaje, ne za každé utkání.
- Docházka ze zápasů se ukládá zvlášť a **do procent docházky na tréninky se nepočítá**.

---

## 3. 11. 2026 (čas tréninku od–do, plánovač do 20:00)

Trenér u tréninku zadává čas **od – do** a plánovač hřiště pokrývá **15:00–20:00**.

- **Tréninky → + Přidat trénink ručně**: místo jednoho políčka „Čas“ jsou dvě, **Od** a **Do**.
- V detailu tréninku je nový řádek **🕒 Čas** (od – do) s tlačítkem **Uložit**, takže trenér může upravit i trénink, který vznikl z rozvrhu hřiště.
- Rodiče, trenéři i karta „Dnes“ vidí čas jako např. „16:00–17:30“. Stejně tak upozornění rodičům.
- Tréninky vytvořené z rozvrhu hřiště dostanou konec podle rezervace (i ty, které už existují).
- Plánovač hřiště má časovou osu 15:00–20:00, takže jde rezervovat např. U9 do 19:30.
- Odběr kalendáře (Edge Function `calendar`) bere konec tréninku, když je zadaný (jinak dál 90 minut).

**V Supabase:** spusťte znovu celý `schema.sql` (přidá sloupec `events.time_end` a upraví funkci `sync_plan_events`). Dokud se to nespustí, aplikace funguje dál, jen se konec tréninku neuloží. Edge Function `calendar` můžete znovu nasadit ze souboru `calendar-edge-function.ts` (nepovinné).

---

## 27. 10. 2026 (účet pro dalšího rodiče)

Trenér může rodiči z karty hráče rovnou založit účet v aplikaci. Databáze ani Edge Function se nemění.

- V Soupisce → karta hráče → **Kontakty na rodiče** je u každého rodiče (i nově přidaného přes „+ Další rodič“) tlačítko **🔑 Vytvořit účet pro rodiče**. Použije se vyplněné jméno, e-mail a telefon, trenér zadá počáteční heslo a účet se hned propojí s dítětem. Rodič si heslo po prvním přihlášení změní.
- Pokud už rodič s tímto e-mailem účet má, ukáže se **✔ Rodič má účet v aplikaci**, případně tlačítko **🔗 Propojit účet s dítětem**.
- Tuto možnost vidí jen trenér (u hráčů své kategorie). Rodiče ji nemají, vedení a správce zakládají účty dál v záložce Uživatelé.
- Počáteční heslo si pamatuje jen prohlížeč trenéra, v kódu aplikace není (repozitář je veřejný).

---

## 22. 10. 2026 (rychlejší docházka s fotkami)

Docházka jako mřížka fotek se už nezasekává. Databáze se nemění.

- Klepnutí na fotku přepne jen tu jednu dlaždici a počet přítomných. Dřív se po každém klepnutí celá stránka překreslila třikrát (klepnutí, uložení a odpověď serveru).
- Už načtené fotky se při překreslení a návratu na stránku znovu nedekódují a telefon je dekóduje mimo hlavní vlákno.
- Když se ze serveru vrátí jen vlastní změna docházky, stránka se znovu nepřekresluje.
- Plynulé posouvání (hlavně mřížky fotek): pozadí se zářemi je pevná vrstva místo `background-attachment:fixed` a karty, hlavička a spodní lišta už nepoužívají rozmazání pozadí (`backdrop-filter`). Vzhled zůstává stejný, telefon ale při posouvání nemusí každý snímek znovu kreslit celou obrazovku.

---

## 22. 10. 2026 (nový vzhled)

Nový vzhled v barvách klubu (červená a modrá z loga). Všechny dosavadní funkce zůstaly, mění se jen podoba a přibylo pár pomůcek. Databáze se nemění.

- **Barvy klubu a logo** všude: hlavní tlačítka a aktivní záložky v červeno-modrém přechodu, tmavá spodní lišta.
- **Sportovní písmo** nadpisů a čísel (Barlow Condensed), text v písmu Inter. Bez internetu se použije písmo telefonu.
- **Ikony místo emoji**: jednotné čárové ikony vypadají na všech telefonech stejně. Emoji v chatu zůstávají.
- **Obrazovka „Dnes“**: nahoře v Přehledu (rodič) a v Trénincích (trenér) nejbližší akce s odpočtem a tlačítky Přijdu / Omluvit / Navigovat, u trenéra Otevřít docházku / zápas.
- **Barvy akcí**: trénink zelený, zápas modrý, zrušená akce červená a přeškrtnutá.
- **Docházka jako mřížka fotek**: klepnutím na fotku se přepíná Přítomen → Omluven → Neomluven. Původní podrobný seznam je o jedno tlačítko vedle (telefon si volbu pamatuje).
- **Grafy**: docházka po měsících v profilu hráče, forma týmu (V/R/P) v odehraných zápasech, nedoplatky podle příspěvků u plateb, průměrná docházka kategorií v přehledu docházky.
- **Obrázek výsledku pro sítě**: u odehraného zápasu tlačítko 🖼, vytvoří čtvercový obrázek pro Facebook / Instagram (v telefonu rovnou Sdílet).
- **Světlý režim** podle telefonu, nebo ručně v **Nastavení → Vzhled**; tam je i **větší písmo a tlačítka**.
- **Úvodní obrazovka s logem**, šedé obrysy obsahu při načítání, prázdné stavy s radou, co dál, velká fajfka po uložení.
- **Počítač**: menu záložek vlevo, obsah vpravo.
- **Ikona na ploše iPhonu**: logo s průhledným pozadím (`icon-ios.png`).

---

## 22. 10. 2026 (úprava)

- Odstraněna **diskuse k akci** a tlačítko **📤 Sdílet**.
- **📍 Místo akce:** trenér v detailu tréninku i zápasu vybere místo a uloží ho; **🧭 Navigovat** je jen u zápasů a turnajů (jen Google Mapy, bez Mapy.com).
- **📍 Místa pro navigaci** v Nastavení: trenér upraví adresu míst nebo přidá nové (mazat může jen vedení).
- Databáze se nemění (stará tabulka diskusí zůstává, aplikace ji jen nepoužívá).

---

## 22. 10. 2026

### Rodiče
- **Kontakty a zdraví dítěte** upraví rodič sám v záložce **Hráč** (✏️ Upravit). Trenéři kategorie dostanou upozornění.
- **Spolujízda:** u zápasu je vidět, kdo nabízí místa a kdo hledá odvoz, a rodiči jde rovnou napsat soukromou zprávu.
- **📈 Vývoj** v profilu dítěte: docházka po měsících, zápasy, góly a poznámky, které trenér zpřístupnil.
- U akce: **🧭 Navigovat** (Google Mapy / Mapy.com), **počasí** na domácích hřištích (0–3 dny dopředu), **🎒 co s sebou** s odškrtáváním, **📤 Sdílet** do WhatsAppu a **💬 diskuse k akci**.

### Trenéři
- **Docházka bez internetu:** značky se uloží v telefonu a odešlou se samy, až bude signál. Tlačítko **✔ Všichni ostatní přítomni**.
- **📋 Plán tréninku** u každého tréninku + šablony plánů kategorie.
- **🏅 Turnaje:** zápas lze označit jako turnaj, zapsat víc utkání, souhrn, střelce a konečné umístění.
- **📋 Souhrn hodinu před tréninkem** (přijde do zvonku/telefonu): kolik přijde, kdo je omluven a proč, kdo neodpověděl.
- **🙋 Zástup:** trenér vybere kolegu, ten dostane upozornění, uvidí akci a plán a zapíše docházku (sekce „Zastupuji“ v Trénincích).
- **🧾 Měsíční výkaz** (Nastavení): tréninky, zápasy, hodiny, export do Excelu; vedení vidí všechny trenéry.
- **Deník:** hledání, filtr štítků, poznámka „👪 vidí rodič“, **⏰ připomínka** (ráno přijde upozornění) a splnění.
- **⚡ Rychlé zprávy** pod polem chatu a soukromých zpráv (upravují se v Nastavení).
- Nová místa (hřiště soupeřů) jdou přidat přímo ve formuláři zápasu („➕ Nové místo…“).

### Všichni
- **🌙 Noční klid** (Nastavení, výchozí zapnuto 22:00–7:00): upozornění do telefonu v noci nepípnou, ráno přijde jeden souhrn. Zvonek v aplikaci funguje pořád.
- **Offline režim:** bez internetu se aplikace otevře s posledními uloženými daty (jen při „Zůstat přihlášený“, po odhlášení se smažou).
- **Zástupci ikony** aplikace v telefonu (dlouhé podržení ikony): Tréninky, Přehled, Chat.

### Vedení / Správa
- **📍 Místa a adresy** pro navigaci, **📈 využití bezplatného tarifu**, **🐞 chyby v aplikaci** (zapisují se samy), **🛡 ochrana přihlášení** (viz README).
- **Automatická týdenní záloha** databáze a **udržení projektu v chodu** přes GitHub Actions (záloha potřebuje jednou nastavit 2 tajné údaje – viz README, sekce Zálohy).

### Technické
- Aplikace je rozdělená na `index.html`, `css/app.css` a `js/*.js` (snazší úpravy, telefony si stahují jen změněné soubory).
- Databáze: pravidla přístupu rychlejší (přihlášený uživatel se zjišťuje jednou za dotaz, čtení a zápis mají oddělená pravidla), indexy pro cizí klíče.

**Supabase:** nové tabulky, funkce a pravidelné úlohy jsou nasazené. Poslední krok (nahrazení starých pravidel zápisu a noční souhrn upozornění) se dokončí spuštěním celého `schema.sql`.

---

## 21. 10. 2026 (večer 4)

### Automatické mazání chatu
- Zprávy v **chatu kategorie** a v **chatu trenérů** se po nastavené době samy smažou (výchozí 30 dní).
- Trenér si délku nastaví v **⚙ Nastavení → 🗑 Mazání chatu** (7 dní až 1 rok, nebo Nemazat). Platí pro celou kategorii, smí ji měnit jen trenér kategorie nebo vedení (kontroluje databáze).
- Mazání běží každou noc v Supabase (pg_cron, bezplatný tarif). Starší zprávy aplikace skryje hned.
- Soukromé zprávy a zprávy od klubu se nemažou.

**Supabase:** už je nasazeno (při dalším spuštění `schema.sql` se nic nezdvojí).

### Nastavení: jedno upozornění místo dvou
- Karta **Upozornění** v Nastavení měla dva nadpisy („Upozornění“ a „Upozornění v telefonu“) a navíc zaškrtávátko „Upozornění zapnutá“, které dělalo totéž co tlačítko. Teď je jedna karta **🔔 Upozornění v telefonu**: tlačítko Zapnout/Vypnout a pod ním výběr, co má chodit.
- Kdo měl dřív „Upozornění zapnutá“ vypnuté, má po zapnutí tlačítka nebo změně kteréhokoli výběru upozornění zase povolená.

**Supabase:** nic.

### Docházka trenérů: nepotvrzené tréninky se počítají
- Trenérovi se do celkového počtu tréninků dosud započítaly jen ty, u kterých klikl „Zúčastním se“ / „Nemohu“. Když účast nepotvrdil (např. Kamil Machálek u tréninku 19. 10.), trénink mu v součtu chyběl.
- Nově se trenérovi započítá každý proběhlý trénink jeho kategorie, na kterém byla zapsaná docházka hráčů. Nepotvrzená účast se ukáže jako absence; trenér ji opraví kliknutím na „Zúčastním se“ u tréninku.

**Supabase:** nic.

## 21. 10. 2026 (večer 3)

### Správce mění fotky uživatelům
- Ve **Správě uživatelů → Upravit** má **správce** u každého účtu nahrání, úpravu (posun, zvětšení, otočení) a odebrání fotky. U každého uživatele v seznamu je teď i fotka (64 px, dobře vidět i na mobilu), tlačítka Upravit / Smazat jsou pod jménem.
- Vedení fotky jiným měnit nemůže, kontroluje to i databáze.

**Supabase:** nová funkce `admin_set_user_photo` (už je nasazená, pro jistotu ji obsahuje i `schema.sql`).

---

## 21. 10. 2026 (večer 2)

### Docházka hráče: omluven / neomluven
- V **kartě hráče** (trenér i rodič) je sekce **🗓 Docházka na tréninky**: počet **Přítomen / Omluven / Neomluven** ze všech zaznamenaných akcí a seznam absencí tohoto týdne. Dřív se součty počítaly jen z aktuálního týdne, a tak se často ukazovaly nuly.
- **Omluven** zahrnuje i starší historii: co není přítomen a není označený jako neomluvený, se počítá jako omluvené (např. 17 tréninků, 12 přítomen → 5 omluvených).
- Stálá absence hráče se **doplní i do už vytvořených tréninků** od dneška dál (dřív se předvyplňovalo jen u nově přidaných). Minulé tréninky se nemění.

**Supabase:** spustit `schema.sql` (doplnění je v něm, opakované spuštění nic nepokazí).

---

## 21. 10. 2026 (noc)

### Fotky v soukromém úložišti a záloha
**Změněno**
- **Fotky hráčů i trenérů jsou v soukromém úložišti Supabase**, v tabulkách je jen cesta. Obrázek se stáhne jednou, uloží se do paměti zařízení a při dalším spuštění se už nestahuje. Aplikace se tak rychleji načítá a výrazně se šetří měsíční limit přenesených dat.
- **Přístup k fotkám hlídá databáze:** fotku hráče vidí jen jeho rodič, trenér kategorie a vedení; fotku trenéra rodiče dětí z jeho kategorie. Nahrát ji smí trenér kategorie / vedení (hráč), každý sám sobě (profil).
- **Dřívější fotky se samy převedou** do úložiště po přihlášení trenéra, vedení a každého uživatele pro jeho vlastní fotku. Nic se nemusí dělat ručně.
- Po odhlášení se fotky smažou z paměti zařízení (sdílené telefony).

**Záloha (Správa)**
- Excel obsahuje i nominace, poznámky, docházku trenérů, omluvy na delší dobu, stálou absenci, zprávy klubu, chat a nastavení.
- Nové tlačítko **🖼 Stáhnout fotky (ZIP)**: fotky hráčů ve složkách podle kategorie a fotky trenérů zvlášť.
- Aplikace ukazuje, **kdy se naposledy stahovala záloha**, a po týdnu upozorní.

**Supabase:** spustit celý `schema.sql` (vytvoří úložiště `photos` a pravidla přístupu). Dokud se nespustí, fotky se ukládají po starém a nic se nerozbije. Pak Ctrl+F5.

---

## 21. 10. 2026 (večer)

### Fotka trenérů a vedení
- Trenér (i vedení a správce) si v **👤 Můj profil** nahraje vlastní fotku, stejně jako u hráčů ji může posunout, zvětšit a otočit.
- V **Kontaktu na trenéry** (Přehled rodiče) je u jména trenéra malá fotka, bez fotky iniciály.

**Supabase:** spustit celý `schema.sql` (nový sloupec `profiles.photo`, funkce `set_my_photo`, rozšířená `team_coaches`). Pak Ctrl+F5.

### Úprava fotky hráče
- Po výběru fotky se otevře okno **Upravit fotku**: fotku lze **posouvat** (tažením), **zvětšit / zmenšit** (posuvník, kolečko myši, dva prsty) a **otočit**. Kruh ukazuje, co zůstane vidět. Teprve po „Uložit“ se fotka uloží.
- U stávající fotky je nové tlačítko **✂ Upravit** (otevře ji znovu k úpravě).

**Supabase:** nic nového. Stačí obnovit stránku (Ctrl+F5).

### Upozornění rodičům jen na výběr trenéra
**Změněno**
- **Automatická upozornění rodičům jsou vypnutá.** Rodiče už nedostanou zprávu sami od sebe po přidání, zrušení ani úpravě akce, ani po vytvoření rozvrhu.
- Při přidání tréninku nebo zápasu je políčko **„Upozornit rodiče“** (výchozí stav je vypnuto).
- U každé akce je tlačítko **🔔 Upozornit rodiče**, kterým to trenér pošle kdykoli později.
- Při **zrušení nebo smazání** akce se trenér zeptá, jestli rodiče upozornit.
- U zadání výsledku zápasu je políčko, jestli rodiče upozornit.
- Beze změny zůstává upozornění po potvrzení nominace, připomínky plateb, zprávy klubu a chat.
- **Omluva na delší dobu je v kartě hráče** (rodič: záložka „Hráč“), už ne na Přehledu.
- Zmizel prázdný červený pruh pod tlačítkem omluvy.

**Supabase:** nic nového. Stačí obnovit stránku (Ctrl+F5).

## 21. 10. 2026

### Omluva na delší dobu a kalendář v telefonu
**Nové**
- **Omluva na delší dobu (od–do).** Rodič ji zadá na Přehledu, trenér v detailu hráče. Všechny tréninky a zápasy hráče v období se automaticky omluví (u tréninků „Omluven“, u zápasů odpověď „nemůže“) i s důvodem. Platí i pro akce, které trenér přidá později. Zrušením omluvy se vrátí jen to, co vzniklo automaticky.
- **Kalendář v telefonu** (Nastavení → Kalendář v telefonu). Odkaz do Apple/Google/jiného kalendáře, tréninky a zápasy se tam samy aktualizují. Odkaz je tajný a jde ho vyměnit.

**Supabase:** spustit `schema.sql`; nová edge funkce `calendar` (soubor `calendar-edge-function.ts`, bez „Verify JWT“).

### Zákaz přibližování na mobilu
- Aplikace se na telefonu nedá přiblížit (nastavení stránky, dvojklep, gesto dvou prstů na iPhonu); pole pro psaní mají písmo aspoň 16 px, aby je iPhone nepřibližoval.

### Nominace zápasu a automatická omluva z tréninku
**Nové**
- Trenér nominaci **potvrdí a uzavře**. Hráče pak nelze měnit, dokud ji znovu neotevře. Rodiče nominovaných dostanou upozornění. Uzavření hlídá i databáze.
- Rodič u zápasu vidí „Nominován(a)“ / „Nenominován(a)“ a až po potvrzení nominace může potvrdit účast.
- Trenér vidí pod zápasem, kdo z nominovaných účast **potvrdil**, kdo se **omluvil** (s důvodem) a kdo **nereagoval**, včetně souhrnu „potvrdilo 5 z 8“.
- U tréninků trenér vidí odpovědi rodičů (souhrn i u každého hráče).
- **Omluva rodiče z tréninku se hráči automaticky zapíše jako „Omluven“** i s důvodem. Vrátí-li rodič odpověď na „přijde“, zruší se. Dřívější omluvy se doplnily zpětně.

**Supabase:** spustit `schema.sql`.

### Zabezpečení
- Přihlášení uživatelé už nemají právo `TRUNCATE`, `REFERENCES` a `TRIGGER` na tabulkách; triggerové funkce nejdou volat přes API; tabulka `events_skip` je pro přihlášené uzavřená; funkce `notif_cat` má pevný `search_path`; nové funkce a tabulky se samy nezpřístupní anonymním.
- Zkontrolováno: ochrana řádků na všech tabulkách, anonymní přístup, oprávnění rolí, edge funkce `admin-users` a `send-push`.
- **Ruční nastavení v Supabase:** vypnout veřejné zakládání účtů (Authentication → Email → „Allow new users to sign up“) a zapnout ochranu proti uniklým heslům (Authentication → Password security).

### Kontakt na trenéry (Přehled rodiče)
- Úplně dole na Přehledu je sekce **Kontakt na trenéry** kategorie dítěte; po rozkliknutí telefon a e-mail. Rodič vidí jen trenéry své kategorie. Telefon si trenér vyplní v Profilu.

**Supabase:** spustit `schema.sql` (funkce `team_coaches`).

---

## 19. 10. 2026

### Import
- **Import docházky:** nová jednoduchá předloha *Jméno hráče / Ročník / Celková účast / Počet tréninků*. Umí i **trenéry** (Post = Trenér, účast se připíše k danému trenérovi) a **zakládá chybějící hráče**.
- Import docházky ve formátu klubové tabulky: absence (0) se ukládá jako **omluvená**.
- **Import hráčů a rodičů je oddělený**, každý má vlastní stahovatelnou předlohu.

### Nastavení a přihlášení
- Nová záložka **⚙ Nastavení**: upozornění do telefonu po kategoriích (chat, soukromé zprávy, zprávy od vedení, tréninky a zápasy, platby), **export statistik do Excelu**, **import docházky** (přesunut od trenérů).
- Přihlášení: **Zůstat přihlášený** a tlačítko pro zobrazení hesla.

### Docházka
- **Stálá absence hráče** (např. každé úterý): u nových tréninků v ten den se předvyplní „Omluven“, trenér ji může opravit.
- Nové barvy docházky: **zelená 70–100 %, žlutá 40–69 %, červená 0–39 %**.
- Oprava: „Moje absence“ trenéra ukazovala „-------“, teď ukazuje procenta, počet a data absencí.

### Zápasy a zprávy
- **Zápas se otevírá jako trénink:** seznam → klepnutí → detail (nominace, výsledek, zrušení, smazání); v kartě je vidět soupeř.
- Oprava: v soukromých zprávách nešlo najít příjemce. Seznam kontaktů má záložní načtení a při chybě aplikace ukáže důvod.

### Správa dat
- Soubor **`reset-data.sql`**: smaže všechna data (hráče, události, docházku, zprávy, platby…), účty, kategorie a nastavení zůstanou.

**Supabase:** spustit `schema.sql` (a podle potřeby `reset-data.sql`).

---

## 17. 10. 2026

### Hřiště a docházka trenérů
- **Hřiště C = Loučka.** Pořadí hřišť: A, B – Umělka, C – Loučka, Hala.
- **Import docházky** z klubové tabulky (Excel) a **docházka trenérů** s kartou „Moje absence“.

### Soukromé zprávy a profil hráče
- **Soukromé zprávy** mezi rodiči, trenéry a vedením s hledáním příjemců.
- Počty účastí u hráčů, mezery v profilu hráče.
- Rodič vidí **profil hráče** (statistiky, absence); Platby jsou pod „Více“.
- U události se zobrazují jen **příjmení trenérů**.

### Mobil
- **Spodní navigační lišta** s nabídkou „Více“ (na počítači zůstává horní lišta).

### Mazání
- Mazání hráčů a úplné mazání tréninků a zápasů (smazaný trénink z rozvrhu se znovu nevytvoří).

### Základ aplikace
- Role **Rodič / Trenér / Vedení / Správce**, správa uživatelů, **import hráčů a rodičů z Excelu**, instalace do telefonu (**PWA**) a **push notifikace**, reset hesla, **souhlas GDPR**, kategorie, **QR platby**, výsledky zápasů, přehled docházky.
- Data a přihlášení běží na **Supabase** (databáze s ochranou řádků, Realtime, edge funkce `admin-users`, `send-push`), aplikace na **GitHub Pages**.
