# Frostbound – Roblox Edition

Die Roblox-Version von Frostbound, damit dein Bruder (und bis zu 8 Leute
zusammen) direkt in Roblox spielen können. Die richtige Version (Godot) bleibt
das Hauptspiel. Diese Fassung hat dieselbe Geschichte, dieselbe Insel und
dieselben Ziele, nur mit den Mitteln, die Roblox erlaubt.

**Die Datei:** `roblox/Frostbound.rbxlx`

## 1. Öffnen und testen (5 Minuten)

1. **Roblox Studio** installieren (kostenlos): <https://create.roblox.com> → „Studio herunterladen“.
2. Studio starten und anmelden.
3. **Datei → Aus Datei öffnen …** (*File → Open from File*) → `Frostbound.rbxlx` auswählen.
4. Oben auf **Spielen** (▶, Taste F5) drücken.
   - Beim Start wird die Insel erzeugt (Berg, Küste, Wald, See, Wracks). Das dauert je nach PC
     **10–40 Sekunden**, ein Ladebalken zeigt den Fortschritt.
   - Im Bearbeitungsmodus (vor dem Drücken auf Play) ist die Welt noch leer. Das ist richtig so.

## 2. Speichern aktivieren

Gespeichert wird beim Schlafen (Bett, Laubbett, Schlafsack) und beim Verlassen.

- **Im veröffentlichten Spiel** klappt das automatisch.
- **In Studio zum Testen:** *Home → Game Settings → Security →* **„Enable Studio Access to API Services“**
  einschalten. Dafür muss das Spiel einmal veröffentlicht sein (Schritt 3). Ohne diese Einstellung
  läuft das Spiel trotzdem, es meldet nur „Speichern nicht möglich“.

## 3. Veröffentlichen und mit deinem Bruder spielen

1. **Datei → In Roblox veröffentlichen** (*File → Publish to Roblox*) → Name: *Frostbound* → Erstellen.
2. **Game Settings → Places →** (beim Ort auf „…“ → Bearbeiten) → **Max Players: 8**.
3. **Game Settings → Permissions:** „Public“ (alle) oder nur für Freunde.
   - Alternativ: Spiel privat lassen und deinen Bruder bei *Permissions → Collaborators* hinzufügen.
4. Auf <https://create.roblox.com/dashboard/creations> das Spiel öffnen → **Link kopieren** →
   deinem Bruder schicken. Er klickt auf den grünen Play-Knopf, fertig. Das geht auf PC, Mac,
   Handy, Tablet und Xbox.

## 4. Steuerung

| Aktion | Tastatur / Maus | Controller | Handy / Tablet |
|---|---|---|---|
| Laufen / Springen | WASD / Leertaste | linker Stick / A | Joystick / Sprung-Taste |
| Sprinten | Shift (halten) | linken Stick drücken | Knopf „Sprint“ |
| Benutzen, aufheben, öffnen | **E** (manchmal halten) | X | auf das Symbol tippen |
| Werkzeug wählen / benutzen | 1–5 / Linksklick | LB/RB / RT | Werkzeugleiste / tippen |
| Rucksack + Herstellen | **Tab** oder **I** | Y | Knopf „Rucksack“ |
| Baubuch | **B** | Steuerkreuz ↑ | Knopf „Baubuch“ |
| Karte | **M** | Steuerkreuz ↓ | Knopf „Karte“ |
| Schnell essen / trinken | **F** | Steuerkreuz ← | Knopf „Essen“ |
| Bauplan setzen / drehen / abbrechen | Klick / R, T / Q | RT / Steuerkreuz ←→ / B | Knöpfe am Bauplan |
| Gewehr: Zielfernrohr / Schuss | Rechtsklick halten oder **Z** / Linksklick | LT / RT | Knopf „Zielfernrohr“ / tippen |

## 5. So läuft das Spiel (leichte Spoiler)

- Du strandest neben dem Wrack der **MV KESTREL**. Am Strand liegt eine **Karte**.
- Auf dem Schiff findest du Vorräte, das **Logbuch des Kapitäns** und **Solarpanels** (mit dem Messer abschrauben).
- Ihr startet nur mit **Axt, Messer und Feuerstein**. Alles andere sammelt und baut ihr selbst:
  Bäume fällen (sie kippen um), Steine, Stöcke, Fasern, Beeren, Pilze und Jagd.
- **Baubuch (B):** Bauplan aussuchen, mit dem Stempel setzen. Dann steht ein durchsichtiger Bauplan
  in der Welt. Mit **E halten** legt ihr Material hinein, bis das Gebäude fertig ist.
- **Überleben:** Essen, Wasser, Wärme, Nässe und Leben. Regen macht nass, nachts und am Berg wird es kalt.
  Feuer, Unterstände und der Fellmantel helfen.
- **Tiere:** Hirsche fliehen und greifen manchmal an, wenn man sie überrascht. Wölfe jagen nachts,
  Bären verteidigen ihr Revier. Die **Kreaturen aus dem Tempel** haben ein Lager im Westwald.
- **Orte:** Flugzeugabsturz (**Waffenkoffer mit Scharfschützengewehr** + Notiz mit dem **Türcode**), alter **Tempel**,
  **Höhle** an der Südflanke, **Gipfel** (Erfolg!), Trapperhütte am See.
- **Finale:** In der Höhle liegt die Bunkertür mit Tastenfeld (Code aus der Notiz). Unten im **Hangar**
  steht das alte Buschflugzeug. Steuerpult an der Wand → Tor auf → einsteigen. Danach könnt ihr
  das Spiel beenden oder weiterspielen. Der Spielstand bleibt gespeichert.

## 6. Echte Geräusche einfügen (optional)

Roblox erlaubt keine Sounddateien direkt in der Spieldatei. So kommen Geräusche dazu:

1. In Studio: **Toolbox (Werkzeugkasten) → Audio** → z. B. „wind“, „ocean waves“, „campfire“,
   „axe chop“ suchen (die Roblox-eigenen Sounds sind frei nutzbar).
2. Rechtsklick auf den Sound → **Asset-ID kopieren**.
3. Im Explorer: **ReplicatedStorage → Shared → Config** öffnen. Ganz unten bei `Config.Sounds`
   die ID eintragen, z. B. `wind = "rbxassetid://1234567890",`.

Platz gibt es für: Wind, Meer, Axthieb, Aufheben, Musik bei Entdeckungen und Kampfmusik.
Die Kampfmusik spielt nur, wenn dich etwas jagt.

## 7. Unterschiede zur richtigen Version

| Richtige Version (Godot) | Roblox Edition |
|---|---|
| Eigene Shader: Wolken, God-Rays, Wasser-Spiegelungen, Foto-Texturen | Roblox-„Future“-Licht, Atmosphäre, Bloom, Sonnenstrahlen, animiertes Gras |
| Detaillierte Bäume und Pflanzen | Bäume aus Roblox-Bausteinen (typischer Roblox-Look) |
| Eigene Musik und Sounds eingebaut | Sounds optional über die Toolbox (siehe 6.) |
| Lokal und im Browser, Steam-fähig | Läuft überall, wo Roblox läuft, Mehrspieler eingebaut |

## Für Entwickler

```bash
python3 roblox/build.py            # baut roblox/Frostbound.rbxlx aus roblox/src
python3 roblox/tests/sim/run.py    # spielt das Spiel headless in einer Roblox-Simulation durch
```

- `roblox/src/` ist 1:1 der Roblox-Baum: `ServerScriptService` (Server), `ReplicatedStorage/Shared`
  (gemeinsam), `StarterPlayer/StarterPlayerScripts` (Spieler-Oberfläche und Steuerung).
- Der Simulator (`tests/sim/`) prüft Eigenschaften, Methoden und Typen gegen die echte
  Roblox-API-Liste. Er spielt alles durch: Insel bauen, spawnen, Karte, Herstellen, Baubuch,
  Lagerfeuer, Schiff, Absturzstelle, Gewehr mit Zielfernrohr, Gipfel, Speichern, Bunker-Code,
  Hangar, Finale, Baum fällen, Regen/Schnee, Wolfsangriff, Kälte, Tod und Neuladen des Spielstands.
