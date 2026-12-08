# 📋 Production Checklist & Roadmap — Lectio Divina

> Zostávajúce úlohy pre mobil (Flutter) + backend (Next.js). **Hotový stav appky** → [`PROJECT_AUDIT.md`](PROJECT_AUDIT.md).
> Vonku: **v11.3.0+6000013** (Vianoce: Biblia, vydaná 30. 11.) · ďalšia: **11.3.1** · Aktualizované: **30. novembra 2026**
> Podrobná história hotových bodov (návrhy, príčiny chýb, poznámky k vydaniam) je v gite — posledná dlhá verzia súboru: commit `09f5520`.

**Legenda:** `[ ]` = treba urobiť · ⚠️ = blokované / na overenie · ⏸️ = on-hold

---

# ✅ Čo je hotové (júl – november 2026)

Od v11.0 (júl 2026) vyšli verzie **11.1 → 11.2.6**. Pribudli deviatniky, spytovanie svedomia, pobožnosti v jednotnom v2 dizajne (krížové cesty, adorácie, ruženec s „celým audiom“ a meditačnou hudbou), audio cache, Inbox (popup správy, aj admin v appke), push tokeny pre neprihlásených, Novinky 2.0 s jazykovými verziami a hlasovaním, sponzori „Podporili nás“, featured produkty a ručné poradie v e-shope, dobierka a firemné objednávky, rola `editor` (základ), lokalizované DC obrazovky. Notifikácie sú dotiahnuté (11.2.2): deep linky na článok/produkt, jeden formulár pre všetky jazyky, skutočné časové pásmo zariadenia, správny lokálny dátum denného pushu, 3 témy namiesto 7, obrázok v Android pushi. Opravené vážne chyby: HTML značky v lectiu, FCM token po prihlásení (RLS), biometria pri spovedi, čierne ikony líšt v tmavom režime, prázdna/sivá Home, SK lectio s EN audiom. Flutter 3.47.4, targetSdk 36, edge-to-edge overené na Androide 17.

Verzia **11.2.4** sa zamerala na frekvenciu používania: povolenie notifikácií až po prvom lectiu s výberom času, push = prvá veta evanjelia + „Vypočuť“, vlastné meranie retencie (`/admin/retention`), kontextová výzva na podporu, `SupporterService` + bonusy podporovateľov (okno 60/14 dní, offline 7/14 dní), Nahlásiť chybu, zdieľanie appky, rýchle akcie, vykanie v SK. **11.2.5** priniesla „Uložiť si slovo“, automatické ukladanie poznámok, preklad úmyslov, zdieľanie cez `lectio.one/app`, súhrn podpory v profile, meranie času v appke / počúvania / veľkosti písma a Play In-App Update. **11.2.6** = Advent (modlitba + prosba pred Písmom, nové hlasy). Na backende bez vydania appky: lectio pipeline s nezávislou AI kontrolou, Kontrola prekladov, ručné darcovské programy, newsletter s kanálmi a cielením, audit AI modelov.

---

# 🎯 Najbližšie termíny

- [x] **Po vydaní 11.2.6:** overiť `latest_version` (Android aj iOS) a „Čo je nové“ v `/admin/app-update`; adventný push ~28. 11. („Nový liturgický rok, nový hlas“), aby ľudia zmenu hlasu nehlásili ako chybu. **Hotové (Dušan potvrdil 30. 11.).**
- [x] **Advent od 29. 11.** — sledovať retenciu/počúvanie oproti baseline 16.–28. 11. (hlas sa mení len v SK → EN/ES ako porovnanie). **Hotové (Dušan potvrdil 30. 11.).**
- [ ] **Vyhodnotiť merania z 11.2.5** (~začiatok decembra): `audio_start`/`audio_finish` podľa variantu (percento, nie áno/nie), čas v appke na aktívny deň (popredie a počúvanie oddelene), `app_update_prompt`, `text_scale` podľa platformy a retencia v pásmach 1.0 / 1.0–1.3 / >1.3 (SQL, admin UI netreba).
- [ ] **Spoločný rok 2026 so Slovom (príbehy na FB/IG)** 🎁 (Dušan 2. 12., inšpirácia Spotify Wrapped pre podcast: 100 h) — **len spoločné čísla komunity, nič osobné.** ⚠️ **„Milión minút“ NEPLATÍ** (2. 12.): heartbeat v ≤11.2.6 bežal aj po dohraní audia → ~3,3× nadsadený; reálne od 21. 3. do 2. 12. ≈ **4 800–5 900 h, najlepší odhad ~4 900 h (~290 tis. min)** — heartbeat spolu ~19 400 h ÷ zmerané nadsadenie ~4× (27. 11.: heartbeat 162 h, z toho počas hrania 37,6 h, po dohraní 86,1 h, staré verzie 38,6 h; `audio_finish` 41,1 h). Marec–október len prepočet pomerom z novembra; od 10. 11. presne. Do Silvestra +~2 000 h (december ~65–70 h/deň) → **~7 000 h** na príbehy (prepočítať 31. 12.). Nadpis: „Takmer 7 000 hodín s Božím slovom“ / „Viac ako 400 000 minút“ (overiť k 31. 12.) alebo „700 stretnutí so Slovom každý deň“; „Milión minút“ = cieľ 2027 (pri ~65 h/deň ≈ 260 dní). Čísla ťahať z **`audio_finish` → `seconds`** (Umami `event-data/values` vracia max. 100 hodnôt → sčítať po 3-h oknách), nie z heartbeatu. 5–6 príbehov 1080×1920, brand sociálnych sietí (navy `#0A0E1A`, zlatá `#D4A853`, krémová `#E8DCC8`, Playfair Display). Vydať **medzi Vianocami a Novým rokom**. Slidy: (1) minúty/hodiny s Božím slovom; (2) rast (reálne počúvanie november ~42 h/deň → december s Adventom + 11.3 ~65–70 h/deň); (3) najpočúvanejšie lectio roka; (4) **z ktorých krajín** + jazyky SK/EN/ES/FR (Umami); (5) komunita modlitby — „modlil som sa“ a zverejnené prosby (DB); (6) záver „Slovo, ktoré mení život“ + Biblia + `lectio.one/app?z=wrapped`. Postup: skript → návrh slidov (Canva/obrázky) → Dušan schváli.
- [x] **Apple OAuth secret** — rotovaný 7. 12. 2026 (`generate-apple-secret.cjs`), platí do **5. 6. 2027** → ďalšia rotácia do konca mája 2027.

---

# 🧪 Testovacie (staging) prostredie — pred ďalšou veľkou verziou

> **Dôvod (21. 7. 2026):** Creator Studio a moduly s prihláškami (osobné údaje, verejné subdomény tvorcov, e-maily reálnym ľuďom) → v testovacej verzii už **nesmieme používať produkčné dáta**. Dnes dev = prod Supabase.

- [ ] **Samostatná Supabase inštancia (staging)** — schéma cez migrácie, dáta anonymizované/seed.
- [ ] **Web staging** — samostatný Vercel projekt/branch (`staging.lectio.one` + `*.staging.lectio.one`), vlastné env (staging Supabase, B2 prefix, testovacie SMTP), reCAPTCHA test kľúče.
- [ ] **Mobil staging build** — flavor/scheme na staging API + Supabase, bundle id `.staging`, TestFlight/interný track.
- [ ] **Izolácia médií** — staging B2 prefix alebo samostatný bucket.
- [ ] **E-maily** — zachytávač (Mailtrap/Ethereal) alebo whitelist interných adries.
- [ ] **Platby** — Mollie test mód.
- [ ] **Seed dáta** — testovací tvorca `pecko`, ukážkové série/pobožnosti/DC.
- [ ] **Prístup** — basic-auth/allowlist, bez indexovania.

---

# 🗺️ Roadmap

### v11.3 — Vianoce 2026 (darček: Biblia) · ✅ vydaná 30. 11. (App Store + Google Play)

> Pôvodne 11.2.7. Špecifikácia Biblie: [`docs/BIBLE_MODULE.md`](../docs/BIBLE_MODULE.md).

**Biblia (len SK)** 📖 — backend hotový 26. 11. (`e0264e1`), appka napísaná 26. 11. (`lib/bible/`), neotestovaná na zariadení:
- [x] **Otestovať na iPhone aj Pixeli:** (a) záložka Biblia v spodnom menu (len SK), Poznámky sú v „Viac“; EN/ES/FR majú menu ako doteraz; (b) dlaždica v slide na home; (c) prvé otvorenie stiahne SSV (~1,6 MB), potom čítanie aj hľadanie v lietadlovom režime; (d) listovanie naprieč knihami, zapamätaná pozícia, Prológ Sir; (e) veľkosť písma, režimy svetlý/sépia/nočný/podľa appky; (f) prepínač prekladov + porovnanie, SEB/BOT stiahnuť/odstrániť; (g) verš: kopírovať, zdieľať, obrázok (4:5), záložka, „Modliť sa“; (h) lectio → „Otvoriť v Biblii“ (správny preklad, zvýraznený úryvok); kapitola dnešného lectio → banner „K tomuto úryvku je dnešné lectio“; (i) audio: neprihlásený / bez predplatného → darčekový panel, predplatiteľ → hrá, po dohraní pokračuje ďalšou kapitolou; nehrá súčasne s lectio audiom. **iPhone (simulátor) 27. 11.:** a, b, d, h, i ok; opravené: obnova „Pokračovať v čítaní“, offline hláška audia, Vypočuť od verša (`79e9cf9`), hlavičky + písmo appky + výber prekladov na porovnanie (`6fc0f4f`), sépia vypnutá (11.4). **Pixel 9a (release) 28. 11.: ok.**
- [x] **Synchronizácia záložiek cez účet** — tabuľka `bible_bookmarks` s RLS je v DB (26. 11.).
- [x] **Text „Modliť sa s týmto textom“** — 7 krokov (stíšenie, Príď, Duchu Svätý, lectio, meditatio, oratio, contemplatio, actio), citáty zo SSV; schválené 26. 11.
- [x] **Audio fronta** — NZ, Ž, Prís, Kaz, Pies, Múd, Sir hotové (27. 11.; „kniha“ → „kňiha“, Ž/Prís/Kaz pregenerované); zvyšok SZ zaraďuje Dušan podľa kreditov. Hlas Jon `MFZUKuGQUsGJPQjTS4wC` + `eleven_v4`, s časovými značkami veršov (Júd hotový a overený 26. 11.). Ďalej: 2Jn pregenerovať Jonom (je s Petrom), potom NZ. V appke otestovať zvýraznenie čítaného verša a „Vypočuť“ od verša. **Hotové (Dušan potvrdil 30. 11.).**
- [x] **Čo je nové** pri 11.3 + verzia `11.3.0+6000013`, `kCurrentOnboardingVersion = 8` (27. 11.): SK karty Biblia + audio Biblie + oprava prehrávania; EN/ES/FR len oprava prehrávania; Advent pod oddeľovačom „Verzia 11.2.6“. _Dušan: prečítať texty._


- [x] **Oprava: po dohraní audia v lectiu nejde pustiť krok** 🎧 — v kóde 17. 11. (`lib/services/media_player_bus.dart`: iné médium sa pri `toggle` vždy spustí; po dohraní pauza + návrat na začiatok), nepushnuté. _Overiť na iPhone aj Pixeli: (a) celé lectio dohrať → 0:00, ▶; (b) ťuknúť na krok → hrá na prvé ťuknutie; (c) krok dohrať → iný krok hrá; (d) ten istý krok znova → od začiatku; (e) audiokniha pokračuje na ďalšiu kapitolu; (f) výzva po dokončenom lectiu sa stále ukáže._ **iPhone (simulátor) 27. 11. aj Pixel 9a (release) 28. 11. — overené, ok.**
- [x] **Potulky Bibliou — ukážkový deň Abrahám (len SK)** 🐪 — 27.–28. 11.: obsah v DB (`potulky_*`, admin `/admin/potulky`, 27 dní Série 1), API `/api/public/potulky/demo`; appka `lib/potulky/` — karta na home + v projekte, celé na ležato (iPhone Info.plist landscape, zvyšok appky drží portrait v Dart), 10 krokov ako karty, osemsmerovka (dokončí sa po všetkých slovách, bez počítadla pokusov, milosrdný režim), tajná veta v lište (predošlé dni rozmazané), videá Vimeo (neverejné ?h=) na celú obrazovku. Overené na Pixeli 28. 11. _Videá dodá tím → admin._
- [x] **Audio Biblie aj pre jednorazových darcov** (12 mes., backend) + okno „pre všetkých od–do“ v `/admin/bible` (appka 11.3 sa pýta servera aj bez prihlásenia); Umami `bible_audio_gift`, dar z panela `origin=bible_audio`.
- [x] **Lectio audio — varianty hlasov** 🎙️ (Dušan 29. 11.: na dva hlasy prišli 3 sťažnosti, mnohým sa páčia → voľba). **Predvolené = dva hlasy + hudba**, jeden hlas je voľba. Backend: `lectio_sources.*_audio_1v` + `full_long_audio_1v`/`full_short_audio_1v` (`sql/add_lectio_one_voice_audio.sql`, nasadené); editor lectia → sekcia „Jeden hlas (Hlas 1)“ (~+50 % kreditov SK dňa), mixy skladá „Generovať podcast“; podcast (RSS) ostáva vždy muž + žena; „Regenerovať audio“ pregeneruje krok v oboch verziách. Appka: `lib/services/lectio_audio_mode.dart` — dve voľby: hudba `lectio_audio_mode` long/short (ako doteraz) + hlas `lectio_audio_voice` duo/one (nové, len SK, default duo); Nastavenia + karta s voľbou v „Čo je nové“ (len SK); karty krokov aj offline podľa voľby; chýbajúci jednohlas → dva hlasy. **Umami:** `lectio_audio_choice` {voice, music, source: settings/whats_new}; počúvanie v `audio_start`/`audio_finish` variant long / short / long_1v / short_1v (oprava `_variantOf`). EN/ES/FR zatiaľ bez voľby (Dušan 29. 11.: počkať na Umami). _Ostáva: (a) Dušan vygeneruje jednohlas pre Advent/Vianoce + „Generovať podcast“, (b) otestovať na iPhone/Pixeli: „Čo je nové“ (SK voľba, EN bez nej), Nastavenia, 4 kombinácie, deň bez jednohlasu, offline, (c) po vydaní: Umami report — voľba z „Čo je nové“ vs. reálne počúvanie, rozhodnúť pred Pôstom._ **Hotové (Dušan potvrdil 30. 11.).**
- [x] **Audio Biblie po odchode z čítačky** 🎧 (Dušan 29. 11.) — kapitola hrá ďalej, ale lišta zmizla s čítačkou. Kód hotový 29. 11.: pokračovanie ďalšou kapitolou presunuté z čítačky do `lib/bible/bible_audio_queue.dart` (beží aj so zavretou čítačkou / na pozadí; čítačka len posúva stránku za audiom); na home namiesto karty lectia `BibleNowPlayingCard` (kniha + kapitola, ▶/⏸, posuvník, ✕ = zastaviť, ťuk = otvoriť kapitolu). Karta lectia sa vráti po ✕ alebo keď ďalšia kapitola nemá audio. Opravy po teste na iPhone 29. 11.: ikona na zamknutej obrazovke (artwork), karta aj na záložke Biblia, **mŕtva zóna dotykov na home** (blok pod hero posunutý o −84 px bol samostatná položka ListView → horných 84 px karty dostával hero; teraz hero + blok v jednom Column — týkalo sa aj karty lectia), ✕ ruší stav hneď. Dušan: „funguje“. _Overiť: pustiť kapitolu → home → karta Biblie → nechať dohrať → hrá ďalšia kapitola (karta neblikne na lectio); zamknutá obrazovka → ďalšia kapitola; ✕ → lectio; otvorená čítačka na dohranej kapitole sa posunie; posledná kapitola s audiom (napr. koniec Zj) → lectio; spustiť lectio audio počas Biblie → po dohraní lectia sa Biblia nespustí._ **Overené 29. 11. na iPhone aj Pixeli** (aj po ďalších opravách: pauza/play bez náhradnej URL `cached` — rozbíjala prehrávač po prechode kapitoly; „Pokračovať v čítaní“ ide s audiom + pokračovanie od miesta zastavenia; názov na karte sa mení s kapitolou).
- [x] **Audit mobilu 29. 11. — opravy P1 pre 11.3** 🔐 (`docs/AUDIT_MOBILE_2026-12-08.md` v koreni projektu). Kód hotový 29. 11.: **F01** biometria na iOS — zrušené Face ID už neodomkne trezor cez starú kópiu kľúča (stará kópia len po výslovnom `local_auth`); **F02** FLAG_SECURE na Androide ostáva počas celej spovede (brána ho pri odovzdaní nevypne, `ConfessionScreen` si ho zapína sama); **F03 (minimálne)** odpojenie FCM tokenu pri odhlásení presunuté do `FcmService` (SessionHandler zanikal pri každom prihlásení cez AuthScreen); **F17** Xcode Cloud zlyhá bez `DOTENV_BASE64` / bez SUPABASE_URL+ANON_KEY; **F18** doplnené `error_loading`, `news_empty`, `notes`. _Overiť: (a) Android — spoveď po PIN aj po biometrii → screenshot musí byť čierny/zakázaný, aj v prepínači appiek; (b) iOS — zrušiť Face ID v bráne → ostane zamknuté, PIN funguje; (c) prihlásiť cez e-mail → odhlásiť → v DB `user_fcm_tokens` token bez user_id; (d) ďalší Xcode Cloud build prejde (DOTENV_BASE64 je nastavené)._ **Hotové (Dušan potvrdil 30. 11.).**
- [x] **Video v „Čo je nové“** 🎬 (Dušan 29. 11.: „appka je jednoduchá, ale nevedia, čo kliknúť“). Kód hotový 29. 11.: tabuľka `whats_new_videos` (verzia „Čo je nové“ × jazyk → URL, `backend/sql/add_whats_new_videos.sql`), admin `/admin/app-update` → sekcia „Video k Čo je nové“ (backend `ba037a9`); appka: tlačidlo „Pozrieť video o novinkách“ len ak pre jazyk existuje odkaz → otázka so zvukom / bez zvuku → `WhatsNewVideoScreen` cez celú obrazovku (Vimeo bez názvu/autora, `muted=1`); Umami `whats_new_video` {action open/close, sound, seconds}. _Ostáva: (a) Dušan natočí, Dominik efekty, nahrať na Vimeo Pro (Embed → End screen: Empty; ideálne 9:16, 30–60 s, titulky), vložiť odkaz v admine pre verziu 8; (b) otestovať — „Čo je nové“ sa ukáže len pri nižšej uloženej verzii (čistá inštalácia alebo prechod z 11.2.6)._ **Hotové (Dušan potvrdil 30. 11.).**
- [x] **Vianočné obdobie — obsah** (Dušan dokončí Advent). **Hotové (Dušan potvrdil 30. 11.).**
- [x] **Mŕtve FAB menu — zmazané 27. 11.** (`595a5b9`, aj `AuthService.signUp`; analyze čistý) — (0 importov, 784 r.): `widgets/app_floating_menu.dart`, `widgets/speed_dial_fab.dart`, `widgets/lectio_speed_dial_fab.dart`; overiť `flutter analyze`. Pribaliť aj nepoužitú `AuthService.signUp` (`lib/services/auth_service.dart`) — klientsky insert do `users` by kolidoval s triggerom `on_auth_user_created`.
- [x] **Overenie e-mailu pri registrácii** ✉️ — **zapnúť „Confirm email“ v Supabase až keď je 11.3 v oboch obchodoch** (Dušan 27. 11.). Hotové 27. 11.: Brevo SMTP v Supabase (Dušan), web `api/auth/register` → `auth.signUp` + `lang` + duplicity cez `users` (backend `260eb9e`), stránka `/[lang]/auth/confirmed`, web login → preložená správa + resend; appka (`798a77f`) posiela `lang` + `emailRedirectTo`, nepotvrdený e-mail už nehlási „zlé heslo“ a pošle nový odkaz. Šablóna `backend/docs/email-templates/confirm-signup.html` (sk/cz/en/es/fr, bez jazyka sk+en). _Pri zapnutí: (a) vložiť šablónu + predmet do Auth → Templates → Confirm signup, (b) Redirect URLs `https://www.lectio.one/**`, (c) Rate limit e-mailov ~100/h, (d) Save, (e) test: registrácia web SK + appka, prihlásenie pred potvrdením → nový odkaz. Staršie appky (11.2.0–11.2.6) majú dialóg „potvrďte e-mail“, ale pri prihlásení pred potvrdením ukážu „zlé údaje“ a e-mail dostanú sk+en._ **Hotové (Dušan potvrdil 30. 11.).**
- [x] **Uvítací e-mail po registrácii** 👋 — nasadené 27. 11. (backend `00c5ef5`): cron `/api/cron/welcome-email` každých 10 min, 30 min – 3 dni po registrácii, len potvrdený e-mail; jazyk `user_metadata.lang` → `app_devices.lang` → en; šablóna `welcome` v Obchod → E-mailové šablóny (sk/cz/en/es/fr); existujúci používatelia označení (nedostanú). Apple Private Relay: `lectio.one`, `info@`, `noreply@` zaregistrované v Apple Developer (SPF ok). _Po vydaní 11.3 doplniť Bibliu do SK textu._ **Biblia doplnená (30. 11.).**

### v11.3.1

- [ ] **Sépiový režim v celej appke** 📜 — (8. 12., presunuté z 11.4) Nastavenia → Téma: Systémová / Svetlá / **Sépia** / Tmavá (`AppAppearance`, uložené `themeMode=sepia`). `AppTheme.sepia` = svetlá téma na papieri (`#F4ECD8`, karty `#FBF6EA`, text `#433422`), tlačidlá a lišta ostávajú fialové; tokeny `HomeV2.background/card/textDark/textMuted` + `AppColors.isSepia` (ThemeExtension `AppPaper`). Biblia v režime „Podľa appky“ preberá `BiblePalette.sepia`; v čítačke Biblie aj samostatná voľba Sépia (Podľa appky / Svetlý / Sépia / Nočný). Dušan 8. 12.: sépia funguje. Opravený súbeh dvoch načítaní v `ThemeProvider`. Test `test/sepia_theme_test.dart`; simulátor: domovská obrazovka OK. _Overiť: lectio, Biblia, modlitby, nastavenia, dialógy a spodné panely; obrazovky s natvrdo bielymi kartami (onboarding)._
- [x] **Prosby o modlitbu viditeľné aj pre neprihlásených** 🙏 — (30. 11.) `intentions_list_screen` načíta schválené verejné prosby aj bez prihlásenia; „Pridať“ a „Modlil som sa“ ponúknu prihlásenie (`intention_login_message` SK/EN/ES/FR). DB: `20261130_intentions_anon_read.sql` (anon SELECT len `is_public && approved` + ich `intention_prayers`) — **spustené v prod 30. 11.**, kód v appke čaká na build 11.3.1.
- [x] **Čítanosť článkov v appke** 📊 — (30. 11.) Umami dostane pri otvorení článku `/news/{id}` namiesto `/news-detail` (home, zoznam noviniek, notifikácia), takže sa dá porovnať s webom `/sk/news/{id}`. Bez vlastností udalosti (Umami ich účtuje). Spätne sa nedopočíta — staršie dáta sú len súhrnné `/news-detail`. _Po vydaní: v Umami app → Pages hľadať `news/`._
- [x] **Android: ikona notifikácií** 🔔 — (6. 12.) push aj lokálne notifikácie aj prehrávač mali ako malú ikonu farebnú ikonu appky → v lište biely štvorček bez kníhky. Nová jednofarebná `drawable-*/ic_stat_lectio.png` (z `assets/icon/icon_monochrome.png`, 24–96 px, priehľadné pozadie): manifest `default_notification_icon`, `fcm_service`, `local_notifications_service`, `novena_progress_service`, `JustAudioBackground.init(androidNotificationIcon)`, `keep.xml`. Overené Dušanom 8. 12. (iPhone aj Android OK).
- [x] **Zdieľanie ako obrázok s fotkou** 🖼️ — (6. 12.) spoločný `widgets/share_image/share_image_sheet.dart`: 4:5 PNG 1080×1350, fotka z `/admin/creator-gallery` (prepínač „Do appky“ = tag `zdielanie`, endpoint `/api/public/share-backgrounds`, backend nasadený 6. 12.) alebo brandový prechod, biely tučný Playfair, logo `assets/icon/share_logo_w.png` vľavo dole, bez autora fotky (tímové fotky). Použité: verš v Biblii + kroky **prosba** a **actio** (tlačidlo na karte). Fotky v admine označené, **iPhone + simulátor OK (6. 12.)**. Typografia: jednopísmenové slová (a, v, z, k…) neostávajú na konci riadku (nezalomiteľná medzera, test `test/share_image_typography_test.dart`); tlačidlo **„Upraviť text“** — človek si text pred zdieľaním opraví/skráti (+ „Pôvodný text“). Ladenie vzhľadu: **Prekrytie / Text / Citácia** + posuvník (stmavenie 0–100 %, text 70–150 %, citácia 70–180 %; zväčšený text sa nikdy nevyleje — v núdzi sa zmenší); panel sa posúva na malých telefónoch. Testy `test/share_image_edit_test.dart` (úprava textu, ladenie na SE aj 18 Pro). **Vlastná fotka** (7. 12., na žiadosť používateľov): prvá dlaždica „+“ → galéria telefónu (`image_picker`, max 2160×2700), fotka ostáva len v zariadení; iOS text oprávnenia doplnený. Android zdieľanie overené na Pixeli 6. 12. Overené Dušanom 8. 12. (iPhone aj Android OK).
- [x] **Umami heartbeat — vysvetlené, nie chyba 11.3** 🎧📊 — (2. 12.) pokles heartbeat hodín po 30. 11. = **oprava nadsadenia**: do 11.2.6 just_audio po dohraní ostáva `playing=true` → `audio_heartbeat(_2m)` tikal aj po skončení audia, kým sa appka nezavrela/nepauzla (najmä Android). Opravené v 11.3 (`3f1412e`, pauza + návrat na začiatok po dohraní). Overené 2. 12.: iPhone (zamknutý, 13 min) aj Pixel (z karty na home, zamknutý, 13 min) → 6× heartbeat po 2 min + `audio_finish` 759 s / 781 s. Dôsledok: historické heartbeat hodiny ~4× nadsadené (27. 11. celý deň: počas hrania 37,6 h ≈ `audio_finish` 41,1 h, po dohraní 86,1 h — jeden Android tikal 3,5 h po 2-min audiu; počas hrania heartbeat rátal presne, preto to testy so zastavením nezachytili); **na čas počúvania používať `audio_finish.seconds`** (reálne nov. ~42 h/deň, 1.–2. 12. 70/63 h). Ostáva overiť len karty krokov a jeden hlas (nízka priorita).
- [ ] **Falošné otvorenia appky o 8:00 (Android) — DAU aj Umami nadsadené** 📉 — **Plán: [`docs/RETENTION_MERANIE_PLAN.md`](../docs/RETENTION_MERANIE_PLAN.md)** (spoľahlivé `/admin/retention` na ≥90 %, denne počúvali/čítali, testy, test na zariadeniach; falošné otvorenia aj pri vlastných časoch pushu, nielen 8:00) — (3. 12.) ranný push spustí appku na pozadí → `recordOpen` (bootstrap/main, hneď pri štarte) aj Umami `/` sa zapíšu bez toho, aby človek appku otvoril. Dôkaz 2. 12.: `app_daily_active` 759 z 1 736 zariadení zapísaných 08:00–08:01 (753 Android), rovnako každý deň od 20. 11. (650–760/deň); z nich len 14 % má zaznamenané používanie (bežné otvorenia 57 %); Umami 827 relácií „len home, 1 zobrazenie“ presne o 8:00. Skutočné DAU 2. 12. ≈ **1 150–1 200** (nie 1 736); podiel lectia medzi skutočnými používateľmi ≈ 55 % (nie 35 %). **Oprava:** `recordOpen` aj Umami pageview len keď je appka naozaj v popredí (`AppLifecycleState.resumed` / `WidgetsBinding.instance.lifecycleState`), nie pri štarte procesu. Príčina spustenia ešte neistá (podozrenie `audio_service` MediaBrowserService / FCM). **Overiť na Pixeli:** zavrieť appku → testovací push → nedotýkať sa → v Umami nesmie prísť `/` z Pixelu a v `app_daily_active` nový riadok. Po vydaní: v `/admin/retention` doplniť „očistené DAU“ (bez záznamov 08:00–08:01 bez používania) a historické DAU/retenciu brať ako nadsadené (pomery rastu OK, absolútne čísla nie); kontrola cez Play Console. — **(6. 12.) 2a v kóde:** otvorenie len v popredí (`ForegroundGate`), Umami `/` až pri skutočnom otvorení, súčty z pozadia s `open: false` (backend nasadený `e9dd458`, nezapíše deň). Testy appka 3 + backend 5. **2b/2c/3c (6. 12.):** čítanie/počúvanie lectia zvlášť (≥ 30 s), prvý odchod dňa sa posiela vždy, `/admin/retention` → „Lectio denne“ (DB: `20261206_app_daily_active_lectio_usage.sql` + `20261206_app_retention_lectio_daily.sql` spustené v prod, backend nasadený). Verzia 11.3.1+6000014. Test iPhone 6. 12.: push bez dotyku nič nezapísal ✓, čítanie 108 s ✓; súčty sa posielajú max. raz za 2 min (predtým 10) + hneď po dohraní audia; deň dostane verziu 11.3.1 aj pri aktualizácii počas dňa. **Pixel 7. 12. (overil Claude):** push na zabitú appku ju spustil na pozadí (nový proces), ale `app_daily_active` ostal 475 s a Umami 21:58:30–22:00:30 = 0 zobrazení ✓. Pri štarte bez Activity padal `quick_actions` (`no_activity`) — opravené (retry pri resume). Čítanie/počúvanie na Pixeli ✓ (7. 12.: lectio_view 18 → 110 s, lectio_listen 0 → 152 s, listen 311 → 463 s; odoslanie pri odchode na pozadie OK). _Ostáva: po vydaní porovnať s Play Console / App Store Connect (±10 %)._
- [x] **Obrázky hero zo servera + cache** 🖼️ — 5 obrázkov v hero (striedajú sa pri štarte) + obrázky v lectio_screen; mení len admin, sady podľa obdobia (Advent, Vianoce, Pôst, Veľká noc, …); appka stiahne a drží v pamäti (offline, bez blikania). — (7. 12.) Admin: `/admin/creator-gallery` → „Úvod appky: Cez rok / Advent / Vianoce / Pôst / Veľká noc“ (tag `hero:<obdobie>`). `GET /api/public/hero-images` podľa `liturgical_calendar.season` (SK, dnes); obdobie bez sady → Cez rok, nič → vstavané. Appka: `HeroImageService` (vlastná cache 365 dní), pri štarte vyberá len už stiahnuté (bez blikania, offline), nový zoznam sa stiahne na pozadí a prejaví pri ďalšom spustení. Home aj lectio. Backend `5517b61`. Testy backend 3 + appka 3. _Overiť: označiť 2–3 fotky „Advent“ → appku spustiť 2× (1. stiahne, 2. ukáže)._
- [x] **Záložka + poznámka aj v celoobrazovkovej čítačke lectia** 📝 — podnet Ivan Pôbiš (29. 11.): na celej obrazovke chýba záložka a prenos textu do poznámky → ikona vpravo hore pri červenej vlajočke, rovnaká funkcia ako v karte. — (7. 12.) `LectioReaderScreen(isSaved, onSaveWord)` volá `_saveWord(index)` obrazovky lectia (krok čítačky = slide 1:1); po zatvorení poznámky sa ikona obnoví z DB. _Overiť na zariadení._ **Overené 8. 12. (Dušan).**
- [x] **Nahlásenie chyby v Biblii** 📖 — tlačidlo v čítačke (kniha, kapitola, verš + text) → tam, kam chodia nahlásenia z lectia; v `/admin/bible` pregenerovať audio **len jednej kapitoly** vrátane časových značiek veršov. — (7. 12.) Appka: červená vlajočka v lište označených veršov → `error_reports` (`step_key` `bible:SSV:Mt:5:3`, prvý označený verš; push adminom „📖 Nahlásená chyba v Biblii“). Admin: v nahlásení „Otvoriť v Biblii“ → `/admin/bible?tc=&b=&c=&v=`; tam „Pregenerovať audio“ = `POST /api/admin/bible/audio/chapter` — nahovorí kapitolu hneď (mimo fronty, staré audio hrá do prepísania), tým istým hlasom, s časmi veršov. Backend `95546f9`. _Overiť: nahlásiť z iPhonu → admin odkaz → pregenerovať krátku kapitolu._ **Overené 8. 12. (Dušan).**
- [x] **Spovedné zrkadlo → „Sprievodca sv. spoveďou“** 🕊️ — zaškrtnuté hriechy + poznámky sa vygenerujú do jednej karty v Sprievodcovi, aby človek pred kňazom neprepínal strany. Len lokálne, v šifrovanom trezore (PIN), nič cez server. — (7. 12.) V Sprievodcovi karta „Čo chcem vyznať“ (🔒) medzi úvodným zvolaním a ľútosťou: zaškrtnuté otázky po častiach zrkadla + poznámky (`confessionPreparation`, len z pamäte odomknutého trezoru, nič na server). Sprievodca je dostupný vždy (ikona v hlavičke + tlačidlo na konci), aj pri zrkadle bez textov sprievodcu; prázdna príprava = vysvetlenie. Texty SK/EN/ES/FR, testy 3. _Overiť: zaškrtnúť 2 otázky + poznámka → Sprievodca → karta._ **iPhone OK 7. 12.**
- [x] **Umami `share_image`** 📊 — (7. 12.) pri každom zdieľaní obrázka: `source` (biblia / prosba / actio), `bg` (gallery / own / gradient), `edited` (upravený text), `result` (success / dismissed / unavailable). Odpovie na otázku, či ľudia zdieľajú a či chcú vlastné fotky.
- [x] **Audio sa zasekne po dlhom pozadí (iPhone)** 🎧 — (7. 12.) ráno lectio, o hodiny neskôr Biblia: ikona ⏸, ale ticho, pomohol až reštart appky. Príčina (najpravdepodobnejšia): `LockCachingAudioSource` ide cez lokálny HTTP proxy just_audio (127.0.0.1), iOS po uspatí zavrie jeho socket a just_audio to nezistí. **Oprava v `MediaPlayerBus`:** strážca po `play()` — ak do 8 s pozícia nepribudne a stav je loading/buffering, prepne na priamy stream (`AudioSource.uri`) od tej istej pozície; aj chyba pri nastavení cache zdroja → priamy stream; proxy sa potom do reštartu nepoužíva. Umami `audio_stall_recovered` (type). Test `audio_stall_test.dart` (3). _Overiť: iPhone nechať hodiny na pozadí → pustiť Bibliu; ak sa zasekne, do ~8 s sa má rozhrať._ _8. 12.: zatiaľ sa neopakovalo, Dušan skúsi poobede._
- [x] **Text Biblie offline nefungoval (chyba z 11.3.0)** 📖 — (7. 12.) pri načítaní balíka z disku `Isolate.run` dostal closure so zachyteným `this` (BibleRepository s Future) → „object is unsendable“ → appka balík považovala za poškodený a ZMAZALA ho; online sa hneď stiahol znova, offline po reštarte nebolo nič (aj hľadanie). Oprava: top-level `_parseInIsolate`. Overené na Pixeli: lietadlo + reštart → text sa načíta, v logu žiadne „mažem“. Pozn.: týka sa všetkých od 11.3.0 — po 11.3.1 sa balík pri prvom online otvorení uloží a ostane.
- [x] **Audio Biblie offline (po knihách)** 🎧📖 — (7. 12.) podnet používateľa. Backend `GET /api/public/bible/audio/book?t=&b=` (rovnaké pravidlá ako kapitola: prihlásenie / podporovatelia / otvorené všetkým), `1e19e8c`. Appka: `BibleAudioOffline` — vlastný priečinok `bible_audio/` (čistenie lectia ho nemaže), manifest s relatívnymi cestami (iOS mení cestu kontajnera pri update) a časmi veršov, dočasný `.part` súbor. `BibleRepository.audioUrl`: bez internetu hrá stiahnutú kapitolu (limit 4 s namiesto 12), s internetom rozhoduje server a pri rovnakej verzii hrá lokálny súbor. Okno „Počúvanie bez internetu“: ikona v lište prehrávača Biblie + riadok v nastaveniach zobrazenia; stiahnuť / doplniť / zastaviť / odstrániť, zoznam stiahnutých kníh. Umami `bible_audio_download` (book, status). Testy 4. _Overiť: stiahnuť Mk → režim lietadlo → Mk 1 hrá aj so zvýrazňovaním veršov, pokračuje na Mk 2; po update appky stále stiahnuté._
- [x] **Lectio audio si vymýšľalo (krátke texty, v3/v4)** 🎙️ — (8. 12.) prosba Nepoškvrneného počatia (158 znakov) mala 82 s: po prosbe celá vymyslená modlitba. Backend `9920052`: `lib/tts-verify.ts` po každej časti overí dĺžku (~14 znakov/s) a prepis cez ElevenLabs Speech-to-Text (zhoda slov ≥ 85 %, navyše ≤ 20 %), pri nezhode iný seed (3 pokusy), inak 422 bez uloženia. Platí pre `/api/text-to-speech` (admin + pipeline) a Regenerovať audio. Overené na skutočných súboroch (82 s zamietnuté, 11 s prijaté). _Sledovať: falošné zamietnutia pri dlhých meditatio s pauzami._
- [x] **Poznámka k veršu v Biblii** 📝 — (7. 12., Dušanov nápad) v lište označených veršov akcia „Poznámka“ → nová poznámka s názvom = odkaz, `bible_reference` = odkaz + preklad, `bible_quote` = text veršov; bez prihlásenia hláška. Umami `bible_note`. Akcie v lište sa posúvajú do strany (pevná šírka ~4,6 akcie, posledná vytŕča; Dušan 7. 12.: bolo natesno). _Overiť: označiť verše → Poznámka → dopísať → uložiť → v Poznámkach s citátom._
- [x] **Audio Biblie — 160 kapitol hralo na iPhone len úvod/polovicu** 🎧 — (7. 12., podnet používateľky: Gn 24, 27, 30, 31) dlhé kapitoly (>4500 znakov) sa generovali po častiach a `Buffer.concat` nechal ID3 + Xing hlavičky častí uprostred MP3 → AVPlayer skončil po prvej časti, Android preskočil s výpadkom. Oprava: `src/lib/mp3.ts` (`cleanMp3`/`scanMp3`, len zvukové rámce) v generovaní + kontrola po kapitole (`456fa3e`); `scripts/check-bible-audio.ts [--fix --backup=dir]` opravil 160 z 1 335 kapitol bez nového generovania (záloha `~/bible_audio_backup`), opakovaná kontrola „Všetko v poriadku“. **iPhone OK 7. 12.:** Gn 24 aj 31 hrajú celé. **Mimo Biblie (7. 12.):** `scripts/check-audio-files.ts` (454 súborov + vzorka 60 lectií/40 podcastov) našiel 48 zlých: krížová cesta 39 zastavení, novinky 8, PDF 1 kapitola (novény, modlitby, zrkadlá, ruženec, adorácia, audio série, lectio, podcasty OK). Všetky generátory prepnuté na `concatMp3` (`347728a`). _Ostáva: Dušan spustí `--fix --backup=…`, potom kontrola bez --fix._
- [x] **Audit mobilu 29. 11. — P2 pre 11.3.1** (`docs/AUDIT_MOBILE_2026-12-08.md`). Kód hotový 7. 12. (analyze čistý, 63 testov): **F03** vstup hosťa/prihlásenie = stav (`lib/shared/app_entry.dart`: `AppEntry.enter/leave` → návrat na koreň, SessionHandler ukáže Home/Auth; koreň `FCMInitializer(SessionHandler)` už nezaniká; odhlásenie aj zmazanie účtu cez `AppEntry.leave`; Home pri zmene účtu znovu načíta profil/podporu/dokumenty); **F04** ukladanie poznámok za sebou + verzia úprav (úprava počas zápisu ostane neuložená, žiadny dvojitý insert); **F06** cache notifikačných nastavení len pre ten istý účet; **F07** návrat z platby overuje len rozpracovanú objednávku; **F08** sťahovanie audia (klient/sink vo finally, `.part` + rename, dedup URL, timeouty); **F09** `mounted` po await + brána trezoru s chybou a „Skúsiť znova“; **F10** timeouty (checkout config 10 s, objednávka 30 s + text „Server neodpovedá…“, mazanie účtu 60 s, Umami 10 s); **F11** spodná navigácia delí šírku (test 320/360/390 px). _Overiť na zariadení: (a) studený štart bez účtu → Pokračovať ako hosť → profil → prihlásiť → Home ukáže avatar/podporu → odhlásiť → prihlasovacia obrazovka → druhý účet; (b) po (a) návrat z pozadia a push stále fungujú (FCMInitializer žije); (c) nová poznámka → editor obsahu → hneď späť → v zozname len jedna; (d) Nastavenia notifikácií po prepnutí účtu ukážu nastavenia nového účtu; (e) Google/Apple prihlásenie → Home._ **iPhone OK 7. 12.** (a)–(e) aj push po prihlásení; ostáva Pixel. **Pixel OK 7. 12. večer (Dušan).**
- [x] **Opakovaný audit 8. 12. (Codex) — opravy pred vydaním** (`docs/AUDIT_MOBILE_2026-12-08.md`): **F04** poznámka — pri zatvorení (tlačidlo aj späť) sa uloží aj úprava urobená počas zápisu (`_saveForClose`); **N01** prerušené sťahovanie Biblie zmaže `.part`, štart upratá zvyšky, zmazanie knihy maže celý priečinok; **N02** zápisy manifestu za sebou (rovnaký `.tmp` kolidoval); **N03** zrušenie vracia `cancelled` (Umami `bible_audio_download` status cancelled), zmazanie knihy počas jej sťahovania = zrušenie. Testy `test/bible_audio_offline_download_test.dart` (6), spolu 77, analyze čistý. _Overiť na zariadení: (a) poznámka → Uložiť → hneď prepísať názov → po zatvorení je v zozname posledný názov; (b) stiahnuť knihu → vypnúť Wi-Fi uprostred → hláška bez internetu, potom znova stiahnuť; (c) počas sťahovania jednej knihy zmazať inú; (d) Zrušiť → ostanú hotové kapitoly._ Zvyšok auditu (F05, F12–F16, F19) ostáva v 11.4.
- [x] **Widget Actio sa menil až po otvorení appky** 📱 — (8. 12., Dušan na iPhone) widget len čítal, čo zapísala appka; po polnoci znova včerajší text. Teraz si dnešné actio stiahne sám z `/api/public/lectio/today?lang=…&d=<deň>` (jazyk ukladá appka ako `actio_lang`; `d` = nový kľúč CDN cache každý deň). iOS: `getTimeline` po polnoci (+5 min) stiahne, bez internetu opakuje o 30 min. Android: `updatePeriodMillis` 0 → 30 min, `onUpdate` stiahne cez `goAsync` len keď uložené actio nie je dnešné. Ukladá len novší deň. Swift typecheck + `flutter build apk --debug` OK. _Overiť: (a) widget na ploche, appku neotvárať → ráno po polnoci nové actio (iPhone aj Pixel); (b) EN/ES appka → widget v tom jazyku; (c) bez internetu po polnoci → včerajšie, po pripojení do ~30 min nové._
- [x] **Audio Biblie pre všetkých od 24. 12. 2026 natrvalo** — `bible_audio_settings.open_from = 2026-12-24 00:00 SEČ`, `open_until` prázdne (Dušan 8. 12.). Texty „Čo je nové“ bez „podporovatelia“.
- [x] **Biblia: „Naposledy čítané a počúvané“** 📖🎧 — (8. 12., podnet používateľky Mirky T. + Dušan to isté) počúva paralelne SZ aj NZ, appka si pamätala len jedno miesto → po spustení NZ zmizlo miesto v SZ. Teraz: história 5 kníh (`bible.recent`, jedna položka na knihu = posledná kapitola, najnovšia prvá); jedna karta „Pokračovať“ s riadkami pod sebou (prvý výraznejší, ostatné menšie; slúchadlá + čas pauzy „4:12“ pri počúvanej kapitole), potiahnutie riadku do strany knihu odstráni. Karta je predvolene celá zbalená (len hlavička „Pokračovať v čítaní · 3 ⌄“, Dušan: „celé by som to schoval“), ťuknutím sa rozbalí; stav sa pamätá (`bible.recent_expanded`). (Prvá verzia mala dve karty — Dušan: „dizajnovo škaredé“.) Čas pauzy pre každú kapitolu (`bible_audio_resumes`, max 10; starý jediný záznam sa prevezme). Test `test/bible_recent_test.dart`. (Najprv bolo delenie SZ/NZ — Dušan zvolil históriu.) _Overiť: SZ kapitolu pustiť → pauza → NZ kapitolu pustiť → pauza → úvod Biblie: v karte Pokračovať hore NZ s časom, pod ním SZ s časom → ťuk na SZ → ▶ pokračuje od pauzy; po aktualizácii z 11.3.0 sa pôvodné „Pokračovať“ nestratí._ Odpovedať Mirke po vydaní.
- [x] **Biblia: výber prekladu v hlavičke** ⚙️ — (8. 12., Dušan) karta „Preklad“ nad knihami zrušená; výber prekladu cez ozubené koliesko v hlavičke (vedľa hľadania a záložiek), názov prekladu je pod nadpisom „Biblia“ (ťuknutím tiež otvorí výber, ✓ = stiahnutý). Koliesko otvára „Nastavenia“: Preklad + veľkosť písma, písmo, režim (spoločné okno `bible_settings_sheet.dart`, to isté ako Aa v čítačke, tam navyše audio offline). _Overiť: koliesko → Preklad → zmena → zoznam kníh a podtitul sa zmenia; zmeniť veľkosť písma na úvode → otvoriť kapitolu → písmo sedí._
- [x] **Biblické skratky podľa jazyka** 📖 — (8. 12., Dušan: „používame SK verzie Mt, Mk, Lk, Jn“) appka už prevádzala evanjeliá (`ScriptureReference`, Mk→Mc ES/FR/PT, Jn→Jo PT); doplnené EN „Mk 3:22-30“ (USCCB) + test `test/scripture_reference_test.dart`. Backend `86080a1`: `src/lib/scripture-reference.ts` (40 kníh, EN/ES/FR/PT) na webe, v podcaste, verejnom API, v preklade (odkazy v texte) a v TTS (plné meno knihy — hlas čítal „Mt“ ako „Matej“); 31 lectií EN/ES opravených skriptom `fix-text-refs.ts`. V DB ostávajú SK kódy (pipeline, otvorenie v Biblii).
- [x] **Audiá mimo Biblie** — `check-audio-files.ts --fix` (Dušan 8. 12.): 778 súborov, 0 zlých.
- [x] **Potulky: obrazovka nad ukážkou sa otvorí na šírku** 🐪 — z code review 29. 11.: ukážka zamyká appku na ležato a výšku vracia len pri vlastnom zatvorení; push/deep link/widget otvorí lectio na šírku. Oprava: RouteObserver (didPushNext → portrait, didPopNext → landscape). — (7. 12.) `OrientationRouteObserver` v `navigatorObservers`: orientácia podľa vrchnej `PageRoute` (`/potulky/...` ležato, inak výška; dialógy nemenia). Test `orientation_route_test.dart`. _Overiť: Potulky → push s lectiom → lectio na výšku._ **Zmena 7. 12. (Dušan):** Potulky celé na výšku, na šírku LEN video na celú obrazovku (`/potulky/video`); deň si už sám nezamyká ležato. _Overiť: otvoriť deň → na výšku, pustiť video → na šírku, zavrieť video → späť na výšku._ **Overené 8. 12. (Dušan).**
- [x] **iOS widget Actio — väčšia veľkosť** 📱 — podnet Ivan Pôbiš (29. 11.): vidieť čo najviac textu Actio → pridať `.systemLarge` (prípadne `.systemExtraLarge` na iPade) do `supportedFamilies` + layout, ktorý využije výšku. — (7. 12.) `.systemLarge` + `.systemExtraLarge` (iPad); vo veľkom väčšie písmo (title3), 14/16 riadkov, malý/stredný bez zmeny. _Overiť: pridať veľký widget na iPhone._

### v11.4 — január 2027 _(pôvodne 11.3)_

- [ ] **Audit mobilu 29. 11. — fáza kvality** (`docs/AUDIT_MOBILE_2026-12-08.md`): **F05** Supabase session do secure storage s migráciou (spolu so secure storage 11); **F12** škálovanie písma v navigácii; **F13** kontrast (`#718096` na bielej, akcent v tmavom režime); **F14** sémantika audio ovládania + 48 dp; **F16** regresné testy rizikových tokov (zoznam v audite kap. 7); **F19** veľké obrazovky, nepoužívaný `bootstrap.dart`, README; **hlásenie pádov** (Crashlytics/Sentry — dnes žiadne). **F15** texty o súkromí (február 2026) nesedia s dátovými tokmi (FCM väzba na účet, app_activity, tvorcovia, /confession v Umami) — Dušan, návrh textu pripraví Claude.


**Technika (samostatné kolo, mimo release cyklu):**
- [ ] **Android toolchain: Gradle 9.1+, AGP 9.0.1+, Kotlin 2.3.20+, compileSdk 37** 🔧 — Flutter 3.47 varuje o konci podpory dnešných verzií. Bump `settings.gradle.kts` + wrapper, R8 optimized shrinking, prejsť proguard pravidlá, smoke test release buildu (notifikácie, audio, biometria). Až potom majory: `permission_handler` 13, `flutter_secure_storage` 11 (**test migrácie PIN vaultu spovede** na zariadení s dátami), `in_app_update` 5.0, `home_widget` 0.10 (počkať na migračný návod).
- [ ] **Nahradiť `flutter_html`** 🧹 — 3.0.0 je mŕtvy balík, dnes držaný cez `dependency_overrides: html: 0.15.6`. 15 obrazoviek → jeden zdieľaný widget `AppHtml` (kandidát `flutter_widget_from_html` alebo tenký wrapper nad `html` + `RichText`).
- [ ] **iOS Notification Service Extension** — obrázok v pushi na iOS (backend už posiela `mutable-content` + `fcm_options.image`).

**Podporovatelia** _(pravidlo: bonus len naviac, nikdy nič neodobrať; žiadne odznaky ani gamifikácia)_:
- [ ] **Server-side bránka + master flag** — `SupporterService` v appke je hotový; okno a offline dnes vynucuje len klient, API dátumy neobmedzuje. Jeden server helper (`activeSupporterTier`), master flag default OFF, hodnoty okna (60/14) ako konfig zo servera.
- [ ] **Skorší prístup — stav `supporters` v `app_feature_flags`** 🎁 — rebrík `off → preview → supporters → on`: (a) rozšíriť `app_feature_flags_state_check`, (b) `featureFlags.ts` → `visible = tester || aktívny podporovateľ`, (c) prepínač v admine. Pozor na cache: v stave `supporters` routy `private, no-store`. Použiť pre Creator Studio F2, Potulky, Kurz. _Domyslieť: 14 alebo 30 dní; oznámiť cieleným Inboxom._
- [ ] **Archív lectio + vyhľadávanie (jedna obrazovka, freemium)** 💜 _(dizajn dohodnutý 5. 9. 2026)_
  - **Archív = obľúbené** (srdiečko na karte → `lectio_likes` + `/api/lectio/like`). Free 30 miest bez obnovy, zbierka podľa evanjelistov a kapitol, obľúbené otvoriteľné navždy (aj mimo okna); pri poklese podpory sa nič nemaže.
  - **Vyhľadávanie** len v `checked = 1`. Free v rámci okna + vlastné obľúbené, 15/mesiac (1.–5. čisté, 6.–15. s jemnou výzvou, od 16. vyčerpané); podporovateľ v celom skontrolovanom obsahu bez limitu. Žiadny katalóg na listovanie.
  - **Neprihlásený** = pozvánka na bezplatný účet; všetko ostatné funguje ďalej bez účtu.
  - Limity **server-side**, hodnoty ako konfig; zostatok ukazovať transparentne.
  - **Dátový základ:** parser `suradnice_pismo` → `bible_book`, `chapter`, `verse_from/to` + backfill (preklepy Mt v cykloch B/C opraviť v obsahu). Endpoint pre mobil aj web, per jazyk.
- [ ] **Omša za podporovateľov + pripomienka** 🙏 — termíny v admine + cron deň predtým (cielený push/Inbox). Plní sľuby `tier_friend_plus_f3` a `tier_patron_mini_f3`. _Domyslieť vlastný úmysel podporovateľa._
- [ ] **Podnety podľa tieru** — k podnetu z `feedback_screen` ukladať tier odosielateľa (sľub `tier_patron_plus_f3` „navrhovať témy“). Hlasovanie už existuje v Novinkách 2.0.
- [ ] **Ručný darcovský program — e-mail/notifikácia pri expirácii.**

**Creator Studio** 🎙️ — externí tvorcovia cez `lectio.one/creator`, schvaľovanie adminom. Návrh: [`docs/CREATOR_STUDIO.md`](../docs/CREATOR_STUDIO.md).
- [ ] **Timeline (5. 9. 2026):** nespájať s číslom verzie — október kampaň, **spustenie od Nového roka 2027**; prepínač `creator_studio_mobile` ostáva `preview`, launch = podporovatelia cez `supporters` (napr. december), ostatní na Nový rok cez `on`.
- [ ] **Kanály publikovania:** tvorca volí web a/alebo appku (`creator_profiles.settings`); admin môže zakázať appku bez banu (samostatný stĺpec `app_publishing_blocked`, len admin endpoint). Vynútiť server-side.
- [ ] **Vlastný profil prvý** v zozname tvorcov — radiť v appke (zoznam je CDN-cachovaný).
- [ ] **„Páči sa mi“ pri obsahu** — `creator_content_likes`, endpoint podľa vzoru follow, srdiečko v detaile + počet v štatistikách tvorcu (Fáza 3). Pre všetkých prihlásených.

**Admin / backend:**
- [ ] **Rola `editor` — dokončiť vynútenie** — 62 endpointov ešte `requireAdmin`; obsahové (`adoration`, `rosary`, `stations-of-cross`, `programs`, `podcast-episodes`, `creator-*`, `creator-gallery`, `creator-music`) prepnúť na `requireAccess`. Ďalej editor landing (dashboard prázdny) a preklasifikovať adminov (9 adminov, 1 editor).
- [ ] **Kontrola slovenčiny v blížiacich sa dňoch** 🌍 — upozornenie, keď v riadku `lang<>'sk'` ostane slovenčina a deň je ≤ 2 týždne (heuristika `looksSlovak`). Pred kontrolou overiť `rok` a aktívny cyklus. _Pipeline verify to pri spracovaní kontroluje — toto je poistka pre dni mimo pipeline._
- [ ] **V admine doplniť fakturačné údaje OZ** (adresa, DIČ, IČ DPH, IBAN).

**App Store — prezentácia** 🍏 _(novinka v App Store Connect, zaznamenané 23. 11. 2026)_:
- [ ] **iPhone Duo — snímky a app preview** — App Store Connect už prijíma screenshoty a videá pre iPhone Duo. Najprv v simulátore iPhone Duo (Xcode) overiť, ako appka vyzerá (dnes je iPhone zamknutý na výšku, `Info.plist`); ak obsah nevyplní displej alebo je rozbitý layout → upraviť pred snímkami. Potom nafotiť sadu SK/EN/ES/FR.
- [ ] **Vlastná hlavička produktovej stránky** (custom header) + **vzhľad vo výsledkoch vyhľadávania** — pripraviť grafiku v brand palete a vyplniť v App Store Connect (bez vydania appky).

**Kvalita kódu:**
- [ ] **Nová testovacia sada pre v2** — unit/widget testy pre v2 obrazovky a services (mock Supabase, bez siete); dnes len `ui_helpers_test.dart`.
- [ ] **Refactoring** — `profile_screen` (2901 r.) rozdeliť; `background_audio_manager` odviazať z `bootstrap.dart`.
- [ ] **Spoveď — prepínač biometrie** (dnes sa dá zapnúť len pri prvom nastavení PIN-u a vypnúť vôbec).

### v11.4 / v11.5 — december 2026 – január 2027
_(zatiaľ prázdne; pt-BR presunuté do v12.0)_

### v12.0 🎓 — júl 2027
- [ ] **Brazílska portugalčina (pt-BR)** 🇧🇷 — _(23. 11. 2026: najžiadanejší jazyk v recenziách, ale **čaká na rodeného kontrolóra obsahu** — verejne komunikované „odkladáme, hľadáme spolupracovníkov“; spustiť najskôr Pôst 2027, nikdy bez kontroly)_ **6. 12. 2026: kontrola pt-BR zabezpečená ✅** — **sestry Consolation** (tá istá kongregácia ako pri ES), kontrolujú priamo v **`/admin/lectio`** (účty s rolou editor, obmedzené práva); spustenie **Pôst 2027** (Popolcová streda 10. 2.), aby bol čas na prípravu aj propagáciu. Ďalej: koľko dní dopredu dostanú lectio, účty pre sestry, technický postup nižšie (začať v januári). — kalendár existuje, chýba Biblia (jeden preklad, 4 evanjeliá ≈ 3,8K veršov), `podcast_language_settings` off. Postup: import Biblie → podcast → lokalizácia appky → pt-br súrodenci k SK dňom cez pipeline → Kontrola prekladov. Náklady ≈ 7 € + 85K ElevenLabs kreditov mesačne.
- [ ] **Nemčina (DE)** 🇩🇪 — locale `de` existuje, nič iné: kalendár 2027+, Biblia (napr. Einheitsübersetzung, overiť licenciu), lokalizácia `de.json` + web, podcast. `looksSlovak`: doplniť ä do výnimiek pre DE. Náklady ako pt-BR.
- [ ] **Teologické prehĺbenie (Magisterium AI)** — sekcia pod Actio, 4 bloky (jadro, Otcovia, KKC, dokumenty), 1× denne/jazyk, cache, editovateľné. Detaily `docs/TEOLOGICKE_PREHLBENIE_MAGISTERIUM.md`. Validácia teológom, pilot 100–200 users.
- [ ] **Prémiové témy + alternatívna ikona** 🎨 (podporovatelia) — 2–3 témy z brand palety + ikona so zlatým akcentom (iOS `setAlternateIconName`, Android `activity-alias`).
- [ ] **Sebarozvoj (pôvodne „Streak & Stats“)** — presnú podobu ujasniť; nie gamifikácia.
- [ ] **Liturgický kalendár** — svätec dňa na home.
- [ ] **Osobný „Rok so Slovom“ (koniec 2027)** 🕯️ — Dušan 2. 12. 2026: má viesť k **poznaniu a vďačnosti, nie k pýche ani k „musím“**; ktoré osobné štatistiky, rozhodnúť počas 2027. Zásady: v strede Slovo, nie výkon človeka; žiadne porovnávanie, rebríčky, série, odznaky; nič nevyčíta (rovnaký tón pre toho, kto otvoril appku 10× aj 300×); vracia k tomu, čo človek sám prijal (uložené slová, poznámky, obdobia roka, modlitby za prosby iných); končí vďakou a modlitbou; súkromné, zdieľanie len dobrovoľne a bez osobných čísel. Technicky: uložené slová, poznámky, modlitby za prosby sú v DB; čas počúvania na človeka appka drží len 7 dní v telefóne — ak ho chceme, začať zbierať ročné súčty včas (ideálne od 1. 1. 2027). Súvisí s bodom „Sebarozvoj“ vyššie.

### Odložené / on-hold
- [ ] ⏸️ **Android — media notifikácia po zatvorení appky (8/9)** — `androidStopForegroundOnPause: false` v `main.dart`; meniť len pri spätnej väzbe od používateľov (mení správanie na všetkých Androidoch).
- [ ] **Ruženec — záložky a zdieľanie** (zakomentované, nízka priorita).
- [ ] **E-shop — medzinárodné poštovné** (až pri expanzii mimo SK): `shipping_cost_intl` alebo násobiteľ podľa krajín + `ALLOWED_COUNTRIES`.

---

# ⚠️ Na overenie (staré body, stav nejasný)
- [ ] **E-shop dobierka + firemné objednávky** — E2E test (`cod_enabled` v Účtovníctve).
- [ ] **`sql/security_fix_2026_08_20_e.sql`** — je v repe backendu?
- [ ] **FR a PT hrali omylom anglické hlasy** (`docs/ELEVENLABS_V4.md` kap. 8.1) — overiť po zmene hlasov v Advente.

---

# 🖥️ Backend (Next.js) — produkčné odporúčania
> Zvyšujú zrelosť prevádzky (nie blokery releasu).
- [ ] **Monitoring & error tracking** (Vysoká) — Sentry.
- [ ] **Štruktúrované logovanie** (Vysoká) — Pino / Winston namiesto `console.log`.
- [ ] **Automatizované testy backendu** (Vysoká) — Vitest: platby, auth, webhooky.
- [ ] **CI/CD pipeline** (Stredná) — GitHub Actions: build, testy, nasadenie.
- [ ] **Dokumentácia API** (Stredná) — OpenAPI / Swagger.

---

# 🧪 QA review — zostáva skontrolovať

> **iPad (11. 9. 2026, nereprodukovateľné):** home sa dal rolovať „donekonečna“ do prázdna. Ak sa zopakuje: odfotiť a overiť, či pomôže zatvorenie appky (scroll-stav vs. layout chyba). Repro na Pixeli: `adb shell wm size/density`.

> Pre každú: **Jazyk** · **Kód** · **Vizuál** (UI/UX, responzivita, dark mode).

- [ ] **Obrazovky:** Auth.
- [ ] **Moduly:** Rosary · Prayer Intentions · Spiritual Exercises (zoznam/detail/registrácia) · Donation · News · Notes · Intro/Onboarding.
- [ ] **Komponenty:** Audio Player Card · Module Button · Loading/Error widgets.
- [ ] **Platformy (iOS/Android):** Permissions · Push · Background audio · Deep links.

---

# 🌍 SK → EN — zostávajúce backend defaulty
> Ostávajú menej kritické defaulty (`|| 'sk'` → `|| 'en'`, fallback queries).
- [ ] `cron/send-scheduled-notifications` (L133/L325); `newsletter/campaigns/send` (L194/L251/L269).
- [ ] `text-to-speech` (L146/L150); `contact` (L198/L238/L414); `email-sender.ts` (L78).
- [ ] Utility/metadata: dateFormatter, metadata.ts, DatePickerModal, VoiceSelector, AudioGenerateButton, notes/layout.
- [ ] Admin UI default lang: notifications/new, content_cards, lectio-sources, rosary, liturgical-calendar, profile.
- [ ] Ostatné: checkout (detekcia krajiny), api/checkout/products, support/2-percenta, rosary-utils, adoracia-utils.
- [ ] `notification_models.dart` — DB stĺpec `name_fr` + `case 'fr'` (inak FR → EN).

---

# 📦 Balíčky — blokované / beta
- [ ] `app_links` 6.4.1 → 7.0.0 ⚠️ (blokované `supabase_flutter`)
- [ ] `just_audio_background` 0.0.1-beta.17 ⚠️ beta
- [ ] **Deprecations** — `onReorder` (lectio_survey, vypnutý); riešiť pri upgrade `just_audio` / Fluttera.
- _AGP 9, `flutter_html`, `permission_handler`, `flutter_secure_storage`, `home_widget` → viď v11.3 Technika._

---

# 🌐 Prekladové súbory (mapa pre budúce jazyky)
> Všetky miesta v `mobile/lib`, kde žijú preklady. Pri pridávaní jazyka (pt-BR, DE…) prejsť celý zoznam.

**1) JSON — UI stringy (easy_localization), hlavný zdroj**
- `assets/translations/{sk,en,es,fr}.json` — identický set kľúčov vo všetkých 4.

**2) Hardcoded prekladové mapy v Dart (`switch` `_sk/_en/_es/_fr`)**
- `lib/screens/intro_translations.dart` · `lib/screens/intro_step_translations.dart` · `lib/services/local_notifications_service.dart` (`_getNotificationText`).

**3) Preklady v DB (kód len mapuje jazyk)**
- `lib/models/notification_models.dart` — `getNameByLanguage` (`name_sk/en/cs/es/de`); pridať `name_fr`.

**4) Konfigurácia podľa jazyka (URL / ID / zoznamy)**
- `lib/services/podcast_service.dart` — `_channelCover` + `_spotifyShowUrl` (len `sk`).
- `lib/screens/notifications_screen.dart` — `localeIdMap` `{sk:1,en:2,es:4,fr:7}` (fallback; primárne z tabuľky `locales`).
- `lib/screens/settings_screen.dart` — `_getAvailableBiblesForLocale`.

**5) Nelokalizované obrazovky** — žiadne.

---

# ⚠️ Dočasne deaktivované funkcie
- **DND (Nerušiť) / Prayer Focus** — zámerne mŕtve, neobnovovať (iOS nepovoľuje Focus API).
- **Background Play nastavenia** — nedokončené (TODO) v `settings_screen.dart`.
- **Lectio dotazník** — vypnutý cez `_surveyFeatureEnabled = false` v `lib/screens/home_screen.dart`; nič sa nezmazalo (`lectio_survey_screen.dart` + wiring ostávajú). Reaktivácia: flag na `true`, prepísať obsah `LectioSurveyScreen`, prípadne resetnúť prefs `survey_completed` / `survey_launch_count`.

---

# 🔗 Súvisiace dokumenty
- Audit appky: [`PROJECT_AUDIT.md`](PROJECT_AUDIT.md)
- Testovací protokol: [`TESTING_CHECKLIST.md`](TESTING_CHECKLIST.md)
- iOS widgety: [`IOS_WIDGETS_PLAN.md`](IOS_WIDGETS_PLAN.md)
- Creator Studio: `docs/CREATOR_STUDIO.md`
- Finančné hodnotenie: `docs/FINANCIAL_EVALUATION.md`
- Teologické prehĺbenie: `docs/TEOLOGICKE_PREHLBENIE_MAGISTERIUM.md`

---

# 🛠 iOS build: patch `xcodeproj` pre Xcode 16 (objectVersion 70)

Po update na Xcode 16 `pod install` padá s `[Xcodeproj] Unknown object version (70)`. Patch pridá do `COMPATIBILITY_VERSION_BY_OBJECT_VERSION` riadok `70 => 'Xcode 16.0'`.

> ⚠️ Patch sa **stráca pri každom upgrade/reinštalácii CocoaPods** — po `brew upgrade cocoapods` spustiť znova; pri inej verzii upraviť cestu.

```bash
# Pridá mapovanie objectVersion 70 → Xcode 16.0 do gemu xcodeproj (používa ho CocoaPods)
perl -0pi -e "s/(77 => 'Xcode 16\.0',\n)/\$1      70 => 'Xcode 16.0',\n/" "/opt/homebrew/Cellar/cocoapods/1.16.2_2/libexec/gems/xcodeproj-1.27.0/lib/xcodeproj/constants.rb"

# Overenie, že sa riadok pridal
grep "70 =>" "/opt/homebrew/Cellar/cocoapods/1.16.2_2/libexec/gems/xcodeproj-1.27.0/lib/xcodeproj/constants.rb"
```
