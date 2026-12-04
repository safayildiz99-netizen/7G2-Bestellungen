# V5 – 7G2 Logo und separater Abholmonitor

Dieses Paket basiert auf V4. Keine SQL-Migration, keine neuen Schlüssel, keine Änderungen an bestehenden Daten. Die vier bisherigen Banner bleiben erhalten. Das neue Logo befindet sich in `public/7g2-logo.webp` (WebP mit Transparenz). 

## Abholmonitor teilen
1. Mit einem berechtigten Teamkonto anmelden (Recht `monitor` oder `orders`, Big Admin automatisch).
2. In der Navigation **Abholanzeige öffnen** (alternativ Abholmonitor → Abholmonitor in eigenem Fenster öffnen) klicken. Pop-ups ggf. erlauben.
3. Das Fenster im Präsentationsprogramm als Fenster oder Browser-Tab auswählen, nicht den gesamten Bildschirm. Optional auf Vollbild klicken, sofern vom Browser unterstützt.
4. Hauptfenster geöffnet und angemeldet lassen. Nur Bestellnummern mit Status Neu/In Vorbereitung bzw. Abholbereit werden angezeigt; abgeholte, stornierte, archivierte und Testbestellungen ausgeschlossen. Abholmonitor kann keine Daten verändern. Keine Zugangstokens werden zwischen Fenstern übertragen. Die Hauptseite fragt alle drei Sekunden die bestehende authentifizierte Monitor-API ab. Browser können Hintergrund-Timer verzögern. Bei Verbindungsfehlern werden Nummern ausgeblendet, ebenso bei Abmeldung oder nach 15 Sekunden ohne Aktualisierung. Bei automatischer Abmeldung nach 15 Minuten Inaktivität endet die Anzeige; erneut anmelden und Anzeige öffnen.

## Stabilität und Tests
Vorübergehende Serverfehler bei der Sitzungsprüfung führen nicht mehr automatisch zum Logout; echte 401/403 weiterhin schon. Eine verspätete Antwort darf eine geänderte Sitzung nicht überschreiben. API-Fehler enthalten HTTP-Status. Die genaue Ursache der vom Nutzer gemeldeten sonstigen Website-Störung ist nicht bekannt. 18 simulierte API-Tests, bestehender Inline-Browser-Smoke-Test und Inline-Monitor-Test erfolgreich. Echte Popup-Navigation wurde in der Testumgebung blockiert; `tests/monitor-smoke.py` ist für einen normalen Browser zur Prüfung des vollständigen Popup-Ablaufs enthalten. Noch nicht live auf Vercel installiert oder mit der tatsächlichen Datenbank end-to-end getestet. 

## Installation
ZIP entpacken und in das bestehende Repository übernehmen (insbesondere `public/`, `api/`). Erst geschützte Vorschau testen, danach veröffentlichen. Keine SQL-Datei erneut ausführen. 

---

# AKTUELLE VERSION: Betriebsupdate V4

**Installation, neuer Funktionsumfang und Tests: [README-v4-DE.md](README-v4-DE.md).** Die folgenden Hinweise dokumentieren die vorherige Version und gelten nur, soweit sie nicht durch V4 ersetzt wurden.

## Änderungsupdate
Öffentliche Bestell- und Abhol-QR-Codes sowie das Glücksrad entfernt. Abholung weiterhin über die normale Bestellverwaltung. QR-Code ausschließlich bei optionaler 2FA-Einrichtung. Keine Datenbankmigration nötig. Die alte Datei `public/qr.png` im GitHub-Repository löschen.

# 7G2 FirmaDesk Ultra – Advanced Online

Update for the existing GitHub/Vercel project `7g2bestellen` and existing Supabase database. The source of the preceding Ultra ZIP, four banner designs, product images, API, POS, reports and existing roles are retained and extended. No API keys, passwords or database dumps are included.

## Installation (existing 7G2 project)

**The database extensions have already been applied to the live Supabase project on 2 December 2026.** The 13 application tables have RLS enabled, the public role cannot read the team records or call the merge RPC, and the service role can call the new order RPC. Three staff profiles, one order, six products and one snapshot were present after the migration. The existing settings, product prices and order data were not reset. No new user password was set. Do not execute SQL again unnecessarily.

1. Download and unpack this ZIP. In the existing GitHub repository, replace the `api` and `public` files with the same folder structure. Keep the four images `banner0.webp`–`banner3.webp` and product images. Include `vercel.json`. Do not upload `.env` files or secret keys.
2. Commit changes on a separate test branch first. Vercel should build a protected Preview. Set the already existing Supabase variables for the intended environment; never expose `SUPABASE_SECRET_KEY` in public assets. Preview currently needs its own protected environment configuration. A separate Supabase test database is recommended before running actual write tests. The production database is already migrated, but the live Vercel code has **not** been updated by this delivery.
3. Vercel: framework Other, root `./`, output `public`, no build or install command. Test the preview before promoting/committing to main. Do not replace the site with the old offline single-file edition.
4. Log in using existing username and password. The new menus are **Team & Schichten**, **Erweiterte Verwaltung**, **Systemdiagnose**, and personal view settings. Big Admin has access; new employee rights are individually assignable, not automatically granted to existing employees. Select rights in Konten & Rechte. A cashier-only account still cannot access team management, diagnostics or administrative actions without permission.
5. Do not enable 2FA on the only administrator until you have tested enrollment, login and recovery with a test account and secured access to the Supabase dashboard. The implementation uses native Supabase TOTP and the verified JWT AAL claim; setup is optional. No user has been enrolled by the update. A 15-minute inactivity timeout is enforced in the website client; server sessions still follow Supabase token expiry and revocation. No four-digit public login/password should be used.

## Database files
- `advance.sql`: additive Advanced schema and routines (already applied in production). Contains staff UI settings, MFA flag, bestseller marker, pickup time, merged and archived order flags, protected team records, login attempt counter, merge and preorder RPCs, and unique indexes. All new tables are private to the server role, with RLS enabled; application permissions are checked in the API.
- `backup-cron.sql`: creates the daily Supabase pg_cron job at 02:00 UTC and snapshot function (already installed). The first snapshot was executed successfully. The snapshot is within the same database, not an external disaster recovery backup. It contains internal application data, not Auth passwords. Keep an encrypted, separate external backup and define retention with the school. The job has not yet been observed running on its future schedule. Existing daily snapshot rows are not overwritten.
- `upgrade.sql`: preceding Ultra migration, retained for reference and corrected for the earlier PostgreSQL keyword issue. Do not run on the already upgraded production DB.

## Feature map and limitations
| Requested feature | Implementation |
| --- | --- |
| Schnellverkauf ohne Name | Existing optional POS name, server fallback Vor Ort |
| 5 / 10 / 20 / 50 € | Quick tender buttons, change calculation |
| Produktkombinationen & Menüs | Saved bundles of existing products; sauces selected at add time |
| Bestellungen zusammenführen | Atomic RPC for two new, unpaid orders without discounts/tips or pickup time; old number retained as canceled/merged |
| Virtuelle Kassenlade | Simulated opening and audit entry, no hardware |
| Kundenanzeige | Second browser window on the same origin/device via BroadcastChannel; no second-device remote mirroring |
| Bestellnummer vorlesen | Optional browser speech on newly ready order |
| Schichtplanung | Teacher/admin schedule assignment |
| Arbeitszeiten | Start/stop records with one open timer per account |
| Aufgaben | Assignment and completion |
| Team-Chat | Authorized team messages with 8-second polling |
| Lehrer-Kontrollbereich | Permission-filtered overview and team management |
| Individuelle Startseite | Per-user permitted page stored on server |
| Mitarbeiter-PIN-Wechsel | Existing local PIN lock retained, account switching uses full logout/login; dedicated secure PIN-only switching NOT implemented |
| Rechtevorlagen | Save and apply template; backend filters allowed permissions |
| Kundensicht | Real public view in separate window, without the team token |
| Mitarbeitersicht | Read-only permission/menu preview for selected account, not impersonation |
| Änderungsverlauf | Before/after snapshots for product, settings and role changes made through this API; not a comprehensive immutable DB audit |
| Gelöschte Produkte wiederherstellen | Reactivate deactivated products only; physically deleted rows are not reconstructed |
| Menüreihenfolge | Per-account menu arrangement |
| Bestellnummern zurücksetzen | Existing collision-safe next-number setting only above highest existing order; does not reuse historical numbers |
| Testbestellungen gesammelt löschen | Archived/hidden, not physically deleted; preserves audit trail and financial references |
| Zentrale Einstellungen | Existing admin plus extension management pages |
| Vorbestellung mit Abholzeit | Optional requested pickup time within 24 hours; no reservation capacity guarantee |
| Bestseller | Product flag and public badge |
| Kombinationsangebote | Bundled products at current individual prices; fixed-price discounted bundles NOT implemented |
| Kundenfeedback | One rating/comment per order with private ticket token |
| Restbestände live | Exact finite stock, menu polling; existing stock logic |
| DE / EN | Partial public UI translation and separate welcome text; products, sauces, all status texts and internal UI are not fully translated |
| Willkommensnachrichten | Editable German and English messages |
| Offline-Kasse | Local non-financial draft storage and manual reconnection/review using the same request ID; no offline payment booking or automatic full sync |
| Internetanzeige | Browser connectivity and successful API call indicator, not a continuous guaranteed internet test |
| Automatische Datensicherung | Scheduled server-side daily in-database snapshot, no external backup/automatic restore |
| Zwei-Faktor-Anmeldung | Optional native Auth TOTP enrollment and server AAL check in code; actual enrollment/recovery not live tested |
| Loginversuche | Database counter: up to 12 requests per account/name in 10 minutes, plus existing Auth limits; hosting-level/IP limits still advisable |
| Inaktivität | Client-side automatic logout after 15 min; no separate server-side inactivity clock |
| Systemdiagnose | Authenticated API/database read checks, not full uptime/security monitoring |
| Geschützter Testbereich | Existing test flag and separate entry into test POS; independent staging DB and protected Vercel Preview must still be configured |

## Tests performed
- Node syntax checks: API, browser JS and inline HTML scripts.
- `node --test tests/api.test.cjs`: 9 simulated API tests passed (guest and cashier restrictions, team data ownership, atomic merge call, MFA gate, login limiter, stock field, removed QR endpoint, preorder RPC).
- Authenticator QR generation was tested with a mocked canvas in the previous release; actual MFA enrollment still requires testing.
- Live Supabase: migration successful, table counts/permissions verified, snapshot executed, cron job active. No live test orders, payments or MFA enrollments created.
- Browser smoke test could not run because Chromium blocked navigation (`ERR_BLOCKED_BY_ADMINISTRATOR`). No end-to-end UI test or production deployment performed. Existing Supabase warnings remain (public execution of pre-existing auto-RLS function, leaked password protection). The new private tables deliberately have no client policies because all access is via the server API.

Before the actual event: verify existing admin login, user creation and permission changes, only-cashier view, online order and payment on two devices, refunds, shift close, server logs, manual pickup, product stock and backup recovery. Use test mode and synthetic names; no actual pupil/customer data during testing. The system is a school-event application, not a certified fiscal POS or payroll system. Do not treat this as an assurance of compliance or full production security.
