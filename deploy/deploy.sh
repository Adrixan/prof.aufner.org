#!/usr/bin/env bash
# Deployment prof.aufner.org -> https://prof.aufner.org
#
# Deployt den committeten Stand von main per tar ueber SSH (auf dem Server gibt es kein rsync).
# Ablauf: Preflight, Build aus git archive, Backup des Webroots (lokal), Upload, Smoke-Test,
#         bei Fehler automatischer Rollback, danach Entfernen veralteter Dateien.
#
# Aufruf:  deploy/deploy.sh [-n|--dry-run]
# Konfig:  DEPLOY_HOST (SSH-Alias, Default aufner.org), DEPLOY_DIR (Default prof.aufner.org,
#          relativ zum SSH-Home), DEPLOY_URL (Default https://prof.aufner.org).
#          DEPLOY_VIA (optional): SSH-Alias eines Jumphosts. SSH laeuft dann per -J ueber diesen Host,
#          die Smoke-Tests (curl) werden ebenfalls auf dem Jumphost ausgefuehrt.
#          Beispiel: DEPLOY_VIA=m11x deploy/deploy.sh
# Keine Zugangsdaten im Skript: Authentifizierung laeuft ueber ~/.ssh/config und den SSH-Key.
#
# Gesperrte Pfade (/.git/HEAD, /.htaccess, /deploy/ ...) werden nie per HTTP angefragt: solche Anfragen sehen aus wie
# Scanner-Traffic, und der Host sperrt danach vermutlich die Quell-IP auf allen Ports (2026-10-13/14 beobachtet).
# Stattdessen prueft das Skript ueber SSH, dass die .htaccess auf dem Server der gebauten gleicht (Sperrregeln fuer
# Dot-Pfade, deploy/ und *.md), dass jede hochgeladene Datei unveraendert ankam und dass kein Repo-Material im Webroot liegt.

set -euo pipefail

HOST="${DEPLOY_HOST:-aufner.org}"
REMOTE_DIR="${DEPLOY_DIR:-prof.aufner.org}"
SITE_URL="${DEPLOY_URL:-https://prof.aufner.org}"
VIA="${DEPLOY_VIA:-}"
BRANCH="main"
KEEP_BACKUPS=10

# Nur diese Pfade werden deployt (Allowlist): alles andere im Repo (.agents/, *.md, deploy/, .gitignore ...) bleibt
# privat, auch wenn es neu dazukommt. Neue Seiten oder Ordner hier eintragen.
INCLUDE=(.htaccess .well-known 404.html apple-touch-icon.png datenschutz favicon-32.png favicon.svg fonts index.html
         llms.txt media publisher robots.txt scripts.js sitemap.xml styles.css)
# Getrackt, aber bewusst nie auf dem Server
REPO_ONLY=(.agents .gitattributes .gitignore .gitmodules deploy)
# Alte Artefakte frueherer Deployments, die auf dem Server entfernt werden (nur diese Pfade, ohne rm -rf).
# .agents/ und die *.md-Dateien kamen bis 2026-12-12 mit dem git archive auf den Server.
LEGACY_FILES=(media/Prof.Aufner.portrait.jpg .gitignore .gitmodules .gitattributes .agents/session-handoff.md
              .agents/project-state.md .agents/plan.md .agents/to-do.md AGENTS.md CLAUDE.md brand-strategy.md socials.md)
# datenschutz/ is live again since 2026-11-06 (Google OAuth verification, comment processing)
LEGACY_DIRS=(.kilocode/glm5-instructions .kilocode .agents impressum ki-transparenz)
# Darf nach dem Deploy nicht im Webroot liegen (Pruefung ueber SSH, nicht per HTTP)
FORBIDDEN=(.git .agents .gitignore .gitmodules .gitattributes deploy AGENTS.md CLAUDE.md impressum ki-transparenz)

DRY_RUN=0
case "${1:-}" in
    -n|--dry-run) DRY_RUN=1 ;;
    "") ;;
    *) echo "Unbekannte Option: $1 (erlaubt: -n | --dry-run)" >&2; exit 2 ;;
esac

log()  { printf '[deploy] %s\n' "$*"; }
warn() { printf '[deploy] WARNUNG: %s\n' "$*" >&2; }
die()  { printf '[deploy] FEHLER: %s\n' "$*" >&2; exit 1; }
remote() { ssh "${SSH_OPTS[@]}" "$HOST" "$@"; }

ROOT="$(git rev-parse --show-toplevel)"
cd "$ROOT"
# Eine gemultiplexte SSH-Verbindung fuer den ganzen Lauf: der Host sieht einen Login statt rund 20,
# was Sperren durch Brute-Force-Schutz (fail2ban) vermeidet. Der Socket liegt ausserhalb von $WORK,
# weil $WORK weiter unten neu angelegt wird. Wird beim Beenden wieder geschlossen.
mkdir -p "$ROOT/.scratch"
SSH_OPTS=(-o BatchMode=yes -o ConnectTimeout=15 -o ControlMaster=auto
          -o ControlPath="$ROOT/.scratch/ssh-deploy.sock" -o ControlPersist=120)
[ -n "$VIA" ] && SSH_OPTS+=(-J "$VIA")
# Zweite gemultiplexte Verbindung zum Jumphost fuer die curl-Smoke-Tests (nur bei DEPLOY_VIA).
VIA_OPTS=(-o BatchMode=yes -o ConnectTimeout=15 -o ControlMaster=auto
          -o ControlPath="$ROOT/.scratch/ssh-via.sock" -o ControlPersist=120)
trap 'ssh "${SSH_OPTS[@]}" -O exit "$HOST" >/dev/null 2>&1 || true
      [ -n "$VIA" ] && ssh "${VIA_OPTS[@]}" -O exit "$VIA" >/dev/null 2>&1 || true' EXIT
# curl lokal oder (bei DEPLOY_VIA) auf dem Jumphost. Der Host antwortet dem Standard-User-Agent von curl
# seit Dezember 2026 mit 403; die Smoke-Tests senden deshalb einen Desktop-Browser-User-Agent (nie einen Crawler-UA).
SMOKE_UA='Mozilla/5.0 (X11; Linux x86_64; rv:140.0) Gecko/20100101 Firefox/140.0'
vcurl() {
    if [ -n "$VIA" ]; then
        ssh "${VIA_OPTS[@]}" "$VIA" "curl -A $(printf '%q' "$SMOKE_UA") $(printf '%q ' "$@")"
    else
        curl -A "$SMOKE_UA" "$@"
    fi
}
WORK="$ROOT/.scratch/deploy"
BUILD="$WORK/build"
BACKUPS="$ROOT/.scratch/deploy-backups"
STAMP="$(date +%Y%m%d-%H%M%S)"

# ---------------------------------------------------------------- Preflight
[ "$(git branch --show-current)" = "$BRANCH" ] || die "Aktueller Branch ist nicht $BRANCH."
git diff --quiet && git diff --cached --quiet || die "Getrackte Aenderungen nicht committet."
git fetch -q origin 2>/dev/null || warn "git fetch fehlgeschlagen, Remote-Vergleich uebersprungen."
if git rev-parse -q --verify "origin/$BRANCH" >/dev/null; then
    [ "$(git rev-parse HEAD)" = "$(git rev-parse "origin/$BRANCH")" ] \
        || warn "HEAD weicht von origin/$BRANCH ab (nicht gepusht oder zurueck)."
fi
COMMIT="$(git rev-parse --short HEAD)"
log "Commit $COMMIT, Ziel $HOST:$REMOTE_DIR -> $SITE_URL${VIA:+ (via $VIA)}"
remote "true" || die "SSH-Verbindung zu $HOST fehlgeschlagen (Server nicht erreichbar oder IP gesperrt)."
remote "test -d '$REMOTE_DIR'" || die "Remote-Verzeichnis $REMOTE_DIR existiert nicht."

# ---------------------------------------------------------------- Build
rm -rf "$WORK"; mkdir -p "$BUILD" "$BACKUPS"
git archive HEAD -- "${INCLUDE[@]}" | tar -x -C "$BUILD"
(cd "$BUILD" && find . -type f | sed 's|^\./||' | LC_ALL=C sort) > "$WORK/manifest.new"
[ -s "$WORK/manifest.new" ] || die "Build ist leer."
for f in index.html styles.css .htaccess .well-known/security.txt datenschutz/index.html publisher/index.html; do
    grep -qx "$f" "$WORK/manifest.new" || die "Pflichtdatei $f fehlt im Build."
done
# Kein Repo-Material im Upload: Dot-Pfade nur .htaccess und .well-known/, keine Markdown-Dateien
bad="$(grep -vE '^(\.htaccess|\.well-known/[^/.][^/]*)$' "$WORK/manifest.new" | grep -E '(^|/)\.|\.md$' || true)"
[ -z "$bad" ] || die $'Repo-Material im Build (Allowlist pruefen):\n'"$bad"
# Die .htaccess muss die Sperrregeln enthalten, die frueher per HTTP-Probe geprueft wurden
for rule in '(^|/)\.(?!well-known(/|$)) - [R=404,L]' '^(deploy|scripts-internal)(/|$) - [R=404,L]' 'md|bak|orig'; do
    grep -qF "$rule" "$BUILD/.htaccess" || die ".htaccess ohne Sperrregel: $rule"
done
# Getrackte Eintraege ausserhalb von INCLUDE und REPO_ONLY: vermutlich vergessen
unlisted="$(git ls-tree --name-only HEAD | grep -vxF -f <(printf '%s\n' "${INCLUDE[@]}" "${REPO_ONLY[@]}") || true)"
[ -z "$unlisted" ] || warn "Getrackt, aber weder deployt noch als Repo-intern gelistet: $(echo $unlisted)"
(cd "$BUILD" && tr '\n' '\0' < "$WORK/manifest.new" | xargs -0 sha256sum) > "$WORK/checksums"
log "Build: $(wc -l < "$WORK/manifest.new") Dateien"

# ---------------------------------------------------------------- Stale-Liste
remote "cat '$REMOTE_DIR/.deploy-manifest' 2>/dev/null || true" > "$WORK/manifest.old"
LC_ALL=C sort -o "$WORK/manifest.old" "$WORK/manifest.old"
: > "$WORK/delete.files"
LC_ALL=C grep -vxFf "$WORK/manifest.new" "$WORK/manifest.old" >> "$WORK/delete.files" || true
for f in "${LEGACY_FILES[@]}"; do
    grep -qxF "$f" "$WORK/manifest.new" || echo "$f" >> "$WORK/delete.files"
done
LC_ALL=C sort -u -o "$WORK/delete.files" "$WORK/delete.files"

if [ "$DRY_RUN" -eq 1 ]; then
    log "Dry-Run. Hochzuladen:"; sed 's/^/    /' "$WORK/manifest.new"
    log "Auf dem Server zu entfernen (falls vorhanden):"
    { cat "$WORK/delete.files"; printf '%s/\n' "${LEGACY_DIRS[@]}"; } | sed 's/^/    /'
    exit 0
fi

# ---------------------------------------------------------------- Backup
BACKUP="$BACKUPS/prof.aufner.org-$STAMP.tar.gz"
remote "tar -C '$REMOTE_DIR' -czf - ." > "$BACKUP"
tar -tzf "$BACKUP" >/dev/null || die "Backup ist nicht lesbar: $BACKUP"
log "Backup: $BACKUP ($(wc -c < "$BACKUP") Bytes)"
ls -1t "$BACKUPS"/prof.aufner.org-*.tar.gz | tail -n +$((KEEP_BACKUPS + 1)) | xargs -r rm -f --

rollback() {
    warn "Rollback auf Backup $BACKUP"
    tar -tzf "$BACKUP" | sed 's|^\./||' | grep -v '/$' | LC_ALL=C sort > "$WORK/backup.list" || true
    LC_ALL=C grep -vxFf "$WORK/backup.list" "$WORK/manifest.new" > "$WORK/rollback.rm" || true
    if [ -s "$WORK/rollback.rm" ]; then
        remote "cd '$REMOTE_DIR' && xargs -r -d '\n' rm -f --" < "$WORK/rollback.rm"
    fi
    remote "tar -xzf - -C '$REMOTE_DIR' --no-same-owner --no-overwrite-dir" < "$BACKUP"
    warn "Rollback abgeschlossen."
}

# ---------------------------------------------------------------- Upload
log "Upload ..."
tar -C "$BUILD" -cf - -T "$WORK/manifest.new" \
    | remote "tar -xf - -C '$REMOTE_DIR' --no-same-owner --no-same-permissions --no-overwrite-dir"

# ---------------------------------------------------------------- Smoke-Test
http_code() { vcurl -s -o /dev/null --max-time 20 -w '%{http_code}' "$1" || true; }
fail=0
check() {  # check <pfad> <erwarteter-code>
    local code; code="$(http_code "$SITE_URL$1")"
    if [ "$code" = "$2" ]; then log "  ok   $1 ($code)"; else warn "  FAIL $1 erwartet $2, erhalten $code"; fail=1; fi
}
log "Smoke-Test ..."
sleep 2
check / 200
for p in /styles.css /scripts.js \
         /fonts/inter-latin-400.woff2 /fonts/space-grotesk-latin-700.woff2 \
         /media/Prof.Aufner.Banner-768.webp /media/Prof.Aufner.Banner.png \
         /favicon.svg /robots.txt /llms.txt /sitemap.xml; do
    check "$p" 200
done
# Integritaet ueber SSH statt Probe-URLs: jede Datei (auch .htaccess und .well-known/security.txt) kam unveraendert an
if remote "cd '$REMOTE_DIR' && sha256sum -c --quiet" < "$WORK/checksums" > "$WORK/checksums.out" 2>&1; then
    log "  ok   $(wc -l < "$WORK/checksums") Dateien auf dem Server gleich dem Build (sha256, inkl. .htaccess)"
else
    warn "  FAIL Dateien auf dem Server weichen vom Build ab:"; sed 's/^/    /' "$WORK/checksums.out" >&2; fail=1
fi
body="$(vcurl -s --max-time 20 "$SITE_URL/" || true)"
case "$body" in *"Prof. Aufner"*"Zum Titel Prof."*) log "  ok   Startseite enthaelt erwarteten Inhalt" ;;
                *) warn "  FAIL Startseite ohne erwarteten Inhalt"; fail=1 ;; esac
case "$body" in *googleapis.com*|*ko-fi.com/prof_aufner/\?*) warn "  FAIL Drittanbieter-Referenz auf Startseite"; fail=1 ;; esac

if [ "$fail" -ne 0 ]; then
    rollback
    die "Smoke-Test fehlgeschlagen, Stand zurueckgesetzt. Details oben."
fi

# ---------------------------------------------------------------- Aufraeumen und Manifest
if [ -s "$WORK/delete.files" ]; then
    remote "cd '$REMOTE_DIR' && xargs -r -d '\n' rm -f --" < "$WORK/delete.files"
fi
for d in "${LEGACY_DIRS[@]}"; do remote "rmdir '$REMOTE_DIR/$d' 2>/dev/null || true"; done
# leere Verzeichnisse alter Manifest-Dateien entfernen
sed -n 's|/[^/]*$||p' "$WORK/delete.files" | LC_ALL=C sort -u -r \
    | while read -r d; do [ -n "$d" ] && remote "rmdir '$REMOTE_DIR/$d' 2>/dev/null || true" < /dev/null; done
# Weiche Pruefungen (nur Warnung)
hdrs="$(vcurl -sI --max-time 20 "$SITE_URL/" | tr -d '\r' | tr 'A-Z' 'a-z')"
for h in content-security-policy x-content-type-options referrer-policy permissions-policy cross-origin-opener-policy strict-transport-security; do
    case "$hdrs" in *"$h:"*) log "  ok   Header $h" ;; *) warn "Header $h fehlt (greift .htaccess?)" ;; esac
done
# Kein Repo-Material und keine entfernten Seiten im Webroot (SSH, keine HTTP-Probe)
left="$(remote "cd '$REMOTE_DIR' && for p in $(printf "'%s' " "${FORBIDDEN[@]}"); do [ -e \"\$p\" ] && echo \"\$p\"; done; \
    find . -maxdepth 1 -name '*.md' | sed 's|^\./||'; true" < /dev/null)"
if [ -z "$left" ]; then log "  ok   kein Repo-Material im Webroot"; else warn "Im Webroot liegt noch: $(echo $left)"; fi
# Google OAuth verification: privacy policy and app home page must stay reachable
for p in /datenschutz/ /publisher/; do
    c="$(http_code "$SITE_URL$p")"
    case "$c" in 200) log "  ok   $p erreichbar" ;; *) warn "$p nicht erreichbar ($c): Google-Verifizierung braucht die Seite" ;; esac
done
c="$(vcurl -s -o /dev/null --max-time 20 -w '%{http_code} %{redirect_url}' "https://www.${SITE_URL#https://}/" || true)"
case "$c" in "301 $SITE_URL/") log "  ok   www -> Apex (301)" ;; *) warn "www-Redirect nicht wie erwartet: $c" ;; esac

remote "cat > '$REMOTE_DIR/.deploy-manifest'" < "$WORK/manifest.new"
log "Fertig: $COMMIT live auf $SITE_URL"
