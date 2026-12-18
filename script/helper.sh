#!/bin/bash
# helper.sh - funcoes de interface (selecao de pastas) usadas pelo backup.sh

# Retorna 0 se existe um ambiente grafico disponivel (X11 ou Wayland)
has_display() {
    [ -n "${DISPLAY:-}" ] || [ -n "${WAYLAND_DISPLAY:-}" ]
}

# Garante que o zenity esta instalado. Se nao estiver, oferece instalar.
# Retorna 0 se o zenity pode ser usado, 1 caso contrario.
ensure_zenity() {
    command -v zenity >/dev/null 2>&1 && return 0

    echo "[-] 'zenity' (GUI) not found." >&2
    read -rp "[?] Install it now? (Y/n) " answer

    # Enter vazio conta como "sim"
    if [ -n "$answer" ] && [[ ! "$answer" =~ ^[Yy]$ ]]; then
        return 1
    fi

    # Se for usar outro gerenciador de pacotes, adicione um elif aqui
    if command -v apt >/dev/null 2>&1; then
        sudo apt update && sudo apt install -y zenity >&2
    elif command -v dnf >/dev/null 2>&1; then
        sudo dnf install -y zenity >&2
    elif command -v pacman >/dev/null 2>&1; then
        sudo pacman -S --noconfirm zenity >&2
    else
        echo "[-] No supported package manager. Install 'zenity' manually." >&2
        return 1
    fi

    # Confirma que a instalacao realmente funcionou
    command -v zenity >/dev/null 2>&1
}

# Pergunta o caminho digitando (usado quando nao ha interface grafica)
ask_folder_in_terminal() {
    local title="$1"
    local path
    read -rp "$title (type the absolute path): " path
    echo "$path"
}

# Abre o seletor de pasta e imprime o caminho escolhido.
# Retorna 1 se o usuario cancelar ou nao informar nada.
select_folder() {
    local title="$1"
    local folder

    if has_display && ensure_zenity; then
        # zenity retorna codigo != 0 quando o usuario clica em Cancelar
        folder=$(zenity --file-selection --directory --title="$title") || return 1
    else
        folder=$(ask_folder_in_terminal "$title")
    fi

    [ -n "$folder" ] || return 1
    echo "$folder"
}
