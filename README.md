# Pi Display Lab

Pi Display Lab er et lite læringsprosjekt for Raspberry Pi 2B+. Python samler
status fra Pi-en, gjør den om til én ryddig JSON-melding og viser meldingen som
en emulert **480 × 320 TFT-skjerm** i nettleseren.

Første versjon bruker enkel polling hvert sekund. Det er bevisst valgt i stedet
for WebSocket: løsningen blir mindre, lettere å forstå og stabil på en eldre Pi.
Web og DeskDisplay har hver sin presentasjon av de samme systembegrepene. Web
bruker `DashboardState`, mens DeskDisplay kobler sikkert til controllerens
cluster-gateway. Controlleren samler status fra seg selv og de registrerte
workerne, slik at ESP32-en bare trenger én TLS-forbindelse.

## Én meny for administrasjon

På controlleren trenger du bare denne kommandoen fra prosjektmappen:

```bash
python3 meny.py
```

- **Konfigurasjon:** Spotify, Garmin/kalendere, legge til eller fjerne clusternoder,
  endre nettverksinnstillinger og førstegangsoppsett.
- **Vedlikehold:** programoppdatering, skjermoppdatering, pakkevedlikehold på valgte
  workers, kalendersynk og reinstallasjon/reparasjon.
- **Status og feilsøking:** lokalt oppsett, clusterkontroll, tjenestestatus og logger.

Kjør menyen som vanlig controller-bruker, uten `sudo`. Handlingene bruker de
eksisterende skriptene og ber om sudo eller bekreftelse når det trengs. Menyen
krever ingen ekstra Python-pakker og kan åpnes før førstegangsinstallasjon.
Velg **Konfigurasjon → Cluster-oppsett / førstegangsinstallasjon** på en ny Pi.
Ved worker-vedlikehold velger du noder fra en nummerert liste; skriv `a` for alle.
Etter programoppdatering lastes menyen på nytt fra den hentede versjonen. Hvis ny
kode ble hentet før en feil eller et avbrudd, beholdes feilmeldingen til du trykker
Enter; deretter lastes menyen på nytt også i dette tilfellet.

Spotify-oppsettet kan kjøres fra den vanlige terminalen på controlleren:

```bash
cd ~/Pi-display-lab
python3 meny.py
```

Velg **Konfigurasjon → Koble til / fornye Spotify** og følg instruksjonene for
å lime inn returadressen fra nettleseren. Se
[Spotify-oppsettet](deskdisplay/docs/spotify.md) for detaljer.
Direkte skriptkommandoer nedenfor kan fortsatt brukes ved avansert arbeid.

## DeskDisplay-firmware

Home viser siste aktivitet til venstre og neste sju treningsdager til høyre.
Kortene åpner henholdsvis aktivitetsdetaljene og ukeoversikten direkte. Naviger
med Menu-knappen, sveip opp på Home eller ned på Menu, og trykk på sammendragene
for Cluster, kalender og trening.

På Alarm-siden prøver «Test alarm» valgt blinkestil i 30 sekunder (trykk på
skjermen for å stoppe) uten å deaktivere en engangsalarm eller endre tidspunktet.
Et nytt tidspunkt eller ny aktivering kan utløse en alarm igjen samme dag.
Trykk på time/minutt eller «Set hour»/«Set minute» for talltastatur. Verdien
lagres først med «Save»; «Cancel» beholder den gamle innstillingen.

Dette er også hovedlageret for DeskDisplay-firmwareprosjektet. Den eksisterende
Pi Display Lab-strukturen ligger fortsatt i repository-roten; firmwareprosjektet
ligger separat under `deskdisplay/`.

Bygg firmware fra prosjektmappen:

```bash
cd deskdisplay
pio run -e guition-4848s040
```

De valgfrie Wi-Fi-, BLE-, Wi-Fi+BLE- og secure-miljøene er definert i
`deskdisplay/platformio.ini`. Ikke legg PSK-er, lokale credentials,
PlatformIO-buildfiler eller firmware-backuper i Git.

Når clusteret er installert på controlleren, kan displayet settes opp fra en
PC der displayet er tilkoblet med
`bash scripts/provision-deskdisplay.sh --port /dev/serial/by-id/...`
og `--controller-ssh`. Skriptet henter PSK sikkert fra controlleren, flasher
secure-firmware og legger nøkkelen/controller-adressen i displayets lokale NVS.
Når disse innstillingene er lagret, starter secure-firmware automatisk Wi-Fi og
TLS-forbindelsen etter hver omstart. Uten lagrede credentials forblir radioen
av.
Se
`deskdisplay/docs/one-pi-telemetry-service.md` for Wi-Fi- og `--display-no-flash`
alternativer.

## Dette får du

- **Home:** klokke, CPU-bruk, CPU-temperatur, RAM, CPU-frekvens, strupestatus
  og nettverksstatus.
- **Cluster:** ekte Pi-noder samt kø, aktive primtalls- og Monte Carlo-jobber,
  workers og resultathistorikk fra den separate coordinator-tjenesten.
- **Nerd:** Monte Carlo-estimat av pi med levende sirkelgrafikk for treff og bom.
- **Training:** kommende økter fra Garmins offisielle publiserte kalender.
- **Calendar:** samler valgfritt flere private ICS-kalendere på controlleren.
- **Spotify:** valgfri låt-/artist-/enhetsvisning og spill/pause, neste/forrige
  på DeskDisplay. Krever Premium og kontotilkobling på controlleren med PKCE.
  Se [Spotify-oppsett](deskdisplay/docs/spotify.md).
- **Alarm:** avslått som standard. Trykk alarmfeltet øverst på klokkeskjermen
  for å stille en daglig påminnelse. Juster timer/minutter, slå den på og trykk
  Home. Ved tidspunktet blinker skjermen i 30 sekunder med hvitt lys, eller
  rødt i nattmodus. Velg engangsalarm eller gjentakelse hver dag, og fullskjermblink
  eller blinkende klokketall. Trykk hvor som helst for å stoppe den. Innstillingene
  lagres lokalt på displayet; alarmen krever gyldig klokketid fra nettverket.
- **Developer controls:** permanent nodestatus, valg av clusterkapasitet og
  oppstart av Monte Carlo- og primtallsbatcher på workerne.
- **Mock-modus:** test API-et uten Raspberry Pi.

## Slik henger delene sammen

```text
Andre Pi-er → node_agent.py → heartbeat-API → NodeRegistry ─┐
                                                            │
Workers ← HTTPS GET /job ─ Cluster coordinator ─ statuscache ┤
    └─ prime_count / monte_carlo ─ POST /result              ▼
SystemMonitor ─────────────────────────────────────── DashboardState
                                                       (én felles state)
             │
             ▼
       Controller API → local gateway → TLS → DeskDisplay
```

Kort forklart:

- **Controller API** er Python-programmet som måler, lagrer node-heartbeats
  og leverer status lokalt til gatewayen. Det har ikke lenger en nettside.
- **DeskDisplay** tegner skjermbildene selv fra status sendt over TLS.

Forretningslogikken ligger på controlleren; displayet får kompakt status via
gatewayen og tegner skjermbildene selv.

## Start på Raspberry Pi OS Lite

Disse stegene gjøres én gang etter at mappen `Pi-display-lab` er kopiert til
Pi-en, for eksempel til `/home/pi/Pi-display-lab`.

1. Logg inn på Pi-en via tastatur/skjerm eller SSH.

2. Installer Python og støtte for virtuelle miljøer:

   ```bash
   sudo apt update
   sudo apt install -y python3 python3-venv
   ```

3. Gå til prosjektmappen:

   ```bash
   cd ~/Pi-display-lab
   ```

4. Lag et isolert Python-miljø. Dette holder prosjektets pakker adskilt fra
   resten av Raspberry Pi OS:

   ```bash
   python3 -m venv .venv
   ```

5. Aktiver miljøet og installer Flask:

   ```bash
   source .venv/bin/activate
   python -m pip install -r requirements.txt
   ```

6. Start appen:

   ```bash
   python app.py
   ```

Det er hele startkommandoen etter oppsettet. La terminalvinduet stå åpent mens
appen kjører. Stopp den senere med `Ctrl+C`.

Neste gang holder dette:

```bash
cd ~/Pi-display-lab
source .venv/bin/activate
python app.py
```

## Kjør automatisk og oppdater senere

Når `.venv` og pakkene er installert, kan systemd-tjenesten opprettes automatisk:

```bash
cd ~/Pi-display-lab
bash scripts/install-service.sh
```

Skriptet bruker brukeren og prosjektstien du faktisk kjører det fra. Det starter
appen nå og ved hver senere oppstart av Raspberry Pi-en.

Kontrollpanelet sjekker automatisk GitHub ved åpning og deretter hver halvtime
mens siden står åpen. Hvis en nyere commit finnes på `origin/main`, vises lokal
og ny versjon samt en lenke der du kan kontrollere endringen på GitHub. Sjekken
er bare lesende: nettleseren kan ikke installere kode eller starte tjenesten på
nytt.

Etter at vi har pushet en ny versjon til GitHub, oppdaterer du Pi-en med:

```bash
cd ~/Pi-display-lab
bash scripts/update.sh
```

Hvis den nye revisjonen bare inneholder funksjonelle endringer under
`deskdisplay/` (dokumentasjon og tester teller ikke), oppdager skriptet dette
automatisk og oppdaterer bare DeskDisplay. Du kan også velge denne korte veien
manuelt:

```bash
bash scripts/update.sh --display-only
```

Da hoppes controller- og worker-installasjonen over. Skriptet spør fortsatt om
displayet er koblet med USB (direkte flashing) eller skal oppdateres over OTA.
Ved USB på en worker hentes den eksakte committen først til workerens lokale
checkout, slik at firmwarekoden som bygges faktisk er den nye.
Ved OTA prøves workerne i konfigurert rekkefølge. En utilgjengelig eller belastet
worker hoppes over, slik at worker 2 kan bygge når worker 1 er opptatt. Bare
ferdig `firmware.bin` kopieres tilbake til controlleren. Når cluster-workers er
konfigurert, stopper skriptet hvis ingen er tilgjengelige i stedet for å starte
en svært treg fallback-bygging på controlleren. Lokal bygging brukes fortsatt i
oppsett uten workers. Etter byggingen viser skriptet OTA-fremdrift og avslutter
ikke med suksess før displayet har mottatt hele firmwaren, startet på nytt og
etablert en ny TLS-forbindelse. Standardgrensen er 15 minutter og kan ved behov
endres med miljøvariabelen `PI_DISPLAY_OTA_TIMEOUT`.
Hvis firmware allerede er klargjort, men gateway-installasjonen feiler, kan
`bash scripts/stage-deskdisplay-ota.sh --resume-staged` gjenbruke den private
firmwarefilen uten en ny worker-bygging. Bruk dette bare for samme avbrutte
oppdatering; vanlig `update.sh` bygger en ny firmware.

Eldre firmware mottar 96-byte OTA-blokker. Den første oppgraderingen til den
nye protokollen bruker derfor fortsatt den kompatible, langsomme overføringen.
Etter bekreftet levering markerer controlleren lokalt at displayet støtter
4 KiB-blokker; senere OTA-er går fra omtrent 10 000 til rundt 235 kvitterte
blokker for en firmware på cirka 960 KiB. Hvis hurtigmodus feiler, fjernes
markeringen automatisk og neste forsøk bruker 96-byte kompatibilitetsmodus.

DeskDisplay starter på en klokkeside med dato, antall noder på nett av totalt
antall noder, og snarveier til Cluster,
Training, Calendar og System. Wi-Fi styres automatisk og vises, sammen med
ESP32-minne, uptime, signalstyrke og TLS-status, under System. Touch-testen er
ikke del av den normale navigasjonen. Offline-noder viser N/A i stedet for
gamle CPU-, RAM- og temperaturverdier. Training viser de neste syv dagene, med
Garmin-økt på planlagte dager og «Rest / no workout» når kalenderfeeden ikke
inneholder en økt. Økter kan åpnes for detaljene Garmin faktisk har publisert.
Calendar viser de tre neste hendelsene på tvers av de konfigurerte
kalenderkildene. Begge mottar bare et normalisert datasett over den eksisterende
TLS-forbindelsen.

System-siden har en lysstyrkeslider fra 25 til 100 prosent. Verdien lagres når
fingeren slippes og gjenbrukes etter omstart. Baklyset styres med Arduino-kjernens
LEDC-baserte `analogWrite` ved 25 kHz som et forsøk på å unngå hørbar lyd fra
baklysdriveren. Lysstyrken varierer mellom skjermrevisjoner; 25 prosent beholdes
som nedre grense. Nattmodus kan også slås på der; den lagres lokalt og viser
Home-siden med røde tegn og mørke konturer på svart bakgrunn.

### Garmin og kalender

Garmin-oppsettet samler to valg: den offisielle
[Personal API](https://developer.garmin.com/gc-developer-program/personal/personal-api/)
for helse og utførte aktiviteter, og **Publish Calendar** i Garmin Connect Web
for kommende økter. Personal API har foreløpig ingen tilsvarende kalender for
planlagte økter, så ICS-adressen er fortsatt nyttig.

På skjermen åpner du **Menu → Garmin**. Fire sider viser inntil 23 verdier:
Body Battery, skritt, stress, hvilepuls og kalorier; søvntid, søvnscore,
dyp søvn, REM og HRV; vekt, VO2 maks, kondisjonsalder, SpO2, respirasjon og
intensitetsminutter; samt distanse, tid, tempo, puls, aerob treningseffekt og
belastning for siste aktivitet. Trykk på et målekort for å åpne en større graf
og se daterte målinger fra de siste sju kalenderdagene der data finnes.
Manglende målinger vises som `--`. Vekt bruker siste måling
innen sju dager, VO2 maks siste verdi innen 30 dager. Garmin-knappen
**Workouts** åpner den eksisterende visningen av kommende økter.
Fra **Last activity** på forsiden åpner **History** de siste fullførte øktene.
I en fullført aktivitet åpner **Charts** grafer for puls, tempo og høyde når
aktivitetsfila inneholder målingene. Controlleren henter inntil to nye
aktivitetsfiler per synkronisering, beholder grafpunktene lokalt og sender dem
til displayet. Eldre økter fylles derfor inn etter hvert.
**Laps** viser de første 20 registrerte rundene eller intervallene med
rundetid, distanse, tempo og snittpuls der data finnes.
**Map** viser et forenklet GPS-spor med start og mål. Under **Charts → More**
vises kadens og effekt hvis de ble registrert under økta.
Intensitetsminutter følger [Garmins vekting](https://support.garmin.com/en-GB/?faq=pNU9nnDzzGAHmEavp9rpY8),
der minutter med høy intensitet teller dobbelt.

Lag en personlig nøkkel i **Garmin Connect → Settings → Personal API** med
lesetilgang til dataene du ønsker å vise, og legg den inn skjult i
**Konfigurasjon → Garmin og kalender** i terminalmenyen. Garmin-nøkkelen har
valgt utløpstid og må da erstattes her. Tilgangstoken hentes og fornyes
automatisk; Garmin-passordet brukes ikke. Om klokken og kontoen faktisk
leverer hver datatype, avgjør hvilke verdier som kan vises. Dette er første
visningsversjon, og omfatter ikke alle feltene API-et tilbyr.

Vanlig kalender støtter én eller flere private ICS-adresser, for eksempel fra
Google Calendar eller iCloud. TimeTree avsluttet sitt integrasjons-API og kan
ikke eksportere eller automatisk speile egne hendelser ut til DeskDisplay. Hvis
TimeTree er den eneste kalenderkilden, skal Calendar derfor stå deaktivert i
stedet for å bruke ustabil nettsideskraping.

Første installasjon eller oppdatering spør én gang om integrasjonene. Valget
lagres i `/etc/pi-display-lab/integrations.json` med modus 0600 og gjenbrukes ved
senere oppdateringer. Kjør dette for å velge på nytt:

```bash
cd ~/Pi-display-lab
bash scripts/configure-integrations.sh --reset
```

Controlleren synkroniserer Garmin og kalenderne hvert 15. minutt. Private
API-svar og tilgangstoken mellomlagres med modus 0600 under
`/var/lib/pi-display-lab/integrations` i en katalog med modus 0700. Bare
oppsummerte verdier sendes videre til skjermen. Nøkkel, token, kalenderadresser
og cachedata skal aldri legges i Git. Ved nettfeil beholdes siste data og
skjermen varsler om forsinket synkronisering. HTTP 429 respekterer ventetiden
Garmin angir. Ved manglende API-tilgang kontrollerer du nøkkelens utløp og
valgte tilganger.

Skjermen trenger ny firmware for Garmin-siden. Velg skjermoppdatering med OTA
eller USB i vedlikeholdsmenyen etter programoppdateringen. Kalenderoppsettet
fra tidligere versjoner bevares; åpne konfigurasjonsmenyen for å legge til
API-nøkkelen. Diagnose uten å vise nøkkelen:

```bash
sudo journalctl -u pi-display-integrations.service -n 50 --no-pager
```

Oppdateringsskriptet:

- klassifiserer automatisk endringene og velger minste trygge oppdatering
- bruker en hurtigoppdatering for kjente runtime-/UI-endringer: eksakt Git-commit,
  omstart og verifisering, uten apt, pip, PKI eller credential-distribusjon
- oppdaterer Garmin- og kalenderpakkene på controlleren når
  `requirements-integrations.txt` endres. Det gir ingen worker-oppdatering i seg selv.
- bruker full oppdatering automatisk ved endringer i installasjon, dependencies,
  konfigurasjon, Ansible eller sikkerhetskode
- spør om full oppdatering når en ny eller ukjent fil ikke kan klassifiseres trygt
- støtter `--full` for eksplisitt reparasjon eller full reinstallasjon

Alle løp stopper ved lokale Git-endringer og henter bare med fast-forward.
Hurtigløpet oppdaterer workerne til controllerens eksakte commit, restarter
runtime-tjenestene og verifiserer clusteret. Full-løpet gjør i tillegg package-,
Python-, konfigurasjons-, PKI-, credential- og systemd-kontrollene fra
installasjonen. En oppdatering uten nye commits avslutter uten reinstallasjon;
`bash scripts/update.sh --full` kan brukes til eksplisitt reparasjon.

Dette er den eneste oppdateringsveien. Du bestemmer dermed selv når en kontrollert
GitHub-versjon skal installeres på Pi-en, og kommandoen må kjøres over SSH.
Hvis en eldre lokal config trenger TLS-migrering, stopper oppdateringen etter
trygg Git-oppdatering og ber deg kjøre `python3 scripts/setup-cluster.py`.

## Fra blank Raspberry Pi til fungerende cluster

Oppsettet har tre roller: **controlleren** er maskinen du starter veiviseren på,
**coordinatoren** er tjenesten som fordeler jobber, og **workerne** utfører dem.
Controlleren kjører dashboard og coordinator, men blir ikke selv compute-worker.

Clusteret kan ha **1–100 workers**. Antallet oppgis ved klargjøring; IP-adresser
eller vertsnavn kan skrives enkeltvis eller limes inn som en liste. Antall og
unikhet kontrolleres før nodene kontaktes. Inntil ti noder klargjøres eller
installeres samtidig, uavhengig av clusterets totale størrelse.

### Operativsystem og første tilgang

Controller og workers kan blande Raspberry Pi OS/Debian, Ubuntu og Fedora,
på ARM (aarch64/armv7l) og x86-64. De trenger systemd og henholdsvis apt eller
dnf. Controlleren trenger Python 3.11–3.14; workerne trenger Python 3.10–3.14
etter pakkeoppsettet. Workers med Python 3.14 krever Python 3.12–3.14 på
controlleren, slik at den kan kjøre Ansible 2.20/2.21. Kombinasjonen kontrolleres
før utrulling. Se også [Ansible sin støttematrise](https://docs.ansible.com/projects/ansible/latest/reference_appendices/release_and_maintenance.html#ansible-core-support-matrix).
Bruk for eksempel Debian 13, Ubuntu 24.04 eller Fedora som controller for et
blandet cluster med nyere Fedora-workers. Eldre systemer kan kreve OS-oppgradering.

Hver node må ha nettverk, SSH aktivert og en vanlig bruker med sudo-tilgang.
Brukernavnet skal være det samme på workerne; passordene kan være forskjellige.
For helt nye workers må enten passordinnlogging over SSH være tillatt eller
koordinatorens SSH-nøkkel allerede være installert. Worker-adressene må være
stabile, for eksempel med DHCP-reservasjoner. Ingen grafisk skjerm kreves.

Alt skal være på et betrodd labnett. SSH-nøkler brukes til administrasjon;
separate API-tokens og HTTPS brukes mellom tjenestene.

### Normal installasjon: én norsk veiviser

Hent repoet på controlleren. Installer Git først hvis det mangler (`sudo apt
install git` på Debian/Ubuntu/Pi OS eller `sudo dnf install git` på Fedora):

```bash
cd ~
git clone https://github.com/Geirgutt/Pi-display-lab.git
cd Pi-display-lab
bash scripts/setup-cluster.sh
```

### Privat GitHub-repo

Kjør `python3 meny.py` på controlleren og velg
**Konfigurasjon → GitHub deploy keys**. Du kan også kjøre:

```bash
bash scripts/setup-cluster.sh --github-deploy-keys
```

Gjør dette mens repoet er offentlig. Oppsettet bruker SSH-tilgangen i
clusterkonfigurasjonen for å generere én dedikert nøkkel på controlleren og
hver registrerte worker. Legg de offentlige nøklene som vises inn under
**Settings → Deploy keys → Add deploy key** på GitHub, én oppføring per
node. Bruk nodenavnet som tittel og la **Allow write access** stå av.
Privatnøkkelen blir på noden. [GitHub om deploy keys](https://docs.github.com/en/authentication/connecting-to-github-with-ssh/managing-deploy-keys)

Trykk Enter i oppsettet etter at nøklene er lagt til. Det sjekker at
GitHub godtar hver deploy key og at hver node kan hente `main` via SSH.
Først når alle testene har passert, bytter oppsettet eksisterende
checkouts til SSH. Ansible bruker controllerens `origin` når det
installerer eller oppdaterer workere. Kjør dette oppsettet igjen etter
at du registrerer nye workere som trenger GitHub-tilgang.

Når alle noder har hentet via SSH, kan repoet gjøres privat i GitHub
**Settings → Danger Zone → Change repository visibility**.

### Hva oppsettet gjør

Startskriptet oppdager operativsystem og arkitektur, viser manglende verktøy og
tilbyr å installere dem. Ansible får et eget `.ansible-venv`. Ansible og Core
oppdateres som et kompatibelt par, mens ferdigbygde systembiblioteker gjenbrukes
for å unngå tung kompilering på Raspberry Pi. Den tidligere
kommandoen `python3 scripts/setup-cluster.py` starter også denne flyten.

Oppsett og oppdatering kontrollerer at Ansible sin SSH-modul kan lastes.
Linux-workerne bruker eksplisitt `ansible.builtin.ssh`; valgfrie Windows-moduler
som WinRM er ikke et krav i denne kontrollen. Hvis en
lokal Python-cache gir `bad marshal data`, bygges den identifiserte cachefilen
i `.ansible-venv` på nytt og importen prøves igjen. Kildekode og systempakker
endres ikke av denne reparasjonen. Ved andre SSH-importfeil eller vedvarende feil
stopper kontrollen med detaljer. Kontrollen kan også kjøres separat etter at
en pågående installasjon er ferdig:

```bash
.ansible-venv/bin/python ansible_environment.py
```

Hvis en WinRM-advarsel peker på `bad marshal data` under systemets `chardet`,
kan Linux-installasjonen fortsatt bruke SSH. Systemfeilen bør repareres separat.
For akkurat en feil ved import av `chardet.jpcntx` på Raspberry Pi OS/Debian,
bygg bare den aktuelle cachefilen på nytt og kontroller importen:

```bash
sudo /usr/bin/python3 -m py_compile /usr/lib/python3/dist-packages/chardet/jpcntx.py
.ansible-venv/bin/python -c "import chardet; print('chardet OK')"
```

Dette endrer cachefilen, ikke kildekoden. Bruk filbanen i den faktiske feilen;
andre distribusjoner kan ha en annen plassering. Hvis importen fortsatt feiler,
må den nye feilmeldingen undersøkes før videre systemreparasjon.

Ansible bruker eksplisitt `/usr/bin/python3` på workerne, samme Python som
klargjøringen kontrollerer, slik at automatisk interpreter discovery ikke
velger en annen Python-installasjon senere.

Veiviseren hjelper deretter med:

1. Controller-adresse, SSH-bruker, antall workers og adresseliste.
2. Godkjenning av nye SSH-nøkkelavtrykk. Kjente endrede nøkler overskrives aldri.
3. Gjenbruk/opprettelse av SSH-nøkkel og installasjon av den offentlige nøkkelen
   på workerne. Eksisterende private nøkler og andre autoriserte nøkler beholdes.
   Automatisk opprettede clusternøkler har ingen passfrase og beskyttes med 0600.
4. Samlet innsamling av innloggingspassord og sudo-passord. Felles passord kan
   brukes, og veiviseren spør om innloggingspassordene også skal prøves til sudo.
5. Kontroll av OS, arkitektur og nodeidentitet, og installasjon av manglende
   worker-pakker over SSH, også når Python ennå ikke finnes på workeren.
6. Forslag til unike vertsnavn ved kollisjoner. Bruk IPv4-adresser for noder som
   skal få nytt vertsnavn, slik at SSH-adressen overlever navnebyttet.
7. Oppsummering og installasjon av tjenester, tokens og TLS-sertifikater.
   Aktiv firewalld/UFW på controlleren får et eget spørsmål om konkrete porter.
8. Kontroll av versjon, tjenester, TLS og kontakt med alle registrerte workers.

Klargjøring av verktøy, SSH og worker-pakker har egne bekreftelser før den
avsluttende tjenesteinstallasjonen. Ved avbrudd beholdes ferdige pakker og
SSH-nøkler, så veiviseren kan kjøres igjen. Eksisterende tokens og gyldig CA
bevares. Konfigurasjonen ligger i Git-ignorert `config.local.json`.

Controllerens sudo-tilgang holdes aktiv under oppsett og oppdatering. Passord
beholdes bare i minnet; SSH mottar dem via private pipes, og Ansible henter
sudo-passord fra en privat lokal socket som fjernes etter kjøringen. Passord
skrives ikke til config, miljøvariabler eller kommandolinjeargumenter.

### Legge til worker nummer tre – eller flere senere

Kjør samme veiviser på controlleren:

```bash
cd ~/Pi-display-lab
bash scripts/setup-cluster.sh
```

Velg **3. Legg til workers**, oppgi antall **nye** workers og adressene deres.
Med to eksisterende workers og én ny oppgir du `1` og bare den nye adressen.
De eksisterende nodene og innstillingene beholdes; du skal ikke registrere dem
på nytt. SSH og pakker klargjøres på de valgte nodene, og normalt installeres
bare de nye workerne. Hvis en eksisterende worker har en eldre kodeversjon,
spør veiviseren om også den skal oppdateres til controllerens versjon.
Etterpå kontrolleres hele clusteret. Samlet grense er fortsatt 100 workers.

Andre valg er verifisering, reinstallasjon, nettverksendringer og **6. Fjern
workers**. Velg nodene fra den nummererte listen og bekreft fjerningen. Minst
én worker må beholdes. Tilgangen til jobbkøen tilbakekalles, og statusmeldinger
fra de fjernede nodeidentitetene avvises. Du kan også velge å stoppe og deaktivere
worker- og node-agent-tjenestene på de fjernede maskinene. Utilgjengelige noder
kan fortsatt fjernes fra clusteret; tjenestene deres må da stoppes senere.
Prosjektfiler og andre tjenester slettes ikke. En node som legges til på nytt,
får nytt worker-token, og nodeidentiteten tillates igjen.
Ved mislykket tjenesteinstallasjon beholdes configen. Kjør veiviseren igjen og
velg reinstallasjon; eksisterende nøkler, pakker og sikkerhetsmateriale gjenbrukes.

Vanlige oppdateringer gjøres fortsatt med `bash scripts/update.sh`, som henter
siste Git-versjon selv. Gamle prototypefiler slettes aldri automatisk. En kjent
gammel coordinator på opptatt port tilbys stoppet etter egen bekreftelse;
ukjente prosesser stoppes ikke.

### Oppdater OS-pakker på workers

Kjør fra repoet på controlleren som vanlig bruker. Skriptet leser registrerte
workers og SSH-innstillinger fra `config.local.json`:

```bash
# Oppdater alle workers; skriptet spør om pakker også skal oppgraderes:
bash scripts/maintain-workers.sh

# Oppdater pakkelister og oppgrader uten spørsmål om oppgradering:
bash scripts/maintain-workers.sh --upgrade

# Oppdater bare pakkelistene (apt update / dnf makecache), uten spørsmål:
bash scripts/maintain-workers.sh --update-only

# Begrens til én eller flere registrerte workers:
bash scripts/maintain-workers.sh --upgrade --worker worker-01.example --worker worker-02.example

# Velg selv hvor mange workers som vedlikeholdes samtidig (standard: 3):
bash scripts/maintain-workers.sh --upgrade --parallel 5

# Vanlig linjelogg i stedet for terminalpanel:
bash scripts/maintain-workers.sh --upgrade --plain
```

Bruk nodenes adresser slik de står i `worker_hosts`. `--config FIL` velger en
annen controller-config. Uten modusflagg spør skriptet om du også vil oppgradere
OS-pakkene. Svar ja for å installere oppdateringer, eller nei/Enter for bare å
oppdatere pakkelistene. Sluttmeldingen viser hvilken handling som ble utført.
I et vanlig SSH-vindu oppdateres et fast terminalpanel med fremdriftslinje,
aktivt trinn, ventetid og tilgjengelige/gjenstående oppdateringer per worker.
Panelet viser fullførte trinn og noder; det måler ikke nedlastede byte eller
prosent av pakkeinstallasjonen. Ved liten terminal prioriteres aktive og feilede
workers; alle tas med i sluttrapporten. `--plain`, `TERM=dumb` og omdirigert
utdata gir vanlig linjelogg. Pakke- og feildetaljer skrives etter panelet.
Tilgjengelige pakker rapporteres med gammel og ny versjon. Etterpå sammenlignes faktisk
installerte versjoner, slik at nye og oppgraderte pakker vises sammen med
eventuelle gjenstående oppdateringer. Til slutt oppsummeres hver node med
pakkeantall, feil og behov for omstart.
Skriptet krever eksisterende SSH-nøkkelinnlogging,
godkjente SSH host keys og Ansible fra cluster-oppsettet. Sudo-passord spørres
om ved behov. Har flere workers felles sudo-passord, svar ja på spørsmålet om
felles passord og skriv det inn én gang. Bare noder som avviser det felles
passordet, får et eget passordspørsmål. Passord holdes i minnet og lagres ikke
i filer eller kommandolinjer.
Alle valgte noder kontrolleres for sudo og støttet OS før pakkeendringer.
Debian, Ubuntu og Raspberry Pi OS bruker apt; vanlig Fedora med DNF 4/5 bruker
`dnf makecache`, `dnf repoquery`, `dnf upgrade` og RPM-versjoner. Fedora Atomic
med rpm-ostree støttes ikke. DNF følger nodens pakkepolicy, inkludert eventuell
utskifting av foreldede pakker og opprydding i gamle kjerner; skriptet bruker
ikke `--allowerasing`, `autoremove` eller `distro-sync`.
Fedora sjekker omstart med `needs-restarting`. Hvis pluginen mangler eller
sjekken ikke kan tolkes, vises omstartsstatus som ukjent; ingen plugin installeres
automatisk. Ingen noder startes automatisk på nytt.
Deretter behandles inntil tre workers samtidig. `--parallel ANTALL` velger en
annen grense (1–100); et nytt parti starter når det forrige er ferdig. Ved feil
kjører allerede startede pakkeoperasjoner ferdig, men nye partier starter ikke.
Kjøringen avsluttes med feilkode og resultat per node. Tidligere fullførte noder
rulles ikke tilbake.

`--upgrade` bruker vanlig `apt-get upgrade`, uten å fjerne pakker. Pakkeoppgraderinger
kan starte berørte tjenester på nytt. Skriptet viser om OS-et melder behov for
omstart, men starter ikke nodene på nytt. Controllerens OS-pakker er ikke med;
disse oppdateres lokalt. Selve clusterprogrammet oppdateres med `scripts/update.sh`.

### TLS og lokale hemmeligheter

Første installasjon oppretter en liten privat lab-CA og et coordinator-
serversertifikat med SAN for valgt controller-IP eller hostname:

```text
/etc/pi-display-lab/pki/ca.key              0600, bare controller
/etc/pi-display-lab/pki/ca.crt              offentlig CA-sertifikat
/etc/pi-display-lab/pki/coordinator.key     0600, bare controller
/etc/pi-display-lab/pki/coordinator.crt     serversertifikat
/etc/pi-display-lab/cluster-credentials.json 0600
/etc/pi-display-lab/node-heartbeat.env      0600, når aktivert
/etc/pi-display-lab/deskdisplay-peer.psk     0600, når DeskDisplay er aktivert
```

CA-privatnøkkelen forlater aldri controlleren. Hver worker får bare offentlig
`ca.crt`, sitt eget worker-token og eventuelt det delte heartbeat-tokenet. Pi
Display Lab beholder admin-tokenet og DeskDisplay-PSK-en lokalt på controlleren.
Klientene validerer både CA-kjeden og
at sertifikatets SAN matcher controller-adressen; det finnes ingen
`verify=False`-reserve. Ved adresseendring kan veiviseren lage bare et nytt
serversertifikat og beholde CA-en.

Dashboardet på port 5000 er fortsatt vanlig HTTP uten innlogging. Coordinator-
trafikken på port 5001 er HTTPS med Bearer-token. Begge portene er bare for et
betrodd hjem/lab-LAN og skal aldri videresendes direkte fra ruteren til
Internett.

### Verifisering og avansert installasjon

```bash
bash scripts/verify-cluster.sh
```

Verifiseringen sjekker tjenester, HTTPS-handshake, CA-kjede, hostname/IP,
health, autentisert status, appens cluster-API, SSH, worker-identitet og at alle
noder kjører samme commit. Tokens skrives ikke ut.

Avanserte brukere kan fortsatt kopiere `config.example.json` til
`config.local.json`, fylle inn lokale verdier og sette `cluster.enabled` til
`true`, og så kjøre `bash scripts/install-cluster.sh`. De lavere
preflight-, PKI-, secret-, systemd-, Ansible- og verify-verktøyene er beholdt.

### Slik kjører clusterjobben

Åpne dashboardet, fyll inn start, slutt og størrelse per deljobb under
**Primtalls-cluster**, og trykk **Start cluster-jobb**. Det tilsvarer:

```bash
curl -X POST http://127.0.0.1:5000/api/cluster/start \
  -H 'Content-Type: application/json' \
  -d '{"start":1,"end":1000000,"chunk_size":100000,"slot_limit":6,"reserve_one":true}'
```

Coordinatoren lager inkluderende intervaller, for eksempel `1–100000` og
`100001–200000`. Hver worker bruker hostname som navn og har som standard én
compute-slot per lokal CPU-kjerne. Slottene henter neste tillatte jobb med
`GET /job`, utfører CPU-arbeidet i separate prosesser og sender `POST /result`.
Workerens hostname og Bearer-token må tilhøre hverandre. Når køen er tom,
venter tjenesten med konfigurert backoff i stedet for å busy-loope.

Kø, aktive jobber og resultathistorikk ligger foreløpig bare i minnet. En omstart
av coordinatoren nullstiller dem. Det er bevisst for denne læringsversjonen.

Dashboardet henter status i bakgrunnen med kort timeout. Hvis coordinatoren er
nede, markeres Cluster-skjermen som offline uten at resten av Pi Display Lab
stopper eller blir hengende.

Coordinatorens worker- og admin-API er tokenbeskyttet, og port 5001 bruker HTTPS
med lab-CA-verifisering. Dashboardet på port 5000 har fortsatt ikke
brukerinnlogging og er ikke kryptert. Hold derfor begge portene på det betrodde
labnettet, og ikke videresend dem fra ruteren til Internett.

Status og logger kan sjekkes uten å starte Python manuelt:

```bash
systemctl status pi-display-lab
journalctl -u pi-display-lab -f
systemctl status cluster-coordinator
journalctl -u cluster-coordinator -f
ssh labuser@worker-01.example systemctl status cluster-worker
ssh labuser@worker-01.example journalctl -u cluster-worker -f
ssh labuser@worker-01.example systemctl status pi-display-node-agent
```

## Koble bare til en ekstra statusnode

Hvis en maskin bare skal vises med CPU, temperatur og RAM uten å være
cluster-worker, kan den eksisterende node-agenten fortsatt installeres manuelt.
Agenten bruker bare Python sitt standardbibliotek.

På en ekstra Raspberry Pi med vanlig Raspberry Pi OS:

```bash
sudo apt update
sudo apt install -y git python3 python3-venv
cd ~
git clone https://github.com/Geirgutt/Pi-display-lab.git
cd Pi-display-lab
python3 -m venv .venv
bash scripts/install-agent-service.sh http://HOVED-PI-IP:5000 pi3b-plus
```

Bytt `HOVED-PI-IP` med IP-adressen til Pi-en som viser dashboardet. Det siste
argumentet er nodenavnet på skjermen. Bruk 1–24 bokstaver, tall, punktum,
bindestrek eller understrek.

Agentstatus og logger:

```bash
systemctl status pi-display-node-agent
journalctl -u pi-display-node-agent -f
```

Hvis en agent ikke har sendt heartbeat på 20 sekunder, markeres noden som
offline. Etter omstart av hovedappen dukker noden opp igjen ved neste heartbeat.

## Monte Carlo og flere kjerner

Kontrollpanelet summerer kjernene på online workers. Controllerens kjerner vises
i nodestatus, men teller aldri som compute-slots. Med to firekjerners workers er
kapasiteten åtte slots. Valget **Hold én kjerne ledig per worker** reduserer den
til seks. `cluster.worker_slots` kan settes til `1`–`4` på en worker; `0` betyr
automatisk antall lokale CPU-kjerner og er den bakoverkompatible standarden.

Monte Carlo opprettes som én batch med mange `monte_carlo`-deljobber. Hver del
har samples, unik seed og batch-ID. Workerne returnerer samples og antall treff;
coordinatoren beregner `4 * total_inside / total_samples`. Nerd-skjermen viser
et lite utvalg ekte punkter: turkis betyr treff, lilla betyr bom. Alle punktene
teller, men maksimalt 720 visualiseringspunkter beholdes.

Primtall og Monte Carlo bruker samme pull-kø. En batch med slot-grense 4 kan ha
inntil fire deljobber aktive på tvers av alle workers, selv om clusteret har åtte
ledige slots. Dermed får raske slots mer arbeid uten statisk halvdeling mellom
maskinene, samtidig som hver batch respekterer valgt kapasitet.

Node-agenten rapporterer maskinstatus, mens `cluster_worker.py` henter og utfører
jobbchunks. De er separate, små tjenester og kan kjøre samtidig på samme Pi.

## CPU-frekvens og struping

Appen leser gjeldende CPU-frekvens fra Linux sitt `cpufreq`-grensesnitt og
bruker `vcgencmd` som reserve. Raspberry Pi sitt `get_throttled`-bitfelt dekodes
til en tydelig status på Home- og Nerd-skjermen:

- turkis: ingen registrert struping (`0x0`)
- gul: underspenning, struping eller temperaturgrense har forekommet tidligere
- rød: problemet er aktivt akkurat nå, for eksempel `0x50005`

Cluster-visningen viser også frekvens og et `THROTTLE`- eller `HISTORY`-merke
for oppdaterte nodeagenter. Gamle agenter fortsetter å virke, men viser status
som utilgjengelig frem til `node_agent.py` er oppdatert og tjenesten restartet:

```bash
sudo systemctl restart pi-display-node-agent
```

### Valgfritt delt token

På et betrodd labnett kan heartbeat-API-et brukes uten token. For ekstra vern
setter du dette i `config.local.json` før cluster-installasjonen:

```json
"node_heartbeat_auth": true
```

Installasjonen genererer da tokenet lokalt og legger det i
`/etc/pi-display-lab/node-heartbeat.env` på controller og workers med modus
`0600`. Tokenet hardkodes ikke i systemd-enheten. Ved en helt manuell
node-agentinstallasjon støttes fortsatt `PI_DISPLAY_NODE_TOKEN` i
`/etc/default/pi-display-lab` og `/etc/default/pi-display-lab-agent`. Disse
filene ligger utenfor repoet og skal aldri committes.

### Raspberry Pi med Home Assistant

Hvis Home Assistant kjører i Docker eller Supervised på vanlig Raspberry Pi OS,
kan agenten normalt kjøres på vertssystemet ved siden av Home Assistant. På
Home Assistant OS bør vi ikke installere dette skriptet direkte. Der lager vi
senere en liten Home Assistant-integrasjon, add-on eller MQTT/REST-automatisering
som sender de samme heartbeat-feltene. API-formatet er allerede klart for det.

## Controller-API

Controlleren beholder HTTP-API-et på port 5000: workerne sender heartbeat hit,
og DeskDisplay-gatewayen henter status fra loopback. Det finnes ikke lenger et
nettlesergrensesnitt. Ikke åpne port 5000 direkte mot internett.

## Før repoet gjøres offentlig

Repoet er laget for å kunne være offentlig, men ikke legg inn passord, tokens,
private nøkler, Wi-Fi-oppsett, ekte `.env`-filer eller private logger og
skjermbilder. Kontroller alltid `git status` og `git diff --staged` før push.

Se [SECURITY.md](SECURITY.md) for sjekklisten, regler for lokale
hemmeligheter og hva du må gjøre hvis noe sensitivt blir committet ved et uhell.

## Test API-et med mock-data

Åpne PowerShell i prosjektmappen og kjør:

```powershell
py -m venv .venv
.venv\Scripts\python.exe -m pip install -r requirements.txt
.venv\Scripts\python.exe app.py --mock
```

Hent deretter `http://127.0.0.1:5000/api/state` for falske sensorverdier.
Du kan også bruke mock-modus på Pi:

```bash
python app.py --mock
```

## API og meldingsformat

Nyttige adresser:

| Metode | Adresse | Hva den gjør |
|---|---|---|
| `GET` | `/api/health` | Sjekker at backend lever |
| `GET` | `/api/state` | Returnerer hele gjeldende display-state |
| `POST` | `/api/screen` | Bytter skjerm med f.eks. `{"screen":"cluster"}` |
| `POST` | `/api/demo/start` | Starter clusterberegning med f.eks. `{"samples":50000000,"slot_limit":6,"reserve_one":true}` |
| `POST` | `/api/nodes/heartbeat` | Registrerer status fra en ekstern Pi-agent |
| `GET` | `/api/cluster-jobs` | Henter jobbstatus fra konfigurert cluster coordinator |
| `POST` | `/api/cluster/start` | Deler et primtallsintervall i cluster-jobber |
| `POST` | `/api/cluster/cancel/<batch_id>` | Avbryter en aktiv clusterbatch |
| `GET` | `/api/update/status` | Viser lokal og eventuell tilgjengelig versjon |
| `POST` | `/api/update/check` | Henter oppdatert status fra `origin/main` |
| `GET` | `/api/protocol/example` | Gir en kort eksempelmelding for ESP32-testing |

Coordinator-tjenesten på porten fra lokal config har et lite API. Pi Display Lab
og workertjenestene legger credentials i HTTP-headere automatisk; nettleseren får
aldri admin-tokenet:

| Metode | Adresse | Credential | Hva den gjør |
|---|---|---|---|
| `GET` | `/health` | ingen | Sjekker at coordinatoren lever |
| `GET` | `/job` | worker | Tar neste jobb; tom kø gir HTTP 204 |
| `POST` | `/result` | worker | Registrerer jobbresultat for samme worker-identitet |
| `GET` | `/status` | admin | Viser kø, aktive jobber og resultathistorikk |
| `POST` | `/jobs` | admin | Oppretter chunks for ett primtallsintervall |
| `POST` | `/batches/<batch_id>/cancel` | admin | Fjerner ventende chunks og avbryter batchen |

Når en batch avbrytes, fjernes alle chunks som fortsatt venter i køen med én
gang. Chunks som allerede beregnes får fullføre lokalt; resultatene deres
registreres som avbrutt, og workeren går videre uten å prøve resultatet på nytt.

Ett startkall kan lage maksimalt 10 000 chunks. Det kan være maksimalt 20 000
ventende/aktive chunks samtidig. Et intervall kan dekke opptil 100 000 000 tall,
og høyeste tillatte sluttverdi er 1 000 000 000. Dette er romslig for lange
Raspberry Pi-forsøk, men stopper åpenbart feilaktige eller ekstreme verdier.

Kjernen i protokollen er liten og versjonert:

```json
{
  "protocol_version": 1,
  "screen": "home",
  "time": "12:34:56",
  "nodes": [
    {
      "id": "pi3-office",
      "name": "Pi2",
      "model": "Raspberry Pi 3 Model B Plus",
      "cpu": 42.0,
      "temp": 51.2,
      "ram": 48.0,
      "cores": 4,
      "online": true,
      "kind": "remote"
    }
  ],
  "network": {
    "online": true,
    "ip": "192.0.2.42"
  },
  "message": "Ready"
}
```

Backend sender en komplett state hver gang, ikke bare små endringer. Det bruker
litt flere bytes, men gjør mottakeren mye enklere og mer robust. En ESP32 kan
alltid tegne siste melding uten å måtte huske en lang historikk.

## Filene og hvorfor de finnes

| Fil | Rolle |
|---|---|
| `app.py` | Starter Flask og definerer API-adressene |
| `cluster_coordinator.py` | Separat Flask-app med `/job`, `/result` og `/status` |
| `cluster_jobs.py` | Trådsikker batchkø, slot-grenser og begge beregningstypene |
| `cluster_worker.py` | Fyller lokale prosess-slots og sender autentiserte resultater |
| `cluster_client.py` | Kort HTTPS-klient og bakgrunnscache for dashboardet |
| `cluster_tls.py` / `cluster_pki.py` | Verifisert TLS og privat lab-CA |
| `cluster_auth.py` | Leser lokale credentials og binder token til riktig rolle/worker |
| `config.py` | Validerer lokal config og gir sikre standardverdier |
| `display_state.py` | Leser sensorer, holder noderegister og bygger felles dashboard-state |
| `node_agent.py` | Sender systemmålinger fra en ekstra Raspberry Pi |
| `training.py` | Provider-grense og normalisert lokal/mock treningsstate |
| `scripts/setup-cluster.py` | Norsk veiviser og normal installasjonsvei |
| `scripts/` | Lavnivåverktøy for installasjon, PKI, verifisering og oppdatering |
| `ansible/` | Ruller worker-kode og tjenester ut over eksisterende SSH-nøkler |
| `updates.py` | Sjekker `origin/main` og lager lenke til en tilgjengelig commit |
| `transports.py` | Felles `DeviceTransport`, nettlesertransport og ESP32-stub |
| `tests/` | Små kontroller av API, beregningsjobb og transportlag |
| `requirements.txt` | Den eneste Python-avhengigheten: Flask |

## Lisens

Prosjektet er tilgjengelig under [MIT-lisensen](LICENSE). Det betyr kort sagt
at andre kan bruke, endre og dele koden, også i kommersielle prosjekter, så
lenge lisens- og opphavsmerknaden følger med. Programvaren leveres uten garanti.

## Enkle steder å eksperimentere

- **Legg til sensor:** les verdien i `SystemMonitor`, legg den i
  `DashboardState.snapshot()`, og viderefør den til DeskDisplay-protokollen.
- **Legg til en Pi:** kjør `scripts/install-agent-service.sh` på den nye noden.

## Plan for ekte ESP32-S3

Anbefalt hovedretning er **MQTT** med Mosquitto på Pi-en.

Hvorfor MQTT passer godt her:

- ESP32-biblioteker har god støtte for MQTT og automatisk reconnect.
- Pi og ESP32 blir løst koblet; nettleseren fortsetter selv om ESP32 er av.
- En `retained` melding gjør at ESP32 får siste state straks den kobler til.
- Meldingen er liten, og MQTT gir lite ekstra arbeid for en Pi 2B+.

Foreslått topic:

```text
pilab/display/state
```

`Esp32Transport` i `transports.py` kan allerede kode payloaden som kompakt JSON,
men den er deaktivert og sender ingenting i denne versjonen.

TODO for neste etappe:

1. Installer Mosquitto på Pi og opprett en lokal bruker/passord.
2. Legg til det lette Python-biblioteket `paho-mqtt`.
3. Koble en MQTT-publish-funksjon til `Esp32Transport` og bruk retained message.
4. Test først meldingen med en MQTT-klient på PC.
5. Lag ESP32-S3-firmware som kobler til Wi-Fi og abonnerer på topicet.
6. Parse `protocol_version`, `screen`, `nodes`, `network`, `demo` og `message`.
7. Lag små ESP32-renderere som tilsvarer de relevante nettleser-rendererne.
8. Legg til reconnect, «ingen data»-skjerm og tidsstempelkontroll.

Andre muligheter er WebSocket, rå TCP eller USB-serial. WebSocket er fint for
direkte kontakt, og serial er fint ved skrivebordet, men MQTT er mest fleksibelt
når skjermen senere skal stå trådløst et annet sted i huset.

## Kjør testene

Med det virtuelle miljøet aktivt:

```bash
python -m unittest discover -s tests -v
```

Testene sjekker blant annet jobbkø, tom kø, resultatregistrering, coordinator-
status, worker-beregning, lokal config, utilgjengelig coordinator, cluster-start,
heartbeat, kjernegrenser, transportlaget og Monte Carlo-jobben.

## Vanlige problemer

- **`python: command not found`:** prøv `python3 app.py` på Pi.
- **Port 5000 er opptatt:** start med `python app.py --port 5050` og åpne port
  5050 i nettleseren.
- **Temperaturen viser `—`:** systemet fant ikke Linux-filen for temperatur.
  Resten av appen skal fortsatt fungere.
- **Windows finner ikke `py`:** installer Python fra python.org og huk av for
  «Add Python to PATH» under installasjonen.
- **PC-en finner ikke Pi:** sjekk at begge er på samme nettverk, og kontroller
  IP-adressen på nytt med `hostname -I`.
