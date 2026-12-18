#!/bin/bash
# backup.sh - copia um diretorio (ex: ISOs de PS2 do homelab) para outro destino.
#
# Uso: ./backup.sh
# Log: ~/backup_ps2.log (mude com a variavel BACKUP_LOG_FILE)

set -u

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "$SCRIPT_DIR/helper.sh" || { echo "[-] helper.sh not found" >&2; exit 1; }

LOG_FILE="${BACKUP_LOG_FILE:-$HOME/backup_ps2.log}"

# Guardados globalmente para o trap de interrupcao (Ctrl+C) conseguir logar
ORIGIN_DIR=""
DEST_DIR=""

# ---------- Utilitarios ----------

# Converte segundos em HH:MM:SS
format_duration() {
    local total="$1"
    printf '%02d:%02d:%02d' $((total / 3600)) $(((total % 3600) / 60)) $((total % 60))
}

# Registra uma linha no log. Falha ao logar nao deve derrubar o backup.
write_log() {
    local status="$1"
    local duration="$2"
    echo "$(date '+%F %T') | $status | $duration | $ORIGIN_DIR -> $DEST_DIR" >> "$LOG_FILE" 2>/dev/null \
        || echo "[!] Could not write to log: $LOG_FILE" >&2
}

fail() {
    echo "[-] $1" >&2
    exit 1
}

# ---------- Validacoes ----------

validate_origin() {
    [ -d "$ORIGIN_DIR" ] || fail "Origin does not exist or is not a folder: $ORIGIN_DIR"
    [ -r "$ORIGIN_DIR" ] || fail "No read permission on origin: $ORIGIN_DIR"
}

validate_destination() {
    # Se o destino nao existe (caminho digitado), tenta criar
    mkdir -p "$DEST_DIR" 2>/dev/null || fail "Could not create destination: $DEST_DIR"
    [ -w "$DEST_DIR" ] || fail "No write permission on destination: $DEST_DIR"

    # Resolve caminhos reais (links simbolicos, "..") antes de comparar
    local origin_real dest_real
    origin_real=$(realpath "$ORIGIN_DIR")
    dest_real=$(realpath "$DEST_DIR")

    [ "$origin_real" != "$dest_real" ] || fail "Origin and destination are the same folder."

    # Destino dentro da origem faria a copia se copiar infinitamente
    case "$dest_real/" in
        "$origin_real"/*) fail "Destination cannot be inside the origin folder." ;;
    esac
}

# ---------- Copia ----------

# REGRA DE NEGOCIO: e aqui que se muda COMO o backup e feito.
# rsync e preferido: ISOs sao arquivos grandes, e ele pula o que ja foi copiado
# e retoma copias interrompidas. -rt (sem permissoes/dono) evita erros em
# destinos exFAT/NTFS/FAT32 de HD externo.
# Para copiar so ISOs, adicione: --include='*/' --include='*.iso' --exclude='*'
copy_files() {
    if command -v rsync >/dev/null 2>&1; then
        rsync -rt --partial --info=progress2 "$ORIGIN_DIR"/ "$DEST_DIR"/
    else
        # "/." copia tambem arquivos ocultos e funciona com a pasta vazia
        cp -r "$ORIGIN_DIR"/. "$DEST_DIR"/
    fi
}

# ---------- Fluxo principal ----------

# Ctrl+C / kill: registra no log que o backup ficou incompleto
on_interrupt() {
    echo
    echo "[!] Backup interrupted."
    write_log "INTERRUPTED" "$(format_duration "$SECONDS")"
    exit 130
}

main() {
    trap on_interrupt INT TERM

    ORIGIN_DIR=$(select_folder "Select Origin Folder") || fail "No origin selected. Cancelled."
    DEST_DIR=$(select_folder "Select Destination Folder") || fail "No destination selected. Cancelled."

    validate_origin
    validate_destination

    echo "[*] Backup: $ORIGIN_DIR -> $DEST_DIR"

    # SECONDS e uma variavel do bash que conta os segundos desde o inicio do script
    if copy_files; then
        write_log "SUCCESS" "$(format_duration "$SECONDS")"
        echo "[+] Backup completed in $(format_duration "$SECONDS")"
    else
        write_log "FAILED" "$(format_duration "$SECONDS")"
        fail "Backup failed (disk full? permission? drive disconnected?). See $LOG_FILE"
    fi
}

main
