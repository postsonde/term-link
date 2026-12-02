#!/usr/bin/env bash
# ==============================================================================
# RAW INTERFACE // postsonde
# Project:  term-link Installer & Manager (Debian / MX Linux / Ubuntu)
# Author:   postsonde.github.io
# License:  GNU GPLv3
# ==============================================================================
set -euo pipefail

# Dracula Palette (24-bit TrueColor)
PURPLE='\033[38;2;189;147;249m'
PINK='\033[38;2;255;121;198m'
CYAN='\033[38;2;139;233;253m'
GREEN='\033[38;2;80;250;123m'
YELLOW='\033[38;2;241;250;140m'
RED='\033[38;2;255;85;85m'
COMMENT='\033[38;2;98;114;164m'
BOLD='\033[1m'
NC='\033[0m'

info()  { echo -e "${CYAN}[>]${NC} $1"; }
ok()    { echo -e "${GREEN}[✓]${NC} $1"; }
warn()  { echo -e "${YELLOW}[!]${NC} $1"; }
error() { echo -e "${RED}[✗]${NC} $1" >&2; }

INSTALL_DIR="$HOME/.local/bin"
SCRIPT_NAME="term-link"
TARGET="$INSTALL_DIR/$SCRIPT_NAME"
CONFIG_DIR="${XDG_CONFIG_HOME:-$HOME/.config}/term-link"
CONFIG_FILE="$CONFIG_DIR/config"

RAW_BASE="https://raw.githubusercontent.com/postsonde/term-link"
RAW_URL="$RAW_BASE/term-link"
RAW_URLS_LIST="$RAW_BASE/urls"
RAW_CONFIG_EXAMPLE="$RAW_BASE/config.example"
RDRVIEW_REPO="https://github.com/eafer/rdrview"
PIPER_VOICE_DIR="$HOME/.local/share/piper-voices"

NEWSBOAT_LINE='browser "term-link %u"'
NEWSBOAT_MARK="# Added by term-link installer"
BASHRC_START="# >>> term-link newsboat banner >>>"
BASHRC_END="# <<< term-link newsboat banner <<<"
NB_THEME_START="# >>> term-link dracula theme >>>"
NB_THEME_END="# <<< term-link dracula theme <<<"

# All supported Piper medium voices (matching term-link)
declare -A PIPER_ALL_VOICES=(
  [ar]="ar_JO-kareem-medium"
  [ca]="ca_ES-upc_ona-medium"
  [cs]="cs_CZ-jirka-medium"
  [da]="da_DK-talesyntese-medium"
  [de]="de_DE-thorsten-medium"
  [el]="el_GR-rapunzelina-low"
  [en]="en_US-lessac-medium"
  [es]="es_ES-davefx-medium"
  [fi]="fi_FI-harri-medium"
  [fr]="fr_FR-siwis-medium"
  [hu]="hu_HU-anna-medium"
  [is]="is_IS-ugla-medium"
  [it]="it_IT-paola-medium"
  [nl]="nl_NL-mls-medium"
  [no]="no_NO-talesyntese-medium"
  [pl]="pl_PL-darkman-medium"
  [pt]="pt_BR-faber-medium"
  [ro]="ro_RO-mihai-medium"
  [ru]="ru_RU-irina-medium"
  [sk]="sk_SK-lili-medium"
  [sl]="sl_SI-artur-medium"
  [sv]="sv_SE-nst-medium"
  [tr]="tr_TR-dfki-medium"
  [uk]="uk_UA-ukrainian_tts-medium"
  [vi]="vi_VN-vais1000-medium"
  [zh]="zh_CN-huayan-medium"
)

TTY_OK=0
if (: </dev/tty) 2>/dev/null; then
  TTY_OK=1
fi

show_banner() {
  local mode="${1:-SETUP}"
  local title="TERM-LINK  ::  INSTALLER & MANAGER :: ${mode}"
  echo -e "${PURPLE}${BOLD}"
  printf "  ⚡ RAW INTERFACE // postsonde\n"
  printf "  ╭──────────────────────────────────────────────────────╮\n"
  printf "  │  %-52s│\n" "$title"
  printf "  ╰──────────────────────────────────────────────────────╯\n"
  echo -e "${NC}"
}

show_help() {
  show_banner "HELP"
  echo -e "${BOLD}USAGE:${NC} ./install.sh ${CYAN}[OPTION]${NC}"
  echo
  echo -e "${BOLD}OPTIONS:${NC}"
  echo -e "  ${GREEN}${BOLD}(no option)${NC}       ${GREEN}Interactive setup: deps, voices, newsboat & banner.${NC}"
  echo -e "  ${CYAN}${BOLD}-s, --status${NC}      ${CYAN}Check binaries, piper voices, config & bashrc.${NC}"
  echo -e "  ${YELLOW}${BOLD}-u, --uninstall${NC}   ${YELLOW}Remove term-link, newsboat hooks & bashrc banner.${NC}"
  echo -e "  ${PURPLE}${BOLD}-h, --help${NC}        ${PURPLE}Show this help message and exit.${NC}"
  echo
  echo -e "${BOLD}INTERACTIVE CONTROLS:${NC}"
  echo -e "  ${CYAN}Enter${NC} = Accept default / skip optional step   ${RED}0${NC} = Abort installer"
  echo
}

abort_installer() {
  echo
  warn "Aborted by user (0). No further changes made."
  exit 0
}

# ask_yes "Question" [y|n] — Enter = default, 0 = abort
ask_yes() {
  local prompt="$1"
  local default="${2:-n}"
  local hint="[y/N, 0=abort]"
  local reply=""

  [[ "$default" == "y" ]] && hint="[Y/n, 0=abort]"

  if [[ $TTY_OK -ne 1 ]]; then
    [[ "$default" == "y" ]]
    return
  fi

  read -r -p "$(echo -e "${CYAN}[?]${NC} ${prompt} ${COMMENT}${hint}${NC}: ")" reply </dev/tty || reply=""
  [[ "$reply" == "0" ]] && abort_installer
  reply="${reply:-$default}"
  case "${reply,,}" in
    y|yes|j|ja) return 0 ;;
    *)          return 1 ;;
  esac
}

run_root() {
  if [[ $EUID -eq 0 ]]; then
    "$@"
  else
    command -v sudo >/dev/null 2>&1 || { error "sudo is missing."; return 1; }
    sudo "$@"
  fi
}

pkg_installed() {
  dpkg-query -W -f='${Status}' "$1" 2>/dev/null | grep -q "install ok installed"
}

get_newsboat_dir() {
  if [[ -d "${XDG_CONFIG_HOME:-$HOME/.config}/newsboat" ]]; then
    echo "${XDG_CONFIG_HOME:-$HOME/.config}/newsboat"
  else
    echo "$HOME/.newsboat"
  fi
}

# ---------------------------------------------------------------------------
# Status
# ---------------------------------------------------------------------------
run_status() {
  show_banner "STATUS"
  echo -e "${PINK}${BOLD}  ╭─ SYSTEM & COMPONENT STATUS ──────────────────────────╮${NC}"

  if [[ -x "$TARGET" ]]; then
    local ver
    ver="$("$TARGET" --version 2>/dev/null || echo "installed")"
    echo -e "  ${PINK}│${NC} term-link:       ${GREEN}${ver}${NC}"
  else
    echo -e "  ${PINK}│${NC} term-link:       ${RED}not installed${NC}"
  fi

  if [[ -f "$CONFIG_FILE" ]]; then
    echo -e "  ${PINK}│${NC} User config:     ${GREEN}present${NC} (${CONFIG_FILE})"
  else
    echo -e "  ${PINK}│${NC} User config:     ${YELLOW}using built-in defaults${NC}"
  fi

  local bin_entries=(
    "newsboat:${PURPLE}"
    "w3m:${CYAN}"
    "mpv:${PURPLE}"
    "yt-dlp:${RED}"
    "ddgr:${YELLOW}"
    "curl:${CYAN}"
    "rdrview:${PINK}"
    "pdftotext:${RED}"
    "wiki-tui:${PURPLE}"
    "piper:${GREEN}"
  )

  local item cmd col
  for item in "${bin_entries[@]}"; do
    cmd="${item%%:*}"
    col="${item##*:}"
    if command -v "$cmd" >/dev/null 2>&1 || [[ -x "$INSTALL_DIR/$cmd" ]]; then
      printf "  ${PINK}│${NC} Binary ${col}${BOLD}%-10s${NC} ${GREEN}ready${NC}\n" "${cmd}:"
    else
      printf "  ${PINK}│${NC} Binary ${col}${BOLD}%-10s${NC} ${YELLOW}missing${NC}\n" "${cmd}:"
    fi
  done

  if [[ -d "$PIPER_VOICE_DIR" ]] && compgen -G "$PIPER_VOICE_DIR/*.onnx" >/dev/null; then
    local vcount
    vcount=$(find "$PIPER_VOICE_DIR" -maxdepth 1 -name '*.onnx' | wc -l)
    echo -e "  ${PINK}│${NC} Piper voices:    ${GREEN}${vcount} model(s)${NC} in ${PIPER_VOICE_DIR}"
  else
    echo -e "  ${PINK}│${NC} Piper voices:    ${YELLOW}none installed${NC}"
  fi

  local nb_dir
  nb_dir="$(get_newsboat_dir)"
  if [[ -f "$nb_dir/config" ]] && grep -Fq "$NEWSBOAT_LINE" "$nb_dir/config"; then
    echo -e "  ${PINK}│${NC} Newsboat config: ${GREEN}configured${NC} (${nb_dir}/config)"
  else
    echo -e "  ${PINK}│${NC} Newsboat config: ${YELLOW}not linked yet${NC}"
  fi

  if [[ -f "$HOME/.bashrc" ]] && grep -Fq "$BASHRC_START" "$HOME/.bashrc"; then
    echo -e "  ${PINK}│${NC} Bashrc aliases:  ${PURPLE}${BOLD}'tm'${NC} ${GREEN}&${NC} ${PURPLE}${BOLD}'nb'${NC} ${GREEN}banner active${NC}"
  else
    echo -e "  ${PINK}│${NC} Bashrc aliases:  ${YELLOW}not installed${NC}"
  fi

  echo -e "${PINK}${BOLD}  ╰──────────────────────────────────────────────────────╯${NC}"
  echo
}
# ---------------------------------------------------------------------------
# Uninstall
# ---------------------------------------------------------------------------
remove_block_from_file() {
  local file="$1" start_mark="$2" end_mark="$3"
  [[ -f "$file" ]] || return 0
  if grep -Fq "$start_mark" "$file"; then
    cp "$file" "$file.bak"
    sed -i "/^${start_mark//\//\\/}$/,/^${end_mark//\//\\/}$/d" "$file"
    return 0
  fi
  return 1
}

run_uninstall() {
  show_banner "UNINSTALL"

  if [[ -f "$TARGET" ]]; then
    rm -f "$TARGET"
    ok "Removed $TARGET"
  fi

  if [[ -f "$INSTALL_DIR/rdrview" ]] && ask_yes "Also remove rdrview from $INSTALL_DIR?" n; then
    rm -f "$INSTALL_DIR/rdrview"
    ok "Removed $INSTALL_DIR/rdrview"
  fi

  local nb_dir cfg
  nb_dir="$(get_newsboat_dir)"
  cfg="$nb_dir/config"
  if [[ -f "$cfg" ]]; then
    if grep -Fq "$NEWSBOAT_LINE" "$cfg"; then
      cp "$cfg" "$cfg.bak"
      grep -Fxv -e "$NEWSBOAT_LINE" -e "$NEWSBOAT_MARK" "$cfg.bak" > "$cfg" || true
      ok "Removed browser hook from $cfg (backup: $cfg.bak)"
    fi
    if remove_block_from_file "$cfg" "$NB_THEME_START" "$NB_THEME_END"; then
      ok "Removed Dracula theme block from $cfg"
    fi
  fi

  if remove_block_from_file "$HOME/.bashrc" "$BASHRC_START" "$BASHRC_END"; then
    ok "Removed 'tm' & 'nb' banner from ~/.bashrc (backup: ~/.bashrc.bak)"
  fi

  ok "Uninstall complete. System packages, user config & Piper voices kept intact."
  echo
}

# ---------------------------------------------------------------------------
# Distribution & Dependencies
# ---------------------------------------------------------------------------
check_distro() {
  if [[ ! -r /etc/os-release ]]; then
    error "/etc/os-release not found. Only Debian, Ubuntu and MX Linux are supported."
    exit 1
  fi

  # shellcheck disable=SC1091
  . /etc/os-release

  case "${ID:-}" in
    debian|ubuntu|mx) ;;
    *)
      if [[ " ${ID_LIKE:-} " == *" debian "* ]]; then
        warn "Untested Debian-based system: ${PRETTY_NAME:-$ID}"
      else
        error "Unsupported OS: ${PRETTY_NAME:-$ID}. Only Debian, Ubuntu and MX Linux."
        exit 1
      fi
      ;;
  esac

  if command -v nala >/dev/null 2>&1; then
    PKG_MGR="nala"
  elif command -v apt >/dev/null 2>&1; then
    PKG_MGR="apt"
  else
    error "Neither nala nor apt found."
    exit 1
  fi

  info "System: ${BOLD}${PRETTY_NAME:-$ID}${NC} (package manager: ${CYAN}${PKG_MGR}${NC})"
}

install_pkgs() {
  local missing=() pkg
  for pkg in "$@"; do
    pkg_installed "$pkg" || missing+=("$pkg")
  done

  [[ ${#missing[@]} -eq 0 ]] && return 0

  warn "Missing packages: ${BOLD}${missing[*]}${NC}"
  if ! ask_yes "Install them now with $PKG_MGR?" y; then
    warn "Skipped package installation."
    return 1
  fi

  run_root "$PKG_MGR" update
  run_root "$PKG_MGR" install -y "${missing[@]}"
}

build_rdrview() {
  local tmp
  tmp="$(mktemp -d)"
  info "Cloning and compiling rdrview..."
  if git clone --depth 1 "$RDRVIEW_REPO" "$tmp/rdrview" && make -C "$tmp/rdrview"; then
    install -Dm755 "$tmp/rdrview/rdrview" "$INSTALL_DIR/rdrview"
    ok "rdrview installed: $INSTALL_DIR/rdrview"
  else
    warn "rdrview build failed. Reader View (Option 1) will be unavailable."
  fi
  rm -rf "$tmp"
}

check_deps() {
  info "Checking core dependencies..."
  local required=(newsboat w3m mpv yt-dlp curl sed)
  local missing_req=() cmd

  for cmd in "${required[@]}"; do
    if command -v "$cmd" >/dev/null 2>&1; then
      echo -e "  ${GREEN}[OK]${NC} $cmd"
    else
      echo -e "  ${RED}[MISSING]${NC} $cmd"
      missing_req+=("$cmd")
    fi
  done

  local optional=(
    "ddgr:ddgr"
    "pdftotext:poppler-utils"
    "xdg-open:xdg-utils"
    "xclip:xclip"
    "pandoc:pandoc"
    "weasyprint:weasyprint"
    "aplay:alsa-utils"
  )
  local entry bin pkg opt_pkgs=()
  for entry in "${optional[@]}"; do
    bin="${entry%%:*}"
    pkg="${entry##*:}"
    if command -v "$bin" >/dev/null 2>&1; then
      echo -e "  ${GREEN}[OK]${NC} $bin ${COMMENT}(optional)${NC}"
    else
      echo -e "  ${YELLOW}[MISSING]${NC} $bin ${COMMENT}(optional: $pkg)${NC}"
      opt_pkgs+=("$pkg")
    fi
  done

  if [[ ${#missing_req[@]} -gt 0 ]]; then
    install_pkgs "${missing_req[@]}" || warn "Core packages missing; term-link may not work properly."
  fi

  if [[ ${#opt_pkgs[@]} -gt 0 ]] && ask_yes "Install optional tools (${opt_pkgs[*]}) for Search, PDF, TTS & Clipboard?" y; then
    install_pkgs "${opt_pkgs[@]}" || true
  fi

  if ! command -v rdrview >/dev/null 2>&1 && [[ ! -x "$INSTALL_DIR/rdrview" ]]; then
    info "rdrview not found; building from source..."
    if install_pkgs git build-essential pkg-config libxml2-dev libseccomp-dev libcurl4-gnutls-dev; then
      build_rdrview
    fi
  else
    ok "rdrview present."
  fi
}

# ---------------------------------------------------------------------------
# Install term-link binary & default user config
# ---------------------------------------------------------------------------
install_term_link() {
  mkdir -p "$INSTALL_DIR"
  local src_dir=""
  if [[ -n "${BASH_SOURCE[0]:-}" && -f "${BASH_SOURCE[0]}" ]]; then
    src_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
  fi

  if [[ -n "$src_dir" && -f "$src_dir/$SCRIPT_NAME" ]]; then
    install -m 0755 "$src_dir/$SCRIPT_NAME" "$TARGET"
  else
    command -v curl >/dev/null 2>&1 || { error "curl is missing."; exit 1; }
    local tmp
    tmp="$(mktemp)"
    curl -fsSL "$RAW_URL" -o "$tmp"
    install -m 0755 "$tmp" "$TARGET"
    rm -f "$tmp"
  fi
  ok "$SCRIPT_NAME installed to $TARGET"

  # Install ~/.config/term-link/config if not present yet
  mkdir -p "$CONFIG_DIR"
  if [[ ! -f "$CONFIG_FILE" ]]; then
    if [[ -n "$src_dir" && -f "$src_dir/config.example" ]]; then
      cp "$src_dir/config.example" "$CONFIG_FILE"
    elif curl -fsSL "$RAW_CONFIG_EXAMPLE" -o "$CONFIG_FILE" 2>/dev/null && [[ -s "$CONFIG_FILE" ]]; then
      :
    else
      cat << 'EOF' > "$CONFIG_FILE"
# term-link User Configuration (~/.config/term-link/config)
MPV_SPINNER=1
SAVE_DIR="$HOME/Downloads/Articles"
# PDF_VIEWER="zathura"
EOF
    fi
    ok "Created default user config at $CONFIG_FILE"
  else
    ok "Existing user config preserved: $CONFIG_FILE"
  fi
}
# ---------------------------------------------------------------------------
# Piper TTS & Optional wiki-tui (via pipx)
# ---------------------------------------------------------------------------
detect_default_voice() {
  local sys_lang="${LANG:-en_US.UTF-8}"
  local lang_code="${sys_lang%%_*}"
  lang_code="${lang_code%%.*}"
  lang_code="${lang_code,,}"

  if [[ -n "${PIPER_ALL_VOICES[$lang_code]:-}" ]]; then
    echo "$lang_code:${PIPER_ALL_VOICES[$lang_code]}"
  else
    echo "en:${PIPER_ALL_VOICES[en]}"
  fi
}

install_piper() {
  if ! command -v piper >/dev/null 2>&1; then
    if ! command -v pipx >/dev/null 2>&1; then
      info "pipx is required for piper-tts & optional wiki-tui."
      install_pkgs pipx || { warn "Piper & wiki-tui skipped (pipx missing)."; return 0; }
    fi

    # Optional wiki-tui for native terminal Wikipedia reading
    if ! command -v wiki-tui >/dev/null 2>&1; then
      if ask_yes "Install wiki-tui via pipx for native Wikipedia reading?" y; then
        pipx install wiki-tui && ok "wiki-tui installed." || warn "wiki-tui installation failed."
      fi
    else
      ok "wiki-tui present."
    fi

    if ! ask_yes "Install piper-tts via pipx for offline Read-Aloud (Option 7)?" y; then
      warn "Piper skipped."
      return 0
    fi
    pipx install piper-tts || { warn "piper-tts installation failed."; return 0; }
    pipx ensurepath >/dev/null 2>&1 || true
  else
    ok "piper present."
  fi

  local venvs py
  venvs="$(pipx environment --value PIPX_LOCAL_VENVS 2>/dev/null || true)"
  venvs="${venvs:-$HOME/.local/share/pipx/venvs}"
  py="$venvs/piper-tts/bin/python"
  if [[ ! -x "$py" ]]; then
    warn "piper-tts Python venv not found. Download voices manually if needed."
    return 0
  fi

  local detected def_code def_voice
  detected="$(detect_default_voice)"
  def_code="${detected%%:*}"
  def_voice="${detected##*:}"

  local missing=()
  [[ -f "$PIPER_VOICE_DIR/$def_voice.onnx" ]] || missing+=("$def_voice")

  if [[ $TTY_OK -eq 1 ]]; then
    echo
    echo -e "${PINK}${BOLD}  ╭─ PIPER TTS VOICE MODELS ─────────────────────────────╮${NC}"
    echo -e "  ${PINK}│${NC} Default voice (auto-detected): ${GREEN}${BOLD}${def_voice}${NC}"
    echo -e "  ${PINK}│${NC} Available extra codes (space-separated for multiple):"
    echo -e "  ${PINK}│${NC} ${CYAN}ar ca cs da de el en es fi fr hu is it nl no pl pt ro ru sk sl sv tr uk vi zh${NC}"
    echo -e "  ${PINK}│${NC} ${COMMENT}Press [Enter] to continue with default only, or [0] to abort.${NC}"
    echo -e "${PINK}${BOLD}  ╰──────────────────────────────────────────────────────╯${NC}"

    local codes code voice
    read -r -p "$(echo -e "${CYAN}[?]${NC} Extra language codes (e.g. ${BOLD}en de fr${NC}): ")" codes </dev/tty || codes=""
    [[ "$codes" == "0" ]] && abort_installer

    for code in $codes; do
      code="${code,,}"
      if [[ -n "${PIPER_ALL_VOICES[$code]:-}" ]]; then
        voice="${PIPER_ALL_VOICES[$code]}"
        if [[ ! -f "$PIPER_VOICE_DIR/$voice.onnx" ]] && [[ ! " ${missing[*]} " == *" $voice "* ]]; then
          missing+=("$voice")
        fi
      else
        warn "Unknown language code ignored: $code"
      fi
    done
  fi

  if [[ ${#missing[@]} -eq 0 ]]; then
    ok "All selected Piper voices are already installed."
    return 0
  fi

  info "Downloading Piper voice(s): ${BOLD}${missing[*]}${NC}"
  mkdir -p "$PIPER_VOICE_DIR"
  "$py" -m piper.download_voices --data-dir "$PIPER_VOICE_DIR" "${missing[@]}" \
    || warn "Voice download failed. You can retry later."
}

# ---------------------------------------------------------------------------
# Newsboat Config, URLs & Dracula Theme
# ---------------------------------------------------------------------------
configure_newsboat() {
  local nb_dir cfg urls_file
  nb_dir="$(get_newsboat_dir)"
  mkdir -p "$nb_dir"
  cfg="$nb_dir/config"
  urls_file="$nb_dir/urls"
  touch "$cfg"

  # 1. Browser hook
  if ! grep -Eq '^[[:space:]]*browser[[:space:]]+"?term-link' "$cfg"; then
    if grep -Eq '^[[:space:]]*browser[[:space:]]' "$cfg"; then
      warn "Another browser setting exists in $cfg."
      if ask_yes "Replace it with term-link (old line will be commented out)?" y; then
        cp "$cfg" "$cfg.bak"
        sed -i -E 's|^([[:space:]]*browser[[:space:]].*)$|# \1|' "$cfg"
        printf '\n%s\n%s\n' "$NEWSBOAT_MARK" "$NEWSBOAT_LINE" >> "$cfg"
        ok "Browser hook added to $cfg"
      fi
    else
      printf '\n%s\n%s\n' "$NEWSBOAT_MARK" "$NEWSBOAT_LINE" >> "$cfg"
      ok "Browser hook added to $cfg"
    fi
  else
    ok "Newsboat browser hook already configured."
  fi

  # 2. Dracula theme & performance settings
  if ! grep -Fq "$NB_THEME_START" "$cfg"; then
    if ask_yes "Apply postsonde Dracula theme & reload settings to Newsboat config?" y; then
      cp "$cfg" "$cfg.bak"
      cat << 'EOF' >> "$cfg"

# >>> term-link dracula theme >>>
max-items 230
reload-threads 6
download-timeout 10
download-retries 2

# Dark theme based on Dracula color scheme for newsboat.
# See <https://draculatheme.com> for more information.
color background default default
color listnormal color255 default
color listfocus color238 color255 standout
color listnormal_unread color47 default
color listfocus_unread color238 color47 standout
color info color141 color236

# highlights
highlight all "---.*---" yellow
highlight feedlist ".*(0/0))" black
highlight article "^(Titel|Title):.*" color47 default bold
highlight article "(^Feed:|^Datum:|^Date:|^Link:|^Autor:|^Author:)" cyan default bold
highlight article "https?://[^ ]+" yellow default
highlight article "\\[[0-9][0-9]*\\]" magenta default bold
highlight article "\\[image\\ [0-9]+\\]" green default bold
highlight article "\\[embedded flash: [0-9][0-9]*\\]" green default bold
highlight article ":.*\\(link\\)$" cyan default
highlight article ":.*\\(image\\)$" blue default
highlight article ":.*\\(embedded flash\\)$" magenta default
# <<< term-link dracula theme <<<
EOF
      ok "Dracula theme added to $cfg"
    fi
  else
    ok "Newsboat Dracula theme already present."
  fi

  # 3. Newsboat URLs file
  local src_dir="" tmp_urls
  tmp_urls="$(mktemp)"
  if [[ -n "${BASH_SOURCE:-}" && -f "${BASH_SOURCE}" ]]; then
    src_dir="$(cd "$(dirname "${BASH_SOURCE}")" && pwd)"
  fi

  if [[ -n "$src_dir" && -f "$src_dir/urls" ]]; then
    cp "$src_dir/urls" "$tmp_urls"
  elif curl -fsSL "$RAW_URLS_LIST" -o "$tmp_urls" 2>/dev/null && [[ -s "$tmp_urls" ]]; then
    :
  else
    rm -f "$tmp_urls"
    warn "No 'urls' feed list found in repo yet; skipping RSS feed import."
    return 0
  fi

  if [[ ! -s "$urls_file" ]]; then
    mv "$tmp_urls" "$urls_file"
    ok "Installed curated RSS feed list to $urls_file"
  else
    echo
    echo -e "${PINK}${BOLD}  ╭─ EXISTING NEWSBOAT FEEDS DETECTED ───────────────────╮${NC}"
    echo -e "  ${PINK}│${NC} Found existing file: ${BOLD}${urls_file}${NC}"
    echo -e "  ${PINK}│${NC} ${GREEN}1)${NC} Backup existing (.bak) & replace with postsonde feeds"
    echo -e "  ${PINK}│${NC} ${CYAN}2)${NC} Keep existing & save new feeds as ${BOLD}urls_postsonde${NC}"
    echo -e "  ${PINK}│${NC} ${COMMENT}Enter = Skip   |   0 = Abort installer${NC}"
    echo -e "${PINK}${BOLD}  ╰──────────────────────────────────────────────────────╯${NC}"

    local uchoice=""
    if [[ $TTY_OK -eq 1 ]]; then
      read -r -p "$(echo -e "${CYAN}[?]${NC} Choice [1/2/Enter/0]: ")" uchoice </dev/tty || uchoice=""
    fi
    [[ "$uchoice" == "0" ]] && { rm -f "$tmp_urls"; abort_installer; }

    case "$uchoice" in
      1)
        cp "$urls_file" "$urls_file.bak"
        mv "$tmp_urls" "$urls_file"
        ok "Replaced $urls_file (old list backed up to $urls_file.bak)"
        ;;
      2)
        mv "$tmp_urls" "$nb_dir/urls_postsonde"
        ok "Saved feed list alongside yours at $nb_dir/urls_postsonde"
        ;;
      *)
        rm -f "$tmp_urls"
        info "Kept existing $urls_file unchanged."
        ;;
    esac
  fi
}
# ---------------------------------------------------------------------------
# .bashrc PATH & Rainbow Newsboat Starter Banner
# ---------------------------------------------------------------------------
configure_bashrc() {
  local bashrc="$HOME/.bashrc"
  touch "$bashrc"

  if grep -Fq "$BASHRC_START" "$bashrc"; then
    ok "Newsboat rainbow alias 'nb' already in ~/.bashrc."
    return 0
  fi

  if ! ask_yes "Add rainbow Newsboat launcher alias ('nb') & PATH to ~/.bashrc?" y; then
    info "Skipped ~/.bashrc modification."
    return 0
  fi

  cp "$bashrc" "$bashrc.bak"
  cat << 'EOF' >> "$bashrc"

# >>> term-link newsboat banner >>>
case ":$PATH:" in
  *":$HOME/.local/bin:"*) ;;
  *) export PATH="$HOME/.local/bin:$PATH" ;;
esac
alias tm='term-link'

# Knallbuntes Regenbogen-Newsboat Start-Banner (Absolut perfekt ausgerichtet)
alias nb='clear; \
cols=$(tput cols 2>/dev/null || echo $COLUMNS); \
banner_width=74; \
pad_left=$(( (cols - banner_width) / 2 )); \
[ $pad_left -lt 0 ] && pad_left=0; \
printf "%${pad_left}s\033[1;31m###########################################################################\n" ""; \
printf "%${pad_left}s\033[1;33m#                                                                         #\n" ""; \
printf "%${pad_left}s\033[1;33m#  \033[1;31m███╗   ██╗███████╗██╗    ██╗███████╗██████╗  ██████╗  █████╗████████╗ %*s\033[1;33m#\n" "" 1 ""; \
printf "%${pad_left}s\033[1;32m#  \033[1;33m████╗  ██║██╔════╝██║    ██║██╔════╝██╔══██╗██╔═══██╗██╔══██╗╚══██╔═╝ %*s\033[1;32m#\n" "" 1 ""; \
printf "%${pad_left}s\033[1;36m#  \033[1;32m██╔██╗ ██║█████╗  ██║ █╗ ██║███████╗██████╔╝██║   ██║███████║   ██║   %*s\033[1;36m#\n" "" 1 ""; \
printf "%${pad_left}s\033[1;34m#  \033[1;36m██║╚██╗██║██╔══╝  ██║███╗██║╚════██║██╔══██╗██║   ██║██╔══██║   ██║   %*s\033[1;34m#\n" "" 1 ""; \
printf "%${pad_left}s\033[1;35m#  \033[1;34m██║ ╚████║███████╗╚███区域███╔╝███████║██████╔╝╚██████╔╝██║█║   ██║   %*s\033[1;35m#\n" "" 1 ""; \
printf "%${pad_left}s\033[1;35m#  \033[1;35m╚═╝  ╚═══╝╚══════╝ ╚══╝╚══╝ ╚══════╝╚═════╝  ╚═════╝ ╚═╝  ╚═╝   ╚═╝   %*s\033[1;35m#\n" "" 1 ""; \
printf "%${pad_left}s\033[1;96m#      ’·… [ >_ ⚡term-⇄-link▸ ·:· >>postsonde.github.io<< ] …·´          #\n" ""; \
printf "%${pad_left}s\033[1;35m###########################################################################\n" ""; \
printf "\033[0m"; \
sleep 1.2; command newsboat'
# <<< term-link newsboat banner <<<
EOF
  ok "Added 'tm' & 'nb' alias & banner to ~/.bashrc (run 'source ~/.bashrc' to activate)."
}

# ---------------------------------------------------------------------------
# Main Router
# ---------------------------------------------------------------------------
case "${1:-}" in
  -h|--help)
    show_help
    ;;
  -s|--status)
    run_status
    ;;
  -u|--uninstall)
    run_uninstall
    ;;
  "")
    clear
    show_banner "SETUP"
    check_distro
    install_term_link
    check_deps
    install_piper
    configure_newsboat
    mkdir -p "$HOME/.w3m"
    grep -vE '^(extbrowser|extbrowser9)[[:space:]]' "$HOME/.w3m/config" 2>/dev/null > "$HOME/.w3m/config.tmp" || true
    printf "extbrowser %s/term-link %%s\nextbrowser9 xdg-open %%s &\n" "$INSTALL_DIR" >> "$HOME/.w3m/config.tmp"
    mv "$HOME/.w3m/config.tmp" "$HOME/.w3m/config"
    if [[ -f "$HOME/.w3m/keymap" ]]; then
      sed -i 's|^keymap[[:space:]]\+M[[:space:]]\+EXTERN[[:space:]]\+.*|keymap  M  EXTERN\nkeymap  "ESC M"  EXTERN_LINK|' "$HOME/.w3m/keymap"
    fi
    configure_bashrc
    echo
    echo -e "${GREEN}${BOLD}  ╭──────────────────────────────────────────────────────╮${NC}"
    echo -e "${GREEN}${BOLD}  │  ✓ SETUP COMPLETE :: term-link // postsonde.github.io │${NC}"
    echo -e "${GREEN}${BOLD}  ╰──────────────────────────────────────────────────────╯${NC}"
    echo -e "  Run ${CYAN}source ~/.bashrc && nb${NC} to launch Newsboat with term-link!"
    echo
    ;;
  *)
    error "Unknown option: $1"
    echo "Run './install.sh --help' for usage."
    exit 1
    ;;
esac
