# WillFA7 – Varianten-Übersicht

Stand: 04.08.2026 · Ergänzt `CLAUDE.md` (dort steht die Architektur, hier die Varianten).

**Etappe 2 aus `PLAN_Zielstruktur.md` ist umgesetzt, und seit `.22` auch der Nachzug der
Soundkarten-Variante.** Alle sechs Varianten bauen aus **einem** `top/WillFA7.vhd` und **einem**
`rtl/`-Baum, ihre `.qsf` werden generiert. Sonderfälle gibt es keine mehr.

## 1. Die sechs Ausprägungen

| `variants/<name>` | Version | FPGA | Familie | Sound | Status |
|---|---|---|---|---|---|
| `cyclone_ii` | **1.30** | EP2C5T144C8 | Cyclone II | – | aktiv, über `WillFA7_cii` |
| `cyclone_iv_v3` | **2.30** | EP4CE6F17C8 | Cyclone IV E | – | aktiv, mit USB-Monitor-API |
| `cyclone_iv_v4` | **3.30** | EP4CE6E22C8 | Cyclone IV E | – | aktiv ← **Leitvariante** |
| `cyclone_10` | **4.30** | 10CL006YE144C8G | Cyclone 10 LP | – | aktiv |
| `cyclone_iv_dev_open` | **5.30** | EP4CE6E22C8 | Cyclone IV E | – | aktiv, Aliexpress-Devboard |
| `s_cyclone_iv_v4` | **6.30** | EP4CE10E22C8 | Cyclone IV E | ja | **aktiv** seit `.22` |

Seit 21.10.2026 haben alle Varianten `HAS_FLASH_ROM`. Cyclone II hat nur ein EPCS4 und
liest deshalb ein kompaktes Layout (10 KByte je Spiel ab 030000h) über den ASMI-Block –
die 1.30 vom Vormittag des 21.10. hatte das noch nicht und ist ersetzt.

`BOARD_ID` 7 ist frei. Es gehörte einer Cyclone-10-Fassung der Soundplatine, die nie fertig
wurde – kein Build, keine Pin-Zuweisungen, eigenes Top-Level mit eingefrorenen Modulkopien.
Am **04.08.2026** aufgegeben und aus dem Repo entfernt; in der Git-Historie liegt sie weiter.

Versionsschema: **erste Stelle = Board**, zweite und dritte = gemeinsamer Funktionsstand.
Quelle: `BOARD_ID` in `variants/<name>/variant_pkg.vhd` und `SW_SUB1`/`SW_SUB2` in
`rtl/common/version_pkg.vhd`. Seit `.22` gilt das für jede Variante, `s_cyclone_iv_v4`
eingeschlossen.

Funktionsstände: `.17` EEprom-Write-Robustness · `.18` Switch-Debouncer · `.19`
Spec-Sol-Debounce über DIP4 · `.20` Switch-Debounce-Maske spielabhängig + Fix `LED_active` =
Blanking-Leitung · `.21` Monorepo (kein Funktionsunterschied zu `.20`) · `.22` Soundkarten-Variante
im gemeinsamen Top-Level, eine `SD_Card` für alle, Platinenhülle für Cyclone II,
Soundkarten-Kern auf WISOF 0.9 (Abschnitt 3) · `.30` x.20-Karte für alle + Flash-Rückfall ·
`.31` zyklusgenaues CPU-Timing (`cycle_pad.vhd` aus WillFA11), cpu68 0.87.

**x.30 liegt für alle sechs Varianten in `bin/`** – 6.30 seit 16.10.2026, die übrigen seit
21.10.2026, je eine Release-`.jic` ohne ROMs (Cyclone II: `.pof`) und daneben die lokale
`*_roms.jic` mit den Spielen im Flash (git-ignoriert). `.22` wurde nie veröffentlicht.

**x.31 liegt für alle sechs Varianten in `bin/`** (gebaut 15.11.2026, Release 11.12.2026,
erfolgreich getestet). Anlass war eine Anwendermeldung,
nach der Hot Tip und Lucky Seven 1,5- bis 2-mal zu schnell laufen (Contact normal). Ursache vermutet:
cpu68 braucht weniger Takte als ein 6800, und das System-3-Betriebssystem (`white1`/`white2`)
taktet Ton-/Lampenfolgen und das Hochzählen mit Warteschleifen (`$731A`/`$7324`/`$732E`, Zählwerte aus
`$604B`–`$6052` des Spiel-ROMs). Warum Contact mit demselben Betriebssystem nicht auffällt, ist offen.
Auf Cyclone II liegt die Opcodetabelle in einem M4K (4571 / 4608 LE).

## 2. Ressourcen auf Funktionsstand `.22`

Gemessen 03.08.2026, `check.ps1 -Fit`:

| Variante | Logic Elements | Memory Bits | Pins | Slack | vorher (`.21`) |
|---|---|---|---|---|---|
| `cyclone_ii` | 4.312 / 4.608 (**94 %**) | 94.208 / 119.808 | 82 / 89 | 3,756 ns | 4.313 LE, 86 Pins |
| `cyclone_iv_v3` | 5.015 / 6.272 (80 %) | 110.592 / 276.480 | 85 / 180 | 6,333 ns | 5.019 LE |
| `cyclone_iv_v4` | 4.494 / 6.272 (72 %) | 110.592 / 276.480 | 82 / 92 | 6,390 ns | 4.469 LE |
| `cyclone_10` | 4.480 / 6.272 (71 %) | 110.592 / 276.480 | 82 / 89 | 6,139 ns | 4.473 LE |
| `cyclone_iv_dev_open` | 4.472 / 6.272 (71 %) | 110.592 / 276.480 | 83 / 92 | 6,841 ns | 4.469 LE |
| `s_cyclone_iv_v4` | 6.377 / 10.320 (62 %) | 275.456 / 423.936 | 82 / 92 | 6,358 ns | 5.392 LE auf `.03` |

Referenz für `scripts/check.ps1 -Fit`, gespiegelt in `scripts/baseline.csv`. Alle Slacks positiv
bei 20 ns Taktperiode. **Cyclone II ist mit 94 % die harte Randbedingung** – was dort nicht
passt, passt nirgends.

Woher die Differenz zu `.21` kommt, im Einzelnen nachgemessen:

- **+4 bis +19 LE** durch die vier zusätzlichen Top-Level-Ports (`SB_Sound`, `SB_Speech`,
  `SB_Test`, `Dip_Ret_4`). Reine Umpackung, keine neue Logik – aber reproduzierbar, zweimal
  dieselben Zahlen.
- **wenige LE** durch `address_sd_card` von 14 auf 16 Bit.
- **+7 LE** durch `SW_SUB2` von `x"1"` auf `x"2"` – die Ziffer geht in die Anzeigelogik. Beim
  Sprung `.20`→`.21` waren es 15 LE, dieselbe Größenordnung.
- **`cyclone_ii`: 86 → 82 Pins** durch die Platinenhülle, bei praktisch gleicher LE-Zahl.
- **`s_cyclone_iv_v4`: +916 LE und +2.048 Bit** gegenüber `6.03` – das ist der ganze Sprung von
  Funktionsstand `.03` auf `.22`. Die 2.048 Bit sind die spielabhängige Switch-Debounce-Maske.
  64 der 916 LE gehen auf den Nachzug des Soundkarten-Kerns von WISOF 0.8 auf 0.9: der
  vorzeichenbehaftete CVSD-Integrator mit Sättigung und Reset, der Audio-Mixer samt
  Synchronisierer – abzüglich eines der beiden bisherigen DACs.
- **`s_cyclone_iv_v4`: 6.308 → 6.303 LE** am 03.08.2026 durch die Richtungskorrektur an
  `sb_option` (Zuordnung zu `WISOF.SB_Opt` und Anzeigegewichte, s. `docs/soundcard_variant.md`
  Abschnitt 3). Die Registerzahl bleibt bei 2.409 – die vier DIP-Bits wechseln nur die Senken,
  den Rest packt der Fitter um: 6.294 mit der gespiegelten Verdrahtung, 6.293 nur mit der
  Portkorrektur, 6.303 mit beiden. Zweimal dieselben Zahlen.
- **03.08.2026, alle Varianten**, durch die 6-/7-stellige Bootmeldung und den `is_sys3`-Fix
  (Abschnitt 3b). In zwei Läufen getrennt gemessen:

  | Variante | vorher | Bootmeldung | + `is_sys3`-Fix |
  |---|---|---|---|
  | `cyclone_ii` | 4.322 | | 4.312 (**−10**) |
  | `cyclone_iv_v3` | 5.033 | | 5.015 (−18) |
  | `cyclone_iv_v4` | 4.476 | 4.482 (+6) | 4.494 (+18) |
  | `cyclone_10` | 4.488 | | 4.480 (−8) |
  | `cyclone_iv_dev_open` | 4.477 | | 4.472 (−5) |
  | `s_cyclone_iv_v4` | 6.303 | 6.337 (+34) | 6.377 (+74) |

  Die Bootmeldung selbst kostet wenig (+6 auf der Leitvariante); auf der S-Platine ist es
  das Doppelte, weil dort **zwei** `boot_message`-Instanzen laufen – die Bootanzeige und
  der Soundtest. Der `is_sys3`-Fix kostet 12 bzw. 40 LE: vorher war `is_sys3` konstant `'0'`,
  der Fitter konnte den Memory-Protect-Term und einen Eingang des Sound-Multiplexers
  wegwerfen. Die Minuszeichen bei den übrigen Boards sind Umpackung – **Cyclone II wird
  dabei sogar 10 LE billiger**, was auf 94 % Auslastung die willkommenere Richtung ist.

**Die Sound-Blöcke kosten die fünf Boards ohne Soundkarte nachweislich nichts.** Der Schritt, der
sie ins gemeinsame Top-Level gebracht hat, lief mit *exakt* unveränderten LE-, Memory- und
Slack-Zahlen durch; in der Hierarchie dieser Varianten taucht kein einziger Sound-Knoten auf.

Die Slack-Werte streuen zwischen zwei Läufen über identische Quellen um bis zu 1,1 ns – das
ist Platzierungsrauschen, kein Signal. `check.ps1` toleriert deshalb 1,5 ns und schlägt
zusätzlich unterhalb von 1,0 ns absolut an. Die LE-Zahlen streuen nicht.

Quartus: Cyclone II braucht 13.0sp1 (`C:\altera\13.0sp1`), alle anderen 22.1std
(`C:\intelFPGA_lite\22.1std`). Beide installiert, `quartus_sh` nicht im PATH – die Skripte
kennen die Pfade.

## 3. Was `.22` inhaltlich geändert hat

Der Auftrag war, `s_cyclone_iv_v4` von `6.03` auf den gemeinsamen Funktionsstand zu heben. Dabei
sind drei Dinge herausgekommen, die auch die anderen Varianten betreffen – deshalb `.22` und nicht
`6.21`. Ein vierter Punkt kam nachträglich dazu, noch bevor `.22` ausgeliefert war: der
Soundkarten-Kern wurde von WISOF 0.8 auf 0.9 nachgezogen.

1. **`s_cyclone_iv_v4` baut aus dem gemeinsamen Top-Level.** Eigenes `WillFA7.vhd` und `local/`
   entfallen (nach `archive/s_cyclone_iv_v4_603/`), alles Sound-spezifische hängt an der neuen
   Konstante `HAS_SOUND`. Die Variante erbt damit in einem Schritt `.17` bis `.22`: `cpu68` v0.85,
   den EEprom-Neubau, die Spezialsolenoid-Entprellung über DIP4, den Switch-Debouncer mit
   spielabhängiger Maske, SYS3/4 über `AM8T28`, `cpu_clk_gen` mit `mem_clk`, die CONTACT-Option
   und die Version aus den Packages. Was durch die Soundkarte anders bleibt, steht in
   **`docs/soundcard_variant.md`**.

2. **Eine `SD_Card.vhd` für alle.** Die Sound-Fassung war ein Fork auf dem Stand vor `.17` –
   ohne Watchdogs, ohne R1-Priority-Search, ohne Blinkcodes. Sie ist jetzt über die Generics
   `Slot_Sectors`, `Check_CRC` und `CRC_Bytes` in `rtl/common/SD_Card.vhd` aufgegangen; die
   S-Platine erbt die Stage-A-Robustheit, neu dazu kommt Blinkcode **7** für CRC-Fehler.
   `address_sd_card` ist dafür 16 statt 14 Bit breit – das kostet die anderen Varianten ein paar LE.

3. **Cyclone II baut über die Platinenhülle `top/WillFA7_cii.vhd`** – siehe Abschnitt 3a. Das ist
   der einzige Punkt, der ein *ausgeliefertes* Binary betrifft.

4. **Der Soundkarten-Kern steht auf WISOF 0.9.** Er stammt aus dem eigenständigen Projekt
   `N:\Projekte\Soundboards\FPGA Soundboard Williams\WISOF`, das inzwischen einen Schaltplan- und
   VHDL-Review hinter sich hat; hier lag bis dahin 0.8. Übernommen sind die dort auf Hardware
   bestätigten Befunde: der CVSD-Dekoder hatte durch eine Integerdivision **gar keinen
   Filterabfall** und einen unipolaren Integrator (F1/F3), der Soundkarten-RAM wurde bei **jedem**
   Schreibzugriff der Sound-CPU mitbeschrieben (F2), und Sound und Sprache teilen sich jetzt einen
   10-Bit-DAC an `clk_50` statt getrennter DACs, von denen der für die Sprache mit 763 Hz lief und
   auf einem Pin ohne Verstärkeranschluss endete (F4/F5). Kostet 64 LE.
   Die **sechste Sound-Auswahlleitung (F6)** aus 0.9 gilt hier nicht – es gibt keine zu
   verbinden. Einzelheiten: `docs/soundcard_variant.md`, Abschnitt 14.
   Zwei Nebenbefunde treffen alle Varianten und kosten 0 LE: `SS_R` ist aus `SD_Card.vhd`
   verschwunden (F12, eine Warnung weniger), `one_pulse_only.vhd` hat benannte Konstanten (F11).

### 3a. Befund: `VIRTUAL_PIN` funktioniert auf Cyclone II nicht

Beim Hinzufügen der vier Sound-Ports passte Cyclone II plötzlich nicht mehr: `Error (176205)`,
90 Pins gewollt, 89 vorhanden. Ursache:

```
Warning (292013): Feature Virtual IO is only available with a valid subscription license.
```

Quartus II 13.0sp1 **Web Edition** nimmt `VIRTUAL_PIN` an und ignoriert es. Der Fitter-Report
sagt `Total virtual pins: 0`, auf 22.1std Lite steht dort 5 bis 8.

**Das steckt schon im ausgelieferten 1.21.** Nachgemessen an einem Rebuild dieses Standes:

| Port | Pin | Richtung | getrieben mit |
|---|---|---|---|
| `LED_debug` | PIN_26 | out, 24 mA | `reset_sw` |
| `debug` | PIN_27 | out, 24 mA | `'0'` |
| `USB_Rx` | PIN_73 | out, 24 mA | `'1'` |
| `USB_Tx` | PIN_80 | in | – |

Vom Fitter gewählt, 86 von 89 Pins belegt. Ob diese Pins auf der Cyclone-II-Platine an etwas
hängen, sagt der Schaltplan, nicht das Repo – geprüft werden sollte es.

`top/WillFA7_cii.vhd` deklariert nur die 82 real vorhandenen Ports und instanziert `WillFA7`
darunter; die optionalen Ports werden damit zu internen Signalen und verschwinden. 86 → 82 Pins,
LE unverändert. Welche Entity Top-Level ist, steht als `TopEntity` in `variant.psd1`.

**Preis:** eine Hierarchieebene mehr. `variants/cyclone_ii/WillFA7.sdc` musste angepasst werden –
und dabei nicht einheitlich: `get_registers` will `WillFA7:CORE|…`, die PLL dagegen ihren
SDC-Pinnamen `CORE|PLL|altpll_component|pll` **ohne** Entity-Präfix. Der erste Versuch mit dem
Präfix überall hat die PLL-Constraint stumm verworfen (`Warning (332174)`, `Ignored
create_generated_clock`). Der Fitter-Report druckt den richtigen Namen unter „SDC pin name".

### Aus `.21` weiterhin gültig

`.21` war ausdrücklich **kein** Funktionsschritt. Zwei Dinge waren trotzdem anders als in
`.20` und gehören weiter benannt:

1. **Cyclone II bekommt den gemeinsamen `cpu68` v0.85.** Diese Variante hatte bis `.20` eine
   eigene, ältere Fassung v0.83. Neu dabei sind die DAA-Fixes (Carry darf nie gelöscht werden,
   N-Flag wird gesetzt) und der umgebaute NMI-Handler – beides läuft seit 03.2026 auf der
   v4-Platine in Hardware. Nebeneffekt: 56 LE weniger, 95 % → 94 %. Die alte Fassung liegt als
   `archive/cpu68_v083_cyclone_ii.vhd`.
   *Hinweis: Etappe 1 hatte notiert, Cyclone II sei bei `cpu68` bereits auf dem aktuellen Stand.
   Das stimmte nicht.*
2. **Optionale Ports auf allen Boards.** `LED_debug`, `USB_Tx`, `USB_Rx` und `debug` stehen jetzt
   in jeder Portliste; wo der Pin nicht existiert, steht `VIRTUAL_PIN` in der `.qsf`. Kostet
   zwischen 0 und 22 LE je Variante.

Der Rest ist Umbau ohne Wirkung, jeweils einzeln durch `check.ps1 -Fit` gegen die
`.20`-Zahlen abgesichert: Packages statt Konstanten, `R5101`-Portliste, interne Display-Signale,
ROM-Block über `ROM_COUNT`, Monitor über `HAS_MONITOR`, generierte `.qsf`.

### 3b. Nachgezogen vor der Auslieferung: 7-stellige Displays und `is_sys3`

Beides kam nach dem eigentlichen `.22`-Umbau dazu, noch bevor `.22` in `bin/` liegt – es
gehört deshalb in `.22` und nicht in eine eigene Nummer.

5. **Die Bootmeldung kann jetzt 6- *und* 7-stellige Player-Displays.** Bisher lag sie fest
   auf der 6-stelligen Strobe-Belegung; auf Geräten mit 7-stelligen Displays stand jede
   Stelle eine Position daneben, und die Optionen landeten statt auf der Credit-Anzeige auf
   den rechten Stellen von Player 1 und 2. `boot_message` bekommt den Eingang
   `seven_digit`, die sechs Zeichen rücken dann zwei Strobes nach rechts (rechtsbündig,
   linke Stelle dunkel) und die vier Statusziffern gehen auf Strobe 0 und 8, zwei je
   Nibble. Woher der Displaytyp kommt: neue Tabelle in `rtl/common/game_pkg.vhd`, Spiel
   16–31 (Algar, Alien Poker, alle SYS7) ist 7-stellig. Belegung, Quellen und die
   Spielliste stehen in **`docs/display_layout.md`**.

6. **FIX `is_sys3`.** `top/WillFA7.vhd` verglich `game_select <= "001000"`, also den
   **rohen DIP-Wert** statt der Spielnummer. Da die DIPs active low sind, hat Spiel 0–8
   `game_select` = 63–55; die Bedingung traf für kein existierendes Spiel zu. `is_sys3` war
   seit `.16` konstant `'0'`, damit war „Fix 3" aus `docs/CHANGES_v3.16.md` (kein Memory
   Protect bei SYS3/4) wirkungslos, und auf der S-Platine kam der Sound nie von den
   Solenoiden 9–13. Der Kommentar in `CHANGES_v3.16.md` hat genau diese Prüfung erbeten.
   Beide Ableitungen laufen jetzt über `game_no = not game_select` und `game_pkg`.
   **Achtung: das schaltet zwei Pfade erstmals scharf** – bei Spiel 0–8 ist der
   CMOS-Schreibschutz `$0180-$01FF` aus, und die S-Platine nimmt dort die
   Solenoid-Soundquelle.

7. **Ein SD-Kartenformat für alle, CRC-Prüfung überall.** Bis `.21` gab es drei Formate:
   10 KByte ab 5800h (Cyclone II), 12 KByte ab 5000h (die übrigen) und 64 KByte mit CRC16
   (WillFA7S). Seit `.22` gilt überall das dritte – 128 Sektoren je Spiel ab Sektor 660,
   MPU-ROMs in den ersten 12 KByte, Soundkarten-ROMs bis 32 KByte, erwartete Prüfsumme auf
   `0xFFFE/0xFFFF`. Im Top-Level sind `Slot_Sectors`, `Read_Bytes` und `CRC_Bytes` damit
   Konstanten statt Ableitungen aus `HAS_SOUND`; `Check_CRC` hängt an der neuen
   Variantenkonstante `SD_CHECK_CRC`. Die sechs 2K-Fenster sind auf jeder Variante dieselben,
   ein Board mit `ROM_COUNT = 5` lässt Fenster 0 nur liegen – **genau das** macht die alte
   Cyclone-II-Karte unbrauchbar. Die beiden Prüfsummen stehen jetzt auf jeder Variante auf
   `display3`/`display4`; das Build-Datum weicht dafür.

   Kosten: +53 bis +92 LE (Cyclone II 4312 → **4404 von 4608**, passt mit 204 LE Rest), und
   rund **1 Sekunde mehr Bootzeit**, weil für die CRC der ganze 64-KByte-Slot gelesen wird.
   `s_cyclone_iv_v4` ist auf LE und Slack **stellengenau unverändert** – die Variante las
   dieses Format schon, was die Umstellung am besten absichert.

   Rückfallebene, falls einer Variante die LE ausgehen: `SD_CHECK_CRC = false`. Dieselbe
   Karte, Leseende nach 12 KByte, keine Fehlererkennung, Build-Datum bleibt auf `display3`.
   Wird derzeit von keiner Variante gebraucht.

   Nebenwirkung auf den Kartensatz: die Standardkarte hat auf Slot 31 jetzt **Star Light**
   statt WildTexas – so, wie `docs/switch_masks.md`, `docs/switch_matrix/` und beide Manuals
   es ohnehin seit jeher beschreiben. Karten erzeugt ab sofort
   `N:\Projekte\WillFA7\SD image WillFA7 (roms)\make_sd.bat`.

   Offen: `rtl/sound/crc16_ccitt.vhd` liegt weiter unter `rtl/sound/`, obwohl es jetzt in
   jedem Build steckt. Verschieben nach `rtl/common/` wäre folgerichtig, ist aber ein Move
   und braucht eine ausdrückliche Freigabe.

### Zwei Befunde aus dem Umbau, die man wissen sollte

- **Quartus löst Entity-Referenzen auch im *nicht* genommenen `generate`-Zweig auf.** Ohne die
  drei `rtl/serial_api/`-Dateien in der Dateiliste bricht jede Variante ohne Monitor mit
  `Error (10481)` ab. Deshalb stehen sie in **jeder** `.qsf`, obwohl nur `cyclone_iv_v3` sie
  instanziert. Synthetisiert wird davon nichts – nachgemessen, die LE-Zahlen bleiben gleich.
- **Quartus 13.0sp1 kann alles, was hier gebraucht wird**: Packages über Dateigrenzen,
  `if <konstante> generate`, `VIRTUAL_PIN`. Nur `else generate` nicht – das ist VHDL-2008.

## 4. Bekannte Defekte

**Erledigt in Etappe 1 (27.07.2026):**

- ~~IV_v4: Header v3.19, Anzeige 3.18~~ – seit `.21` strukturell unmöglich, die Version steht
  nur noch an einer Stelle.
- ~~Versionskollision Cyclone10 / dev_open~~ – dev_open hat Board-ID 5.
- ~~`sw_debounce.vhd`-Fork~~ – die IV_v4-Fassung gilt, der Lockout-Stand liegt in `archive/`.
- ~~Cyclone_II `SPECIAL1..6` mit `i_Rst_L => '1'`~~ – auf `reset_l` angeglichen.

**Erledigt in Etappe 2:**

- ~~vier Kopien von `lib_common`~~ – ein `rtl/common/`.
- ~~fünf handgepflegte `.qsf`~~ – generiert aus `device.tcl` + `pins.tcl` + Dateilisten.
- ~~`.qip`-Pfade der S-Variante zeigten ins Leere~~ – aufgelöst.
- ~~`init_file` der `R5101.vhd` war projektverzeichnisrelativ~~ – jetzt explizit
  `../../rtl/common/cmos_256_0Fh.hex`.

**Erledigt in `.22` (02.08.2026):**

- ~~`s_cyclone_iv_v4` steht auf Funktionsstand `.03` mit eigenem Top-Level und `local/`~~ –
  aufgelöst, die Variante ist jetzt eine normale Ausprägung des gemeinsamen Baums und aktiv.
- ~~`rtl/sound/SD_Card.vhd` und `SPI_Master.vhd` sind ein alter Fork~~ – zusammengeführt.
- ~~`variants/cyclone_ii/WillFA7.sdc` ist eine von Quartus 13 generierte Datei~~ – ist sie
  immer noch, aber jetzt bewusst und kommentiert von Hand nachgezogen (Abschnitt 3a).

**Erledigt am 04.08.2026:**

- ~~die unfertige Cyclone-10-Fassung der Soundplatine mit eigenem Top-Level und `local/`~~ –
  aufgegeben und aus dem Repo entfernt, zusammen mit `rtl/cyclone_10_s/`. Sie hat nie gebaut
  (`Error (10349)` auf `Audio_O`) und hatte null Pin-Zuweisungen. Damit gibt es keine ruhende
  und keine handgepflegte Variante mehr.

**Offen:**

1. **Die Pins PIN_26/27/73 der Cyclone-II-Platine** sollten gegen den Schaltplan geprüft
   werden – 1.21 hat sie getrieben (Abschnitt 3a).
2. **Cyclone II bei 98 %** (4525 von 4608, 286 von 288 LABs, seit dem Flash-Rückfall am
   21.10.2026; die CRC-Prüfung ist seit x.30 aus) – **voll**. Der nächste Funktionszuwachs
   passt dort nur, wenn er per `variant_pkg` weggeneriert wird. Der erste Versuch mit
   `Flash_ROM` v01 scheiterte an einem LAB (289 von 288).
3. Die `.sdc` von `cyclone_ii` ist eine von Quartus 13 **generierte** Datei, nicht der
   handgeschriebene Satz der anderen. Funktioniert, ist aber ein Fremdkörper – und seit `.22`
   einer, an dem von Hand nachgezogen werden muss (Abschnitt 3a).

## 5. Hardware-Teststand

**Kein Board ist auf `.21` oder `.22` bestätigt getestet.** Der letzte in Hardware getestete
Stand ist **3.20** auf der Cyclone-IV-v4-Platine.

**21.10.2026, 1.30 (Cyclone II), Teiltest bestanden:** Boot aus dem Flash ohne SD-Karte,
Spiel **17** (Alien Poker), mit `willfa7_v130_roms.jic`. Damit belegt: der ASMI-Block liest,
der Bitstream liegt nach dem Brennen der ROM-`.jic` bei 0 (das Board bootet), die
Slot-Adresse oberhalb von Spiel 0 stimmt (030000h + 17 × 2800h), und die Bit-Reihenfolge
der ROM-Daten ist richtig (siehe Flash-Abschnitt unten). **Nicht** geprüft: Boot mit Karte,
Fehler 8 mit der ROM-freien `.pof`, eine zweite Spielnummer, alle übrigen Punkte der Liste.
Die übrigen Boards sind auf x.30 weiterhin ungetestet.

**x.31 ist erfolgreich getestet** (Rückmeldung Ralf, 11.12.2026; Board und Spiele nicht
notiert). Prüfpunkte waren: Hot Tip / Lucky Seven im Tempo wie PinMAME, Contact und Alien Poker
unverändert.

**12.12.2026, 1.31 (Cyclone II), Schreibtisch:** `willfa7_v131_roms.pof` (ROMs im EPCS4,
per AS gebrannt) brennt nach dem Umbau von `scripts\jic_to_pof.ps1` fehlerfrei, das Board
bootet und zeigt den Default-Highscore im Wechsel mit `000000`. Beim Aufbuchen fror die
Anzeige zunächst ein – ebenso mit `WillFA7_v130.pof` –, nach einem Boot mit **NVRAM-Init
(DIP1)** lief das Spiel normal. Ursache also der alte CMOS-Inhalt im EEPROM, kein Fehler im
FPGA. Merkregel: friert ein Spiel nach Board-, Versions- oder Spielwechsel ein, zuerst
NVRAM-Init. Test im Gerät steht aus. **Nachtrag:** dieser Boot lief über die SD-Karte – die
ROMs ab 030000h waren gar nicht im Flash (siehe 14.12.).

**14.12.2026, 1.31 (Cyclone II), Boot ohne SD-Karte:** mit der `willfa7_v131_roms.pof` vom
12.12. blinkte ohne Karte die SD-Error-LED (Fehler 8, Flash leer). Ursache: der Programmer
brennt per AS nur den Bereich, den `Page_0` in Paket 26 beschreibt, und der endete mit dem
Bitstream bei 0x026A0F. `scripts\jic_to_pof.ps1` setzt die Seite jetzt über das ganze EPCS4;
mit dieser `.pof` startet das Board ohne Karte aus dem Flash.

**Der Test der WillFA7S läuft seit 02.08.2026.** Das Ergebnis gehört hierher, in diesen
Abschnitt – mit Datum, Spiel und Fundstelle.

### Für jedes Board

- **Bootanzeige** zeigt `x.30` – zugleich der Beweis, dass `variant_pkg` und `version_pkg` greifen.
- **SD-Boot (x.30)**: Spiel startet normal mit einer Karte von `make_sd.bat` (Image-Version 4)
  **und** mit einer alten x.20-Cyclone-IV-Karte. Ein Spiel **oberhalb von Slot 0** ist Pflicht:
  nur daran fällt auf, ob die 24 Sektoren richtig gerechnet werden. Bei `cyclone_ii` zusätzlich
  der Beweis, dass die ersten 2 KByte des Slots übersprungen werden – mit derselben Karte.
- **Keine CRC mehr**: `display3`/`display4` zeigen das Build-Datum.
- **Blanking**: `LED_active` führt ausschließlich `blanking`, kein Einbruch ~6 s nach Boot
  und bei EEprom-Save.
- **DIP4** ON = 250 µs Spezialsolenoid-Entprellung, OFF = 57 µs.
- **DIP5** ON = Switch-Debouncer, OFF = `.17`-Verhalten.
- **Bootmeldung auf einem 6-stelligen Gerät** (Spiel 0–15): unverändert gegenüber `.21`,
  Optionen auf der Credit-Anzeige. Das ist der Regressionstest der Umstellung.
- **Bootmeldung auf einem 7-stelligen Gerät** (Spiel 18–31, z. B. Black Knight): Version,
  Spielnummer, Kennung und Bootphase stehen rechtsbündig in den vier Player-Displays, die
  **linke** Stelle bleibt dunkel; die Optionen stehen auf der Credit-Anzeige, nicht am
  rechten Rand von Player 1 und 2. Siehe `docs/display_layout.md`.
- **Algar (16) und Alien Poker (17)** – der einzige unsichere Punkt der Tabelle. PinMAME
  führt beide als 7-stellig, sie sind es laut Handbuch-Typ `SYS6A` auch. Wenn die
  Bootmeldung dort verschoben steht, ist das Gerät 6-stellig und `DISP_7DIGIT` in
  `rtl/common/game_pkg.vhd` bekommt an Position 16/17 eine `0`. Ergebnis in
  `docs/display_layout.md` nachtragen.
- **SYS3/4-Spiel (0–8), neu scharf durch den `is_sys3`-Fix**: Einstellungen lassen sich
  speichern, ohne dass die Münztür offen sein muss (Memory Protect ist dort aus). Vorher
  war `is_sys3` konstant `'0'`, der Schutz also auch bei SYS3/4 aktiv.

### Zusätzlich für `6.22` (WillFA7S, die Soundkarten-Platine)

Diese Variante macht den größten Sprung – von `.03` auf `.22` – und ist noch nie in Hardware
gelaufen. Die vollständige Liste steht in `docs/soundcard_variant.md`; das Wichtigste:

- **SD-Karte Image-Version 4**: MPU-ROMs ab Sektor 660, Sound-ROMs ab Sektor 1428. **Sound
  ist hier der Prüfpunkt des zweiten Lesedurchgangs** – fehlt er oder klingt ein Spiel nach dem
  falschen Spiel, stimmt die Sound-Sektorrechnung nicht. Mit einer x.20-Karte (ohne
  Soundbereich) startet das Spiel, der Sound aber nicht.
- **Sound und Sprache** spielen. **Sprache ist der eigentliche Prüfpunkt:** bis `.22` lag der
  CVSD-Dekoder auf zwei Fehlern (kein Filterabfall, unipolarer Integrator) und sein DAC lief mit
  763 Hz effektiver Abtastrate auf `SB_Speech` – einem Pin, der gar nicht am Verstärker hängt.
  Seit `.22` sind Sound und Sprache gemischt und gehen zusammen über `SB_Sound`. Sprache muss
  also überhaupt erst einmal zu hören und dann verständlich sein.
- **Sound und Sprache gleichzeitig** dürfen nicht verzerren – der Mixer begrenzt auf ±512.
  Auch das Lautstärkeverhältnis der beiden beurteilen (fest 1:1, entspricht R8 in Mittelstellung).
- **Ein Spiel prüfen, das bisher ohne erkennbaren Sprachgrund auffällig war** – der
  Soundkarten-RAM wurde bis `.22` bei jedem Schreibzugriff der Sound-CPU mitbeschrieben.
- **Sound-Quelle folgt jetzt automatisch der Spielnummer** (`is_sys3`) statt dem DIP
  `sb_option(3)`. Je ein SYS3/4- und ein SYS6/7-Spiel prüfen. **Das ist erst seit dem
  `is_sys3`-Fix wirklich so** (Abschnitt 3b) – vorher war die Ableitung konstant `'0'` und
  damit für jedes Spiel die SYS6/7-Quelle.
- **Soundtest** über `SB_Test` durchsteppbar (`Diag_SW` weiter, `Enter_SW` spielen), Display
  übernimmt, Diag-NMI bleibt dabei gesperrt. Auf einem 7-stelligen Gerät muss die
  Soundnummer im **Player-Display** stehen, nicht auf der Credit-Anzeige – der Soundtest
  hat seine eigene `boot_message`-Instanz und bekommt denselben Displaytyp.
- **S5 Dip für Dip durchprobieren.** Nur Dip1 ON muss Chimes geben und in der Statusanzeige
  `01` zeigen, nur Dip2 ON die Sprache freigeben und `02` zeigen, nur Dip4 ON den eingebauten
  Soundtest auf `SB_Test` legen und `08`. Bis kurz vor `.22` waren diese Zuordnungen gespiegelt
  (Chimes lagen auf Dip4), weil `WISOF.SB_Opt` absteigend deklariert ist und die Verbindung des
  ganzen Arrays positionsweise zugeordnet wird – Quartus warnt dabei nicht.
- **DIPs wirken erst nach Neustart** – die 4×4-Matrix wird nur einmal gelesen.

### Zusätzlich: ROMs aus dem Konfigurationsflash (`HAS_FLASH_ROM`, alle Boards)

Neu seit 16.10.2026 auf `s_cyclone_iv_v4`, seit 21.10.2026 auch auf `cyclone_iv_v3`,
`cyclone_iv_v4`, `cyclone_10`, `cyclone_iv_dev_open` und `cyclone_ii` – **vor** dem
Hardwaretest auf der WillFA7S nachgezogen. Auf `cyclone_ii` zusätzlich prüfen: der ASMI-Block
liest überhaupt (sonst Fehler 8 trotz gebrannter `willfa7_v130_roms.jic`), und das Board bootet
nach dem Brennen der ROM-`.jic` noch – das zeigt, dass der Bitstream bei 0 liegt. Die Punkte gelten also für jedes dieser Boards; auf denen ohne
Soundkarte entfällt die Sound-Prüfung. Bei `cyclone_iv_dev_open` ist das EPCS16 nur aus der
`.cof` übernommen – sitzt dort ein kleineres Flash, läuft die `*_roms.jic` nicht.
Vorgehen: `CLAUDE.md`, Abschnitt „Konfigurationsflash".

- **Mit SD-Karte**: bootet wie bisher, Prüfsummen auf `display3`/`display4`. Das Flash darf
  dabei nichts ändern.
- **Ohne Karte, `willfa7_roms.jic` gebrannt**: nach ca. 1,3 s Bootversuch der Karte startet
  das Spiel aus dem Flash; `display3`/`display4` zeigen das Build-Datum. **Mindestens zwei
  Spielnummern**, eine davon oberhalb von 0 – nur daran fällt eine falsche Slot-Adresse auf.
  Sound und Sprache mitprüfen (die Sound-ROMs kommen aus denselben 32 KByte).
- **Ohne Karte, nur die Release-`.jic`** (kein ROM im Flash): Ziffer `8` vorn auf
  `error_disp4`, Blinkcode 8, kein startendes Spiel.
- **Karte da, aber kaputt** (Fehler 5 oder 6): **kein** Rückfall auf das Flash. Fehler 7
  gibt es seit x.30 nicht mehr (keine CRC).
- **Programmer „Verify"** nach dem Brennen von `willfa7_roms.jic` ohne Fehler.
- **Bit-Reihenfolge – auf Cyclone II am 21.10.2026 bestätigt richtig** (Spiel 17 startet
  aus dem Flash). Auf den EPCS16-Boards ist es dieselbe `.jic`-Aufbereitung und derselbe
  `Flash_ROM`, nur über Pins statt ASMI-Block; dort gilt es als wahrscheinlich, nicht als
  geprüft. Ursprüngliche Überlegung: Die `.jic`
  enthält den Bitstream wie die `.rbf` und die ROM-Daten bitgespiegelt – beides wird also
  gleich behandelt, und `Flash_ROM` liest MSB first, wie das Flash sendet. Startet das Spiel
  aus dem Flash trotzdem nicht (Fehler 8 trotz gebrannter ROMs, oder wirres Verhalten),
  sind die Bits je Byte vertauscht: dann in `Flash_ROM.vhd` `data_rom` gespiegelt übernehmen.

### Zusätzlich für `1.22` (Cyclone II)

- **Vier Pins sind frei geworden.** 1.21 trieb PIN_26, PIN_27 und PIN_73; die neue Hülle tut das
  nicht mehr. Falls dort etwas angeschlossen ist, ändert sich das Verhalten – gegen den
  Schaltplan prüfen.
- **Timing**: die `.sdc` wurde von Hand auf die neue Hierarchie gezogen. Wenn eine Constraint
  nicht mehr trifft, verwirft Quartus sie stumm; die Absicherung ist der Slack gegen
  `scripts/baseline.csv`, und der stimmt.
- Weiter gültig aus `.21`: Cyclone II läuft auf `cpu68` v0.85 – DAA-abhängige Anzeigen
  (Punktestände, BCD-Arithmetik) und NMI-Verhalten prüfen. Die `SPECIAL1..6` hängen seit `.20`
  an `reset_l`: beim Reset müssen laufende Spezialsolenoid-Pulse sofort abfallen, und ein Reset
  darf keine Solenoide auslösen.

### Nach dem Test

**Bestanden:**

```powershell
scripts\release.ps1
```

Ohne `-Note` – der `.22`-Eintrag in `bin/changelog.txt` ist bereits ausformuliert, ein
zusätzliches `-Note` hängt nur eine zweite, kürzere Zeile an. `release.ps1` legt die Binaries
unter `bin/` ab und erzeugt dabei `bin/WillFA7S/`. Danach oben in diesem Abschnitt den
Teststand nachtragen und in `PROJECT.md` das Feld `release:` auf `3.22` setzen.

**Nicht bestanden:** Befund hier eintragen, `bin/` unangetastet lassen. Die drei
wahrscheinlichsten Stellen bei Sound-Auffälligkeiten:

| Symptom | Wo zuerst schauen |
|---|---|
| Sprache verzerrt oder zu leise/laut gegenüber dem Sound | die Skalierung im Mixer, `rtl/sound/WISOF.vhd` – `sound_s` und `speech_s` sind fest 1:1 |
| Sprache kratzt oder setzt aus | `dig55516`/`clk55516` kreuzen unsynchronisiert von `cpu_clk` nach `clk_50`; zwei `Cross_Slow_To_Fast_Clock` wären der nächste Schritt, siehe `docs/soundcard_variant.md` Abschnitt 11 |
| ein Spiel spielt falsche Sounds | erst prüfen, ob es eines der fünf aus `docs/soundcard_variant.md` Abschnitt 14 ist (World Cup, Contact, Disco Fever, Phoenix, Warlok) – die sind bekannt unvollständig |

Bei Auffälligkeiten, die *nichts* mit Sound zu tun haben, gilt weiter der globale Notausgang:
**DIP5 OFF** schaltet den Switch-Debouncer ab und stellt `.17`-Verhalten her.
