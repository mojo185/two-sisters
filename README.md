# Two Sisters

Een 3D-spel in splitscreen over twee zussen die hun speelgoed opruimen en in
hun eigen fantasie belanden. Dit is het eerste prototype: **De vloer is lava**.

## Wat zit erin

1. **De kussensprong.** Zes sprongen naar de poef, maar drie kussens. De oudste
   raapt op en gooit, de jongste maakt van een kussen een trampoline.
2. **De stroomkring.** Twee batterijen en een afstandsbediening zetten de lava
   stil. Zoek wat stroom geleidt en kies het juiste moment in de golven.

Twee spelers op één toestel, of alleen met een computerzus. Je kiest zelf welke
zus je bent. Online spelen komt later.

### De computerzus

Ze doet haar eigen deel, maar het idee moet van jou komen.

- **Klop één keer** in de richting van iets: ze gebruikt het of gooit ernaartoe.
- **Klop twee keer:** ze laat los en komt naar je toe, en klopt één keer terug.
- Hou je een batterij vast, dan neemt zij de andere, tot je haar roept.
- Een tweede speler stapt in via het pauzemenu, of met A op een tweede controller.


## Besturing

| | Emilie | Juliette | Controller |
|---|---|---|---|
| Lopen | WASD of ZQSD | Pijltjes | Linkerstick of d-pad |
| Springen | Spatie | Enter | A |
| Doen (oprapen, gooien, vasthouden) | E | P | X |
| Kloppen | F | O | B |
| Pauze | Escape | Escape | Start |

Eén controller bestuurt Emilie, een tweede Juliette. Omwisselen kan in het
pauzemenu. Op een aanraakscherm heeft elke helft haar eigen knoppen.

## Zelf openen

Open de map in [Godot 4.7.1](https://godotengine.org/download) en druk op F5.

- `scripts/tuning.gd`: alle getallen om mee te testen (zinktijd, sprong, getij).
- `scripts/cast.gd`: de namen en kleuren van de zussen.
- `scripts/companion*.gd`: de computerzus.
- `scripts/stage_cushions.gd` en `scripts/stage_circuit.gd`: de twee puzzels.

Twee bots spelen het hele prototype uit als test:

```
godot --headless --path . --import
godot --headless --path . -s tests/playthrough.gd
```

## Online zetten

Elke wijziging op `main` wordt getest, geëxporteerd en op GitHub Pages gezet
zodra de repository publiek is en Settings > Pages > Source op
**GitHub Actions** staat.

Lettertype: Fredoka, onder de [SIL Open Font License](fonts/OFL.txt).
