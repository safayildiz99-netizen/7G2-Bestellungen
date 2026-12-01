# 7G2 – Online-Grundversion

Diese Version nutzt die bisherigen vier Banner und sechs Produktbilder. Sie ist kein vollständiger Online-Port von FirmaDesk Ultra. Online enthalten: Speisekarte, Warenkorb, Bestellnummern ab 67, Status ohne Kundennamen, Abholmonitor, Team-Login, Kasse mit Bargeld/Rückgeld, Tagesumsatz, Produkte, Design, Pause, Wartezeit und drei Mitarbeiterrechte. Aktualisierung per Polling alle 5 Sekunden. Keine Live-Zahlungsabwicklung. Erweiterte Ultra-Funktionen sind nur in der separat bereitgestellten Offline-Datei vorhanden; diese NICHT veröffentlichen.

## Einrichtung
1. Supabase: SQL Editor > New query, den vollständigen Inhalt von setup.sql einfügen und einmal Run drücken. Nur für ein neues Projekt; nicht erneut auf vorhandene Basar-Tabellen anwenden. RLS ist aktiviert, öffentlicher Tabellenzugriff entzogen. Bestellannahme startet pausiert.
2. Authentication > Users > Add user: je ein Konto mit einer tatsächlich nutzbaren E-Mail und einem starken, individuellen Passwort anlegen; E-Mail bestätigen (falls nötig). UUIDs kopieren.
3. SQL Editor: folgende Anweisung mit den echten UUIDs (nicht E-Mail) ausführen:

```sql
insert into public.basar_staff(id,role,permissions) values
('ADMIN-UUID','admin',array[]::text[]),
('MITARBEITER-UUID','staff',array['orders','pos','report']);
```

4. In Supabase Project Settings / API Keys bzw. Connect: Project URL, Publishable key (sb_publishable_...) und Secret key (sb_secret_...) finden. Secret ausschließlich in Vercel hinterlegen, nie in GitHub oder HTML. Keine Passwörter oder Keys per Chat senden.
5. Inhalt dieses ZIP (public/, api/, vercel.json, setup.sql, README.md) in GitHub-Repository hochladen; alte index.html im Stammverzeichnis entfernen. In Vercel Root Directory ./, Preset Other, Output Directory public; Build/Install nicht überschreiben. Unter Settings > Environment Variables für Production und Preview die Variablen SUPABASE_URL, SUPABASE_PUBLISHABLE_KEY, SUPABASE_SECRET_KEY eintragen. Secret als Sensitive markieren. Redeploy.
6. Website in geschützter Testumgebung öffnen. Team-Login mit E-Mail/Passwort; Big Admin > Pause deaktivieren. Testbestellung nur mit fiktiven Daten; zweiten Browser öffnen und Monitor, Kasse, Status und Rechte testen. Nach dem Test wieder pausieren. Die App hat noch kein Rate-Limiting, keinen vollständigen Sicherheitstest, keine automatische Datenlöschung und keine vollständige Ultra-Funktionsmigration. Nicht für echte Kundendaten freigeben, bevor diese Punkte geprüft sind.

## Hinweise
Keine alten PINs für Online-Logins. Das Team-Token bleibt nur im Arbeitsspeicher; nach Neuladen erneut anmelden. Die Datenbank wurde nicht in deinem Konto ausgeführt und die Integration nicht gegen ein echtes Supabase-Projekt getestet. JS-Syntax geprüft. Öffentlicher Status zeigt nur Nummer, Status und bezahlt/offen. Bei direktem Zugriff auf API-Endpunkte prüft der Server für Team-Aktionen die aktuelle Rolle und Berechtigung. Zahlungsbestätigung erfasst Bargeld, löst keine Zahlung aus. Die Bestellnummer ist eine Datenbank-Identität, daher können Lücken entstehen.
