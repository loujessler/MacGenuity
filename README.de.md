<p align="center">
  <img src="MacGenuity/Resources/AppIcon.png" width="104" height="104" alt="">
</p>
<h1 align="center">MacGenuity</h1>
<p align="center"><a href="README.md" lang="en">English</a> · <strong>Deutsch</strong> · <a href="README.fr.md" lang="fr">Français</a> · <a href="README.pt-BR.md" lang="pt-BR">Português (Brasil)</a> · <a href="README.ru.md" lang="ru">Русский</a></p>
<p align="center"><strong>HyperX-Geräte direkt in der Mac-Menüleiste steuern.</strong></p>
<p align="center">Behalte Akkustand, DPI und Beleuchtung deiner Maus im Blick. Steuere dein Mikrofon über die Menüleiste und konfiguriere unterstützte Geräte in den Einstellungen.</p>
<p align="center">
  <a href="https://github.com/loujessler/MacGenuity/releases/latest"><img src="https://img.shields.io/badge/Für_macOS_laden-A71933?style=for-the-badge&amp;logo=apple&amp;logoColor=white" alt="MacGenuity für macOS laden"></a>
</p>
<p align="center">macOS 13 oder neuer · Apple Silicon und Intel</p>
<p align="center">
  <a href="#installation">Installation</a> ·
  <a href="#unterstützte-geräte">Unterstützte Geräte</a> ·
  <a href="CHANGELOG.md">Versionshinweise</a>
</p>

![MacGenuity im dunklen und hellen Erscheinungsbild. Die Pulsefire Haste Wireless lädt über USB, das SoloCast ist stummgeschaltet.](docs/menu-preview.png)

<p align="center"><sub>MacGenuity 1.1.2</sub></p>

## Funktionen

- **Akkustand ablesen.** Der Ring in der Menüleiste zeigt Ladestand und Ladestatus. In den Einstellungen kannst du eine Warnung bei niedrigem Akkustand aktivieren und den Verlauf der letzten zehn Stunden ansehen. Im Ruhezustand bleibt der letzte Messwert bis zu zwei Stunden in der Menüleiste sichtbar.
- **Maus einstellen.** Bei der ursprünglichen Pulsefire Haste Wireless zeigt das Menü die aktive DPI-Stufe und die Mausradbeleuchtung. In den Einstellungen kannst du fünf DPI-Stufen bearbeiten, Beleuchtungsvoreinstellungen speichern und unterstützte Tasten neu belegen.
- **Scrollen anpassen.** Unter **Einstellungen → Allgemein → Mausrad** kannst du die Geschwindigkeit von 0,5× bis 3× einstellen, sanftes Scrollen aktivieren und die Scrollrichtung umkehren. Die Integration von [SmoothWheel](https://github.com/AntonMazur/SmoothWheel) benötigt Zugriff auf die Bedienungshilfen. Sie gilt für alle herkömmlichen Mausräder und lässt Trackpad-Gesten unverändert.
- **Mikrofon steuern.** Prüfe, ob das Mikrofon stummgeschaltet oder als Standardeingang ausgewählt ist. Je nach Modell kannst du den Eingangspegel regeln und bei kompatiblen SoloCast-Geräten die Hardware-Stummschaltung bedienen. Beim QuadCast 2 S lässt sich jede LED einzeln einstellen. Wähle eine LED mit den Pfeiltasten aus und färbe sie mit der Leertaste.

## Installation

1. Lade das universelle DMG herunter. [Aktuelle stabile Version](https://github.com/loujessler/MacGenuity/releases/latest)
2. Öffne das DMG, ziehe **MacGenuity** in den Ordner **Programme** und starte die App.
3. Klicke in der Menüleiste auf das MacGenuity-Symbol oder den Akkuring. Öffne **Einstellungen → Geräte**, um ein angeschlossenes Gerät zu konfigurieren. Klicke mit der rechten Maustaste oder bei gedrückter Control-Taste auf das Symbol und wähle **MacGenuity beenden**.

Unter **Einstellungen → Allgemein → Sprache** wählst du die Sprache von MacGenuity. Mit **Systemstandard** übernimmt die App die Sprache von macOS. Klicke auf **Zum Ändern der Sprache neu starten**, um sofort zu wechseln. Ansonsten gilt die Auswahl beim nächsten Start.

Unter **Einstellungen → Allgemein → Erscheinungsbild** kannst du zwischen Hell, Dunkel und dem Erscheinungsbild von macOS wechseln.

Updates erreichst du über **Mehr → Nach Updates suchen…** in der Menüleiste oder über **Einstellungen → Allgemein → Nach Updates suchen…**. Sparkle prüft die Signaturen von Update-Feed und Download. Unter **Allgemein** kannst du automatische Prüfungen und die Installation aktivieren. Bei Versionen vor 0.4.0 ist ein einmaliges Update per DMG erforderlich.

<details>
<summary>Erster Start und Berechtigungen</summary>

Öffentliche Builds sind ad hoc signiert. Lade zur Prüfung das DMG und die Datei `SHA256SUMS` aus demselben Release herunter und führe im Downloadordner `shasum -a 256 -c SHA256SUMS` aus. Falls Gatekeeper die geprüfte App blockiert, wähle unter **Systemeinstellungen → Datenschutz & Sicherheit** die Option **Dennoch öffnen**, sobald macOS sie anbietet.

Erlaube die **Eingabeüberwachung**, wenn MacGenuity danach fragt, und starte die App neu. Nach einem ad hoc signierten Update kann eine erneute Freigabe nötig sein. Über **Bereits aktiviert?** im Berechtigungsfenster kannst du einen veralteten Eintrag zurücksetzen. Die App verwendet USB HID für unterstützte Peripheriegeräte und CoreAudio für die verfügbaren Mikrofonfunktionen.

</details>

## Unterstützte Geräte

| Gerät | Unterstützte Funktionen |
| --- | --- |
| **Pulsefire Haste Wireless** (PF002) | Akkustand und Ladestatus, DPI-Stufen, Mausradbeleuchtung, Tastenbelegung und Firmwareinformationen. Kabel und Funkempfänger wurden an der Hardware getestet. |
| **Pulsefire Haste 2 Wireless** | Akkustand über den Empfänger. Die Protokolltests bestehen. Der Test an der Hardware steht noch aus. |
| **SoloCast** | Eingangspegel, Abtastrate und Standardeingang. Bei der getesteten USB-Revision lässt sich die Hardware-Stummschaltung schalten. Andere Revisionen verwenden den Berührungssensor. |
| **QuadCast 2 S** | Audiosteuerung, Editor für 108 LEDs, räumliche Effekte, eigene Animationen und Rückkehr zur integrierten Beleuchtung. |
| **Weitere Cast-Mikrofone** | Vom Gerät über CoreAudio bereitgestellte Funktionen und Eigenschaften. |
| **Weitere Pulsefire-Mäuse** | Modellabhängige Unterstützung über das generische NGENUITY-Profil. |

<details>
<summary>Steuerung der Pulsefire Haste Wireless</summary>

MacGenuity erkennt die Maus anhand ihrer internen ID sowohl am Empfänger (`03F0:028E`) als auch am USB-Kabel (`03F0:048E`). In den Einstellungen erscheint ein Eintrag mit der aktiven Verbindung. Das Menü zeigt DPI, Ladestatus und Mausradfarbe. Meldet der Empfänger den Ruhezustand, bewege die Maus zum Aufwecken.

Stelle die Empfindlichkeit in 100er-Schritten von 200 bis 16.000 DPI ein. Für das Mausrad stehen **Statisch**, **Atmen**, **Spektrum** und **Abklingen bei Klick** zur Verfügung. Die Live-Vorschau speichert Änderungen nach einer kurzen Bearbeitungspause. Unter **Einstellungen → Geräte → Tasten** kannst du Mittel-, Seiten- und DPI-Tasten neu belegen.

Standardmäßig sendet die hintere Seitentaste **Mouse4**, die vordere **Mouse5**. Um die Kurzbefehle aus 1.0.1 oder 1.0.2 zu ersetzen, setze **Seitentaste hinten** auf **Maus → Zurück** und **Seitentaste vorn** auf **Maus → Vorwärts**. Klicke dann auf **Anwenden**.

</details>

<details>
<summary>SoloCast wird in macOS als stumm angezeigt</summary>

Meldet eine Anruf-App das SoloCast als stumm, obwohl andere dich hören, prüfe die Anzeige **In macOS stummgeschaltet**. Wähle **Stummschaltung in macOS aufheben**, um den Systemstatus für diesen Eingang zu ändern. Die Hardware-Stummschaltung wurde am USB-Gerät `03F0:078B` mit Revision `4112` geprüft.

</details>

## Hilfe

Unter **Mehr → Diagnose…** findest du erkannte USB-Schnittstellen, zugeordnete Geräteprofile und filterbare Protokolle. Gib bei einem Problem App-Version, Gerätemodell, Verbindungsart und die betroffene Funktion oder Messung an. USB-Hersteller- und Produkt-ID stehen unter **Einstellungen → Geräte → Gerätedetails** und in der **Diagnose**. [Problem melden](https://github.com/loujessler/MacGenuity/issues/new)

## Aus dem Quellcode bauen

Installiere mit `xcode-select --install` die Xcode Command Line Tools. Führe dann im Stammverzeichnis des Repositorys die folgenden Befehle aus.

```bash
./build.sh
open build/MacGenuity.app
```

<details>
<summary>Hinweise für die Entwicklung, Tests und Releases</summary>

Die SwiftUI-Ansichten beobachten ein `DeviceViewModel` auf dem Main Actor. HID-Anfragen laufen auf dem Actor des Gerätedienstes. Geräteprofile übernehmen die Erkennung, Paketkodierung und Antwortauswertung. CoreAudio-Listener verfolgen den Mikrofonstatus. Sparkle übernimmt Updates.

```bash
bash Tests/Regression/run.sh
bash Tests/QuadCast2S/run.sh
swift Tests/Regression/DonationTests.swift
python3 -B Tests/Regression/release_test.py
python3 Tests/Regression/installer_test.py
python3 Tests/Regression/relaunch_test.py
python3 Tests/Regression/relaunch_test.py --reset
```

### TCC und Codesignatur

Verwende eine feste Entwicklungsidentität, damit macOS-Berechtigungen über Builds hinweg erhalten bleiben. `build.sh` bevorzugt zuerst `HYPERX_SIGN_IDENTITY`, dann eine Identität namens `MacGenuity Dev` und anschließend eine Apple-Development-Identität. Andernfalls signiert das Skript ad hoc.

Mit den folgenden Befehlen baust und prüfst du ein universelles DMG lokal. `build.sh` erstellt `build/` bei jedem Lauf neu.

```bash
HYPERX_UNIVERSAL=1 HYPERX_SIGN_IDENTITY=- HYPERX_ALLOW_DEBUG=0 ./build.sh
bash tools/package-dmg.sh
```

Erhöhe für ein stabiles Release die öffentliche Version und die interne Buildnummer. Aktualisiere das Changelog und markiere den Release-Commit mit `vX.Y.Z`. Die CI testet Builds für Apple Silicon und Intel und veröffentlicht DMG, Prüfsumme und den mit Ed25519 signierten Sparkle-Feed. [Release-Workflow](.github/workflows/ci.yml)

Die Protokolldatei liegt unter `~/Library/Logs/MacGenuity/MacGenuity.log` und rotiert bei 5 MB.

**Referenzen zu Geräteprotokollen**

- Ursprüngliche Haste Wireless. [USB-Mitschnitte](https://github.com/evan-razzaque/open-pulsefire-haste/tree/294f7f0edf6d8f4e1db668d08a85828c452c9f69/captures) · [PF002-Protokoll](https://raw.githubusercontent.com/okms/haste-control/472226f96dfc50ecc81f3657b615cea109651f1a/docs/PROTOCOL.md)
- Akkuberichte der Haste 2 Wireless. [Linux-Client](https://raw.githubusercontent.com/Tammo0987/hyperx-battery/2cac0deb57efd5979a76d89394929484d612848b/src/device.rs) · [Plattformübergreifender Client](https://raw.githubusercontent.com/vitaliishchudlo/haste2-battery-status/production/src/haste2_battery/protocol.py)
- Erfasste QuadCast-2-S-Deskriptoren und LampArray-Geometrie. [Protokollnotizen](docs/quadcast-2s-protocol.md)
- OpenRGB-Referenzen für die Arbeit an Alloy-Tastaturen, Fury Ultra und Pulsefire Mat. [Alloy Origins Core](https://github.com/CalcProgrammer1/OpenRGB/tree/master/Controllers/HyperXKeyboardController/HyperXAlloyOriginsCoreController) · [HyperX-Mauspads](https://github.com/CalcProgrammer1/OpenRGB/tree/master/Controllers/HyperXMousematController)

</details>

## Über das Projekt

MacGenuity ist ein unabhängiges Open-Source-Projekt unter der MIT-Lizenz. Beiträge sind willkommen, besonders an echter Hardware getestete Geräteprofile. [Mitwirken](CONTRIBUTING.md) · [Geräteprofile erstellen](MacGenuity/Infrastructure/HID/Profiles/PROFILES.md) · [Entwicklung unterstützen](https://loujessler.github.io/MacGenuity/) · [Lizenz](LICENSE)
