#!/bin/bash
# ============================================================
#   Pterodactyl Auto Node Creator
#   Dibuat khusus untuk SC INSTAL PANEL TELE Bot
#   Jalankan SETELAH panel & wings ter-install di VPS
# ============================================================

RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m'

log()    { echo -e "${GREEN}[✓]${NC} $1"; }
warn()   { echo -e "${YELLOW}[!]${NC} $1"; }
error()  { echo -e "${RED}[✗]${NC} $1"; exit 1; }
info()   { echo -e "${BLUE}[*]${NC} $1"; }

# ── Ambil input dari stdin (dikirim bot via SSH stream) ──────
read -r FQDN     || FQDN=""
read -r RAM      || RAM="8000"
read -r DISK     || DISK="8000"
read -r LOC_SHORT || LOC_SHORT="SGP"
read -r NODE_NAME || NODE_NAME="MainNode"

# Validasi
[ -z "$FQDN" ]   && error "FQDN kosong, kirim domain node!"
[ -z "$RAM" ]    && RAM=8000
[ -z "$DISK" ]   && DISK=$RAM

PANEL_DIR="/var/www/pterodactyl"
[ ! -d "$PANEL_DIR" ] && error "Panel Pterodactyl tidak ditemukan di $PANEL_DIR"

cd "$PANEL_DIR" || error "Tidak bisa masuk ke direktori panel"

info "Membuat Location: $LOC_SHORT ..."

php artisan tinker --execute="
use Pterodactyl\Models\Location;
\$loc = Location::firstOrCreate(
    ['short' => '${LOC_SHORT}'],
    ['long'  => '${LOC_SHORT} - Auto Created']
);
echo 'LOCID:'.\$loc->id.PHP_EOL;
" 2>/dev/null

LOC_ID=$(php artisan tinker --execute="
use Pterodactyl\Models\Location;
echo Location::where('short','${LOC_SHORT}')->value('id') ?? 1;
" 2>/dev/null | grep -oE '[0-9]+' | tail -1)

[ -z "$LOC_ID" ] && LOC_ID=1
log "Location ID: $LOC_ID"

info "Membuat Node: $NODE_NAME ($FQDN) ..."

php artisan tinker --execute="
use Pterodactyl\Models\Node;
use Illuminate\Support\Str;
if (Node::where('fqdn','${FQDN}')->exists()) {
    echo 'NODE_EXISTS'.PHP_EOL;
} else {
    Node::create([
        'uuid'                => Str::uuid()->toString(),
        'public'              => true,
        'name'                => '${NODE_NAME}',
        'description'         => 'Auto-created by bot',
        'location_id'         => ${LOC_ID},
        'fqdn'                => '${FQDN}',
        'scheme'              => 'https',
        'behind_proxy'        => false,
        'memory'              => ${RAM},
        'memory_overallocate' => 0,
        'disk'                => ${DISK},
        'disk_overallocate'   => 0,
        'upload_size'         => 100,
        'daemon_sftp'         => 2022,
        'daemon_listen'       => 8080,
        'daemon_base'         => '/var/lib/pterodactyl/volumes',
    ]);
    echo 'NODE_CREATED'.PHP_EOL;
}
" 2>/dev/null

log "Node selesai dibuat!"
info "Generating wings config..."

NODE_ID=$(php artisan tinker --execute="
use Pterodactyl\Models\Node;
echo Node::where('fqdn','${FQDN}')->value('id') ?? 1;
" 2>/dev/null | grep -oE '[0-9]+' | tail -1)

[ -z "$NODE_ID" ] && NODE_ID=1

php artisan p:node:configuration "$NODE_ID" > /etc/pterodactyl/config.yml
chmod 600 /etc/pterodactyl/config.yml

log "Config wings berhasil di-generate (Node ID: $NODE_ID)"
info "Restart wings..."

systemctl restart wings
sleep 3

if systemctl is-active --quiet wings; then
    log "Wings berhasil jalan!"
else
    warn "Wings mungkin belum jalan, cek manual: systemctl status wings"
fi

echo ""
echo -e "${GREEN}============================================${NC}"
echo -e "${GREEN}  Instalasi Node Selesai!${NC}"
echo -e "${GREEN}  FQDN   : ${FQDN}${NC}"
echo -e "${GREEN}  RAM    : ${RAM} MB${NC}"
echo -e "${GREEN}  Disk   : ${DISK} MB${NC}"
echo -e "${GREEN}  Node ID: ${NODE_ID}${NC}"
echo -e "${GREEN}============================================${NC}"
