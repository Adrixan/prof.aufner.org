# Session-Handoff prof.aufner.org (2026-10-13)

## Trajektorie
Auftrag: Repo an Styleguide "Bioluminescent Night" und AT/EU-Recht anpassen (Audit, Styleguide, Recht, Security, Verifikation). Plan wurde im Plan-Modus freigegeben. Umsetzung auf Branch `feat/styleguide-legal`, nicht gepusht, nicht gemergt.

## Entscheidungen des Auftraggebers
- Hero-Foto (portrait.jpg) aus dem Hero entfernt und aus dem Repo geloescht. Banner mit Anime-Figur bleibt als PNG unveraendert, WebP-Kopien (768 w, 1536 w) per `<picture>` ergaenzt.
- Unternehmens-Link korrigiert auf https://code-alongsi.de.
- Giphy und Bluesky als Social-Links ergaenzt.
- Hosting: git pull im Webroot, `.htaccess` als Primaerkonfig (Live-Server meldet nginx, Wirksamkeit ungeprueft).

## Stand
Commits auf Branch: Fonts, Styles, HTML-Refactor, SEO-Assets, Legal-Seiten, Security-Konfig, zwei kleine Fixes. Arbeitsdateien und Messungen in `.scratch/` (audit.md, contrast.md, verification.md, werbekennzeichnung.md, future-features-todo.md, gen_pages.py). `.scratch/` und `*.md` sind in .gitignore.

## Offene Entscheidungen
- Rechtstexte: alle [TODO]-Platzhalter ausfuellen, rechtliche Pruefung (AT), Entwurfshinweise entfernen.
- Zuordnung Code-Alongside als Betreiber der Website (§ 14 UGB) klaeren.
- HSTS-Preload entscheiden.
- Banner traegt sichtbares Gemini-Wasserzeichen unten rechts: KI-Transparenz-Text bestaetigen.

## Naechste Schritte
1. Platzhalter fuellen (siehe Abschlussbericht).
2. Branch reviewen, mergen, deployen.
3. Live-Header mit Befehlen aus `deploy/README.txt` pruefen, ggf. nginx-Snippet im Hosting eintragen.
4. Lighthouse und `curl -I` gegen Live wiederholen.
5. security.txt-Kontakt eintragen, Netcup-AVV abschliessen, Logfile-Speicherdauer festlegen.

## Update Deployment (2026-10-13)
- Branch feat/styleguide-legal nach main gemergt und nach origin gepusht.
- Deploy-Skript: `deploy/deploy.sh` (Dry-Run mit `-n`). SSH-Alias `aufner.org`, Zielordner `prof.aufner.org` im Account-Root (Plesk, nginx als Proxy vor Apache, `.htaccess` greift). Ablauf: Build aus git archive HEAD, lokales Backup in `.scratch/deploy-backups/`, tar-Upload, Smoke-Test, automatischer Rollback bei Fehler, danach Entfernen veralteter Dateien, Manifest `.deploy-manifest` auf dem Server.
- Standing Order des Auftraggebers: nach jeder abgeschlossenen und geprueften Aenderung auf main mit dem Skript deployen.
- Live-Messung: Lighthouse mobil 99/100/100/100, desktop 100/100/100/100, axe 0 Violations, keine Drittanfragen, Header vollstaendig, HSTS einfach (vom Host).
- Live noch sichtbar: [TODO]-Platzhalter und Entwurfshinweise in Impressum, Datenschutz, KI-Transparenz sowie "Zum Titel Prof." auf der Startseite.

## Update Impressum (2026-10-13)
- Impressum auf Wunsch entfernt (Seite, Footer-Links, Sitemap). /impressum/ liefert live 404.
- Code-Alongside komplett entfernt (Websites-Karte, Datenschutz-Verweis). Marke Prof. Aufner = Privatperson.
- Verantwortlichen-Angaben nur als [TODO] in Datenschutz Abschnitt 1. Rechtlicher Hinweis ausgesprochen: § 25 MedienG und bei Werbung § 5 ECG verlangen eine Anbieterkennzeichnung.
- deploy.sh: Aufraeumen laeuft vor den weichen Pruefungen, ssh-stdin-Bug im Loop behoben.

## Update Rechtsseiten (2026-10-13, Commit f4f33c0)
- Datenschutz und KI-Transparenz entfernt (404 live), wie vorher das Impressum. Footer enthaelt nur noch Marke, Tagline, Titel-Fussnote und Copyright.
- Code-Alongside als Websites-Karte wieder da ("Mein Unternehmen fuer IT- und Informationssicherheitsberatung"), ohne Markenbeziehung.
- Rechtshinweis (§ 25 MedienG, § 5 ECG, Art. 13 DSGVO) ausgesprochen, Entscheidung beim Auftraggeber. Texte sind in Git-Historie (8adec69) abrufbar.
- security.txt hat weiterhin Platzhalter-Kontakt.

## Update Bots, Wasserzeichen, security.txt (2026-10-13, Commits eec17bd, 2a3c0b0)
- Gemini-Zeichen im Banner per Inpainting entfernt (1404 px), WebP neu erzeugt. Original liegt lokal in .scratch/Banner.original.png und in der Git-Historie. Unsichtbares SynthID-Wasserzeichen bleibt technisch bestehen.
- security.txt: Contact mailto:prof@aufner.org.
- robots.txt: alle Crawler und KI-Agenten explizit erlaubt, Content-Signal search/ai-input/ai-train=yes. Neu: llms.txt, meta robots ohne Snippet-Limits, JSON-LD (WebSite, Person).
- NICHT DEPLOYT: aufner.org (<hosting IP>) antwortet auf Ping, verweigert aber alle TCP-Ports (22, 80, 443, 21, 8443), auch von einer unabhaengigen zweiten Quelle. Keine IP-Sperre gegen die Entwickler-IP, sondern serverseitiger Ausfall oder Sperre. netcup-Status zeigt keinen Webhosting-Vorfall. Naechster Schritt: Erreichbarkeit pruefen (ein Versuch), dann `deploy/deploy.sh`. Falls dauerhaft: netcup-Support oder Server-Control-Panel (SCP) pruefen, ob Plesk/sshd laufen und ob Firewall-Regeln alles ablehnen.
- Offen: nach Wiederherstellung `.scratch/botcheck.sh` mit Pausen testen (kein Burst) und pruefen, ob Host-Regeln (Fail2Ban, ModSecurity, Imunify) KI-Bots blocken.

## Update Deploy via Jumphost (2026-10-14, Commit 19e5e3e)
- Deploy-Skript: `DEPLOY_VIA=<ssh-alias>` leitet SSH per -J und die curl-Smoke-Tests ueber einen Jumphost. Deployment von eec17bd/2a3c0b0/19e5e3e ueber m11x erfolgreich, Live-Stand geprueft (Banner-Hash identisch, security.txt, robots.txt, llms.txt, JSON-LD).
- Ursache der Sperre: Der Host sperrt IPs, die Anfragen mit KI-Crawler-User-Agents senden (ClaudeBot, OAI-SearchBot; reproduziert). Meine Bot-UA-Tests haben die Entwickler-IP und danach m11x (<m11x IP>) gesperrt. Das widerspricht dem Ziel "KI-Bot-freundlich". Behebung nur im Plesk: IP-Adressensperre (Fail2Ban) Jails und Filter pruefen, Whitelist, ModSecurity/Imunify-Regeln. Danach beide IPs entsperren.
- Offen: Whitelist/Entsperrung von <school IP> und <m11x IP>. Die frueher notierte "unabhaengige zweite Quelle" (WebFetch) war vermutlich dieselbe IP.

## Housekeeping 2026-11-01
- `.scratch/` cleaned; audit.md, contrast.md, verification.md, werbekennzeichnung.md and future-features-todo.md are now in `~/Obsidian/Adrixan/Educator/prof.aufner.org/`. Only the newest deploy backup remains.

## Update 2026-11-06 (edu-publisher code session)
- Privacy policy `/datenschutz/` and app page `/publisher/` live (d8ce06d) for the Google OAuth verification of the
  Prof. Aufner Publisher and the comment processing of edu-publisher. Footer links on all pages. deploy.sh no longer
  deletes `datenschutz/`; its smoke test expects both pages with 200. Rules in AGENTS.md "Legal pages".
- Peter still: consent screen URLs, DNS TXT for aufner.org at Porkbun (Search Console domain property), demo video,
  resubmit. Details in edu-publisher `.agents/session-handoff.md`.

## Update 2026-11-14 (D14 A, provider disclosure)
- Trajectory: Peter decided D14 A in `~/code/.agents/archive/open-tasks-2026-11-15.md` (saved 18:24). Section 1 of `/datenschutz/` is
  now "Verantwortlicher und Offenlegung" with paragraph `#offenlegung`: § 25 MedienG / § 5 ECG, Peter Aufner, Graz,
  Österreich, prof@aufner.org, purpose (private educational offer, links to channels, voluntary Ko-fi support).
  "Stand" 14 November 2026. Commit 2a4c219, merge 4a819a7, pushed, deployed (smoke test green), live check with a
  desktop UA found the anchor. Rule recorded in AGENTS.md "Legal pages".
- Residual (known with option A, no action unless Peter reopens): § 5 Abs. 1 Z 2 ECG asks for a geographic address
  once the site counts as a commercial service; Graz alone meets § 25 MedienG for a small website.
- Open decisions: none from D14. Older open points in AGENTS.md (footer title wording, HSTS preload, Art. 50 AI Act) unchanged.
- Next steps: none for D14; wording should match peter.aufner.org (session "Code: peter.aufner.org" was sent the text).

## Update 2026-11-15 (web-modernize run)
- Trajectory: standing order 2026-11-11, timer `web-modernize`. `legacy-scan` on all frontend sources and the repo root: 0 findings
  (35 rules); scanner verified with a probe. The `scripts.js` scrollspy was checked against guide `scrollspy` and dropped
  (`scroll-target-group` is Chrome/Edge 140 only and still needs the IntersectionObserver fallback and JS for `aria-current`).
- No code change, no commit, no deploy. Report: `~/sync/ai/web-modernize/2026-11-15/prof.aufner.org.md`.
- Open: this file is uncommitted (includes the 2026-11-14 D14 update); commit it on `main` before the next deploy
  (`deploy/deploy.sh` needs a clean tree).
- Next steps: none from this run; future web work follows AGENTS.md "Web platform".

## Update 2026-11-15 (log retention, follow-up to D52)
- Trajectory: brief from Code (follow-up while doing D52 on peter.aufner.org, not a new decision of Peter's). `/datenschutz/`
  said "nach 14 Tagen gelöscht". Host check (one SSH session, chroot `~/logs/prof.aufner.org/`): rotation daily at about
  11:40, stats run about 11:49; `access_ssl_log` (current) -> `.processed` -> `.processed.1` .. `.14`. Oldest entry on
  2026-11-15 06:22 was 30 Oct 14:30, so entries live 15 to 16 days, not 15 as the brief guessed. nginx proxy logs are
  truncated daily by the stats run. peter.aufner.org and aufner.org have the same layout (14 rotated, oldest 30 Oct).
- Change: sentence now "Logfiles werden täglich rotiert; jeder Eintrag wird spätestens nach 16 Tagen gelöscht.", "Stand"
  15 November 2026. Commit 1310428, merge e25609e, pushed, deployed (smoke test green), live check with a desktop UA found
  the new text. Rule updated in AGENTS.md "Legal pages".
- Open decisions: none. Optional for Peter: shorten the rotation in Plesk (Websites & Domains > prof.aufner.org > Logs >
  Log Rotation) if a shorter promise is wanted; then change the page text with it.
- Next steps: none here; peter.aufner.org notice should say 16 days too (Code told).

## Open items moved from the retired decision list (2026-11-15)
The shared list `~/Obsidian/Adrixan/Open tasks.md` was retired on 2026-11-15 (archive `~/code/.agents/archive/open-tasks-2026-11-15.md`); these items had no other home.
- Peter, low: all hosting sites on the Netcup Plesk account share one system user (isolation between sites); decide whether to split them.

## ui-smells release (2026-12-12)
- Release agent R1, Peter's go "Proceed with release of all ui changes for all projects": merged `fix/ui-smells-2026-12-11` (`a96437e`: flat `panel` class instead of glass on content panels, header blur only in the sticky media query, no `fade-up` entrance animation, flat Fern section rule, no hover glow on link cards) into `main` as `6ed3e28`; dry run passed; pushed; deployed directly (SSH answered), smoke test green, live `6ed3e28`. Fix branch deleted (was local only).
- Open for Peter from the audit (`~/code/ui-smells-alle-bestehenden-uis-gege/reports/prof.aufner.org.md`): "Über mich" card grid (#6) and the tall link cards on mobile (#7), both layout changes.
- Note: the deploy builds from `git archive HEAD`, so `.agents/session-handoff.md` is uploaded too; `.htaccess` answers 404 for dot paths and `*.md`, so it is not served.

## Deploy fix and design items (2026-12-12)
- Trajectory: Peter (2026-12-12) "Fix the deployment for prof.aufner.org and deploy it" and "Design items: proceed with the best option" (relayed by the ui-smells release session).
- deploy.sh (b397d8f): no HTTP probes of `/.git/HEAD`, `/.gitmodules`, `/deploy/...`, `/.deploy-manifest` or `/.well-known/security.txt` (scanner-like, the likely trigger of the host's IP bans). Replacements over the existing SSH connection: `sha256sum -c` of all uploaded files on the server (covers `.htaccess` with its blocking rules and security.txt), a build-time check that `.htaccess` contains the dotfile, `deploy/` and `*.md` rules, and a check that no `.git`, `.agents`, `deploy`, `AGENTS.md`, `CLAUDE.md`, `*.md`, `impressum/`, `ki-transparenz/` sits in the webroot. Upload built from an allowlist (`INCLUDE` in deploy.sh; `git archive HEAD -- ...`): `.agents/` and repo files never ship; the build fails on dot paths besides `.htaccess`/`.well-known/` and on Markdown; tracked entries outside `INCLUDE` and `REPO_ONLY` raise a warning. New pages or folders must be added to `INCLUDE`. `deploy/README.txt` no longer lists curl probes of blocked paths.
- UI (801c825): "Über mich" is three plain sections (rules between them, three columns from 64 rem); social, community and website links are compact list rows below 48 rem and clickable cards above; `.article-body` restores list markers (blog and legal pages).
- Checked locally on 127.0.0.1 (Playwright, system Chromium, 390 and 1280 px, synthetic blog from edu-publisher): no console errors, no horizontal overflow, blur only on the sticky header, nine social rows 563 px tall on 390 px.
- Merge 7bc08d2, pushed, dry run, deployed directly (SSH answered): all checks green, `.agents/session-handoff.md` removed from the server, live 7bc08d2. Branch deleted.
- edu-publisher (724b46c, deployed): blog nav has "Websites", post titles on `/blog/` are h2, new `edupub.php blog-rebuild` re-rendered all 39 live posts plus index, feed and sitemap (article bodies byte-identical; backup `.scratch/deploy-backups/blog-before-rebuild-*.tar.gz`).
- Open: none from this order. Audit items #8, #9 stay kept.

## 2026-12-18: unslop Wave 2 (branch work/unslop)
- Trajectory: Wave 2 unslop polish on `work/unslop` (removed `.panel` chrome on `Unterstützen` in `index.html`; `styles.css` Space Grotesk weights `700` to `500`, removed `.btn-primary:hover` `--shadow-glow`; switched HTML font preload to `space-grotesk-latin-500.woff2`; hero banner image kept untouched for Peter).

## 2026-12-18: legal texts (Peter via Orchestrator: "add prof.aufner.org legal texts for me")
- Finding: no [TODO] placeholders were left in any live legal text (the request rested on the October state). The privacy policy already covers Art. 13 DSGVO (controller, purposes, legal bases, netcup as processor with AVV, no cookies or analytics, rights, complaint to the Datenschutzbehörde) and the § 25 MedienG / § 5 ECG paragraph (D14 A).
- Change: `#offenlegung` now names the "Grundlegende Richtung" explicitly (§ 25 Abs. 4 MedienG; a blog is not clearly covered by the small-website rule of Abs. 5), "Stand" 18. Dezember 2026. Merge 983adf3. Rule line added to AGENTS.md "Legal pages".
- Deploy fix: the first two deploys rolled back (smoke test 403 on every file). Cause: local umask 077 made the build files 0600 and they arrived so on the server. `deploy/deploy.sh` now normalises modes in the upload tar (`--mode='u+rwX,go+rX,go-w'`), 10741ba; a wrong first guess (curl User-Agent) was reverted (f2c0f21). Deploy c694d07 green, live check in a browser shows the new paragraph. The deploy also shipped the unslop Wave 2 merge (8f2d679).
- Not done, Peter's decision: a geographic address (§ 5 Abs. 1 Z 2 ECG, D14 A keeps it out), a separate Impressum page (removed by Peter 2026-10-13), UID/GISA/Firmenbuch (not applicable to this private brand). AI-transparency wording and HSTS preload were not part of the go.
- Postal address closed (Peter, 2026-12-18: "Leave it out"): D14 A confirmed while the site stays non-commercial; recorded in AGENTS.md "Legal pages". Revisit only if the site becomes commercial.
