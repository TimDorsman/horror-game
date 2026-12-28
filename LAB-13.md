# Lab 13 • Blok 03

Open dit project in Godot 4.8. Met F5 speel je vanaf het begin. Voor een
snelle test open je `lab_start.tscn` en druk je op F6. Je begint dan net
voor de instrumentenzaal, met de HOME-deur achter je dicht. De echte
spelroute gebruikt de vijf sleutels van Wing B.

## Onderzoek

- Loop met WASD en kijk met de muis. Richt vanaf maximaal 2,25 meter op een voorwerp.
- Druk op E om het te onderzoeken. Met E leg je ook het dossier terug.
- Druk op J voor je aantekeningen en een hint. De volgorde waarin je zoekt is vrij.
- Kijk naar het paneel links van het raam en druk op E. Gebruik de cijfertoetsen of
  het numerieke toetsenblok. Met Backspace wis je een cijfer. Met E sluit je het paneel.
- De deur schuift open als de reconstructie klopt. Je kunt teruglopen.
  Bij herstart van de scène begin je met een leeg logboek.

## Controle

Na het importeren van de assets kun je de tests uitvoeren met
`godot --headless --script res://check_controls.gd`,
`godot --headless --script res://check_lab.gd` en
`godot --headless --script res://check.gd`.

De rondleiding is een opname met een gescripte camera in de echte scène.
De opname gebruikt aanvullend licht en minder dynamische schaduwen.
Om zelf de ruwe video te maken kun je onderstaand commando uitvoeren vanuit de projectmap.

```sh
godot --rendering-method gl_compatibility --resolution 1152x648 --fixed-fps 20 --write-movie walkthrough.avi --script res://record_lab.gd
```
