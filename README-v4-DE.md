# 7G2 FirmaDesk Ultra – Betriebsupdate V4

**Dieses vollständige Update basiert auf `7G2-Ultra-Advanced-ohne-QR-und-Gluecksrad.zip`.** Es behält die vorhandenen Konten, Bestellungen, Produktpreise, vier Weihnachtsbanner und die vorherigen Funktionen. Kein öffentlicher QR-Code und kein Glücksrad. Ein optionaler QR-Code ist ausschließlich im geschützten 2FA-Einrichtungsdialog vorhanden.

## Installation in GitHub / Vercel

1. Die ZIP vollständig entpacken. In das vorhandene Repository von `7g2bestellen` die Dateien mit derselben Ordnerstruktur übernehmen: `api/`, `public/`, `vercel.json` sowie README- und SQL-Dateien. Keine neue Supabase-Instanz anlegen, keine bestehenden Tabellen löschen und keine Schlüssel in GitHub hochladen.
2. Zuerst eine geschützte Vercel-Preview testen (idealerweise mit separater Testdatenbank). Vercel: Other, Root `./`, Output `public`, Build/Install nicht überschreiben. Die bestehenden drei Supabase-Umgebungsvariablen bleiben erhalten. Produktions- und Preview-Secrets müssen separat und nur in den jeweils vorgesehenen Umgebungen konfiguriert werden.
3. Nach erfolgreichen Tests den Commit in den Produktionsbranch übernehmen. Die ZIP wurde nicht auf Vercel deployed. Bestehende Benutzer verwenden das bisherige Passwort. Keine Passwortänderung oder Kontolöschung wurde durchgeführt.
4. Für neue Mitarbeiter-Funktionen in Big Admin → Konten & Rechte die Rechte Küchenmonitor, Geldeinlage/Geldentnahme, Freier Artikel und Benachrichtigungen vergeben. Die bisherigen Rechte bleiben unverändert. Unter **Betriebsverwaltung** lassen sich eigene Rollen, befristete Rechte (unter Konten & Rechte), Sitzungen, Kapazität, Wartungsmeldung und Stammdaten-Restore verwalten.

## Datenbank bereits aktualisiert

Am 3. Dezember 2026 wurden die V4-Erweiterungen erfolgreich auf das bestehende Supabase-Projekt angewendet. Kontrollabfrage: drei Konten, eine Bestellung, sechs Produkte, 16 RLS-geschützte Anwendungstabellen; acht neue V4-Datenbankfunktionen vorhanden. Der bestehende tägliche Snapshot-Job ist weiterhin aktiv. Anonyme Clients können weder die Kassentabellen lesen noch die Wiederherstellungsfunktion ausführen; normale authentifizierte Clients können eigene Rollen nicht direkt in der Datenbank verändern. Die serverseitige API prüft die Anwendungsberechtigungen.

**SQL-Dateien nicht erneut ausführen, sofern dieselbe Datenbank genutzt wird.** Nur Referenz für eine andere, bereits V3-kompatible Datenbank: `operations.sql`, danach `roles-restore.sql`, danach `backup-v4.sql`. Ältere SQL-Dateien bleiben als Dokumentation erhalten. Die Migration enthält additive Schemaänderungen; kein historischer Bon und kein Benutzer wurde überschrieben. Das bestehende Cash-Payment-RPC wird zusätzlich durch einen Transaktions-Lock auf der offenen Schicht abgesichert. Der Snapshot wurde für künftige Sicherungen um Kassenbewegungen und eigene Rollen erweitert. Alte Snapshots bleiben unverändert. Keine produktiven Testbuchungen oder Restore-Aktionen durchgeführt.

## Neue Funktionen und Grenzen

| Anforderung | Umsetzung |
| --- | --- |
| Mehrere Kassen | Nummer bei Kassenöffnung, pro Mitarbeiter eine offene Schicht; eine Nummer darf nicht gleichzeitig mehrfach geöffnet sein. Historische Schichten ohne Nummer bleiben erhalten. |
| Einlagen/Entnahmen | Mit Grund, Mitarbeiter und Schicht; Beträge fließen in Sollbestand ein, nicht in Umsatz. |
| Bon erneut ausstellen | Als Kopie, mit Aktivitätsprotokoll, ohne neue Zahlung. |
| Offene Bestellungen speichern | Gebuchte Bestellungen bleiben zentral verfügbar; mehrere ungezahlte Kassenentwürfe lokal pro Konto parken und mit Preisprüfung laden. Entwürfe synchronisieren sich nicht automatisch auf anderen Geräten. |
| Freier Artikel | Eigene Bezeichnung, Menge und Preis, eigener Bon; nur Mitarbeiter mit Recht. Kein automatischer Wareneinsatz. |
| Kassenabschluss pro Mitarbeiter | Kassennummer, Mitarbeiter-ID, Soll/Ist/Differenz und Schicht. |
| Stückelung | Münzen und Scheine von 1 Cent bis 200 Euro zählen, serverseitig Summe prüfen. |
| Küchenmonitor | Separates Vollbild, 5-Sekunden-Abfragen, offene reale Bestellungen. |
| Einzelne Artikel fertig | Stückzahl je Bonposition, serverseitig transaktional. |
| Dringlichkeit | Sortierung nach gewünschter Abholzeit bzw. Erstellzeit oder älteste zuerst. |
| Wartezeit je Bestellung | Minuten seit Bestellung. |
| Teilabholung | Fertige Stücke nach Zahlung separat abholen; kompletter Bon wird erst nach allen abgeholten Stücken abgeschlossen. Bestehende Gesamtstatus-Aktionen bleiben erhalten. |
| Überlastung | Schwellwert für offene Küchenbons; Onlineannahme beim Erreichen serverseitig abgelehnt und automatisch wieder freigegeben, sobald Kapazität frei wird. Manueller Stopp bleibt gültig. |
| Benachrichtigungszentrale | Offene Bons mit Status und Wartungsstatus; keine Push-Mitteilungen oder separate ungelesen-Historie. |
| Individuelle Rollen | Big Admin erstellt/ändert benannte Rollen mit Rechtesatz; Zuordnung zu Schüler- und Lehrerkonten; wirksam auf Server. Basisrollen Admin und Big Admin geschützt. Einzelfallrechte können durch Aufheben der Zuordnung wieder genutzt werden. |
| Rechte zeitlich begrenzen | Ablaufdatum pro Nicht-Big-Admin-Konto, serverseitige Sperre der Verwaltungsrechte ab Ablauf. |
| Wartungsnachricht | Eigener Text für öffentliche Website im Wartungsmodus. |
| Datensicherung wiederherstellen | Nur vorhandene Produkt-Stammdaten (ohne Lagerbestand) oder ausgewählte Designwerte aus internem Snapshot, Big Admin, mit Bestätigung und nur bei pausierter Annahme ohne offene Bons. Kein vollständiger In-place-Restore von Auth, Umsätzen, Bestellungen, Lager oder Rollen; dafür separate Test-/Wiederherstellungsumgebung verwenden. |
| Einrichtungsassistent | Kontoanlage ohne Mail-Eingabe, Passwort, Basisrolle und Rechtpreset/eigene Rolle. |
| Einzelne Geräte sperren | Sperre eines verifizierten Supabase-Session-ID-Eintrags. Keine dauerhafte Hardware-/Gerätesperre; erneutes Anmelden kann eine neue Sitzung erzeugen. Eigene Big-Admin-Sitzung geschützt. |
| Dashboard-Widgets | Vergleich, Produktmargen und Kassenbuch lokal im Browser ein-/ausblenden. |
| Kassenbuch | Interne Übersicht Barzahlungen, Erstattungen, Einlagen/Entnahmen und Abschlüsse; kein zertifiziertes Fiskaljournal. |
| Tages-/Wochen-/Monatsvergleich | Aktueller gewählter Kalenderzeitraum gegen vorherigen Zeitraum; Zahlungseingänge und Ausgaben getrennt. |
| Excel-Export | Echte XLSX-Arbeitsmappe mit Zahlungsübersicht, Produktmargen, Kassenbewegungen und Zeitraum. Textwerte werden nicht als Formeln ausgeführt. |
| Rechnungskorrektur/-storno | Altes Dokument bleibt als storniert erhalten, Korrektur erhält eigene Referenz. Zahlungen müssen separat erstattet werden. Keine Zusicherung formaler steuerlicher Konformität. |
| Angebot → Rechnung | Transaktional neue Rechnung mit Angebotspositionen, Original bleibt erhalten. Doppelte Umwandlung verhindert. |
| Individuelle Rechnungsnummer | Optionale eindeutige Dokumentnummer mit Datenbank-Unique-Index; ohne eigene Nummer bleibt die interne ID. |
| Gewinn pro Produkt | Rohertragsschätzung aus bezahlten Bons, Rabattanteil und bekannten Einkaufskosten. Historische fehlende Kosten markiert; keine vollständige Einzelartikel-Zuordnung von Erstattungen, Trinkgeld oder allgemeinen Ausgaben. |
| Bestellbemerkungen | Maximal 500 Zeichen pro Bestellung; serverseitig gespeichert. |
| Sonderwünsche | Maximal 160 Zeichen je Position; im Küchenmonitor und Bon angezeigt, keine automatische Zusage. |
| Vor Absenden prüfen | Zusammenfassung und Bestätigung vor verbindlicher Bestellung. |
| Beliebte Produkte | Automatisch aus bisherigen vollständig bezahlten, nicht stornierten realen Bestellungen ermittelt. |
| Geschätzte Abholzeit | Aktuelle Uhrzeit plus konfigurierte Wartezeit; unverbindlich, keine garantierte Küchenzeit. |
| Barrierefreier Modus | Größere Schrift, stärkere Kontraste, sichtbarer Tastaturfokus und weniger Animationen; kein vollständiger WCAG-Konformitätstest. |
| Hell/Dunkel | Persönliches Farbschema im Browser, Standard-Designs bleiben erhalten. |

## Tests und offene Punkte

- Alle JS-Dateien und Inline-Skripte auf Syntax geprüft.
- `node --test tests/api.test.cjs`: 17 simulierte API-Tests erfolgreich, darunter Rechte, MFA-Gate, entfernte QR-Abholung, Kassenbewegungen, Küche, Dokumente, befristete Rechte und Restore-Beschränkung.
- Headless-Browsertest mit eingebettetem HTML, eingebetteten Skripten und simulierten API-/Speicherantworten: Kundenansicht, Login, Küchenfortschritt, Rollen-/Restore-Dialog, Kasse, Rechnungen, Finanzen und Dunkelmodus erfolgreich ohne JavaScript-Fehler. Echte Navigation wurde durch Browserumgebung blockiert, daher kein Live-End-to-End-Test.
- XLSX-Datei durch OpenPyXL geöffnet, Zahlen- und Textwerte einschließlich formelähnlicher Texte geprüft.
- Live-Datenbankschema und Zugriffsrechte kontrolliert, bestehende Daten erhalten. Keine echte Zahlung, keine Testbestellung in Produktionsdaten und kein Restore ausgeführt.
- Die bestehende Supabase-Sicherheitsprüfung meldet weiterhin die vorbestehende Auto-RLS-Funktion mit zu breiten Ausführungsrechten und fehlende Passwort-Leak-Prüfung. Das sollte vor öffentlichem Betrieb geklärt werden. RLS-Info-Hinweise für Tabellen ohne Policies sind beim vorgesehenen reinen Serverzugriff erwartbar.
- Vor Veranstaltung: zwei Geräte gleichzeitig testen; Kasse öffnen, Online-Bon erstellen, Einzelstück fertig markieren, Teilzahlung/Abholung, Entnahme, Stückelung/Kassenabschluss, neue Rolle und Ablauf, Export und Storno im Testsystem prüfen. Restore nur in einer Testdatenbank erproben. Bestehende Einschränkungen bei Offline-Zahlungen, PIN-Kontenwechsel und 2FA aus README.md gelten weiterhin.
