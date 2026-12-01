# 7G2 – Online-Update: Konten und Rechte

## Bestehendes Projekt aktualisieren
Die fünf Rollen sind im vorhandenen Supabase-Projekt bereits eingerichtet. setup.sql NICHT erneut ausführen. Diese Datei ist nur für ein neues leeres Projekt bestimmt.

1. Entpackte Ordner public/ und api/ sowie vercel.json in das vorhandene GitHub-Repository übernehmen (bestehende gleichnamige Dateien ersetzen). README.md optional übernehmen. Alte index.html im Stammverzeichnis entfernen, falls noch vorhanden. Kein Secret in GitHub hochladen.
2. Vercel: Other, Root ./, Output public. SUPABASE_URL, SUPABASE_PUBLISHABLE_KEY und SUPABASE_SECRET_KEY müssen im gewünschten Deployment-Environment bereits vorhanden sein. Production ist vorbereitet. Git-Commit löst ein neues Deployment aus.
3. Einmalig das erste Konto in Supabase Authentication > Users > Add user mit einer eigenen echten E-Mail, einem neuen starken Passwort (mindestens 12 Zeichen) und bestätigter E-Mail erstellen. UUID dieses Kontos kopieren. Dann im SQL Editor ausführen (UUID ersetzen):

```sql
insert into public.basar_staff (id, username, role, permissions)
values ('HIER-UUID-EINTRAGEN', 'safa', 'big_admin', array[]::text[]);
```

4. Website öffnen, Team-Login, Benutzername safa oder E-Mail und das neue Passwort. Unter Konten & Rechte weitere Konten (Kunde, Schüler/Mitarbeiter, Lehrer, Admin) anlegen, Rechte wählen, Konten sperren oder Passwörter ändern. Big Admin ist vor Änderungen durch andere Konten geschützt; zusätzliche Big Admins werden nicht über die Website erstellt. Normale Admins brauchen das Recht Konten/Rechte und dürfen nur niedrigere Rollen und eigene freigegebene Rechte vergeben. Kunden haben keine Verwaltungsrechte. Die sechs Rechte entsprechen den tatsächlich implementierten Online-Modulen.
5. Erst nach Tests mit fiktiven Daten die Bestellpause unter Verwaltung aufheben. Anmeldung, Kontenerstellung, verbotene API-Aktionen, Bestellungen, Zahlung und Status auf zwei Geräten prüfen. Nicht für echte Kundendaten freigeben, solange Sicherheits- und Lasttests (u.a. Rate-Limiting, Löschkonzept) fehlen.

## Umfang und Grenzen
Online-Grundversion: vier Designs, Speisekarte, Warenkorb, Bestellnummern, Status, Abholmonitor für berechtigte Mitarbeiter, Kasse, Tagesumsatz, Produkte, Pause, Wartezeit, Konto- und Rechteverwaltung. Keine vollständige Ultra-Migration (Rechnungen, Lager, Rabatte etc. fehlen online). Alte PINs nicht verwenden. Die Zahlung wird nur erfasst. Kontoerstellung erfordert eine E-Mail und ein Passwort. Der erste Big Admin muss einmalig manuell eingerichtet werden. Keine automatische Einrichtung des ersten Admins, kein öffentliches Bootstrap-Endpunkt. JavaScript-Syntax geprüft; nicht im Live-System getestet oder veröffentlicht.
