#!/usr/bin/env bash
# WinSheng One-Click Installer for Xiaomi Pad 6S Pro 12.4 (sheng, SM8550)
# Supports macOS and Linux. Repartitioning erases Android userdata and metadata.
set -euo pipefail

export COPYFILE_DISABLE=1
export PATH="/opt/homebrew/sbin:/opt/homebrew/bin:/usr/local/sbin:/usr/local/bin:$PATH"

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
RELEASE_DIR=""
REPO_ROOT=""
INSTALLER_DIR=""
UEFI_IMG="${UEFI_IMG:-}"
WORK_DIR_OVERRIDE="${WORK_DIR:-}"

# Official Microsoft static CDN for Windows 11 ARM64 (en-US, multi-edition, 6.80 GiB)
DEFAULT_WIN11_ISO_URL="https://software-static.download.prss.microsoft.com/dbazure/888969d5-f34g-4e03-ac9d-1f9786c66749/26200.6584.250915-1905.25h2_ge_release_svc_refresh_CLIENT_CONSUMER_A64FRE_en-us.iso"
DEFAULT_WIN11_ISO_BYTES=7299147776
DEFAULT_WIN11_ISO_NAME="Win11_ARM64_en-US.iso"

ACTION=""
ACTION_CONFLICT=""
RAM_GB=""
MODE=""
WIN_GB=""
REPARTITION=""
WIPE_USERDATA=""
WIN_USER=""
WIN_PASS=""
ISO_PATH=""
AUTO_DOWNLOAD_ISO=0
FLASH_UEFI=""
BOOT_RESTORE=""
STOCK_BOOT=""
BACKUP_GPT=""
WIM_INDEX=0
NON_INTERACTIVE=0
SKIP_FLASH=0
CONFIRM_SINGLE_BOOT=0
CONFIRM_LEGACY_SLOT=0
INSTALL_ONLY_USED=""
RESTORE_ONLY_USED=""
SHENG_LANG=""

usage() {
  if [[ "$SHENG_LANG" == zh ]]; then
    cat "$SCRIPT_DIR/lang/help-zh.txt"
    return
  fi
  cat <<'EOF'
Usage: ./install.sh [options]
  --lang zh|en              Chinese or English. Prompt by default, English for unattended runs.
  --release-dir <dir>       Path to extracted Xiaomi Pad 6S Pro folder (default: auto-detect)
  --action install|update-drivers|restore-android
                            Action: fresh install, update all drivers + UEFI, or restore stock single-boot Android
  --update-drivers          Shorthand for --action update-drivers (update all drivers + UEFI)
  --restore-android         Shorthand for --action restore-android (remove Dual-Boot Windows & restore stock Android GPT)
  --ram 8|12|16             Tablet RAM variant (selects UEFI memory map, default: interactive prompt)
  --mode dual|single        Layout mode (default: interactive prompt)
  --win-gb <GB>             Windows partition size in GB for dual-boot fresh install (default: 64)
  --repartition yes|no      Resize userdata in dual-boot fresh install (default: yes; erases Android userdata+metadata)
  --wipe-userdata yes|no    Erase Android userdata+metadata (fresh dual-boot repartition requires yes; restore-android defaults to no)
  --user <username>         Windows local administrator username (default: sheng)
  --pass <password>         Windows password (empty allowed for auto-logon)
  --iso <path/to/win11.iso> Path to local Windows 11 ARM64 ISO (if omitted, can auto-download en-US from Microsoft CDN)
  --download-iso            Automatically download official en-US Windows 11 ARM64 ISO from Microsoft CDN
  --index <N>               WIM edition index for fresh install (default: auto-detect Pro / IoT Enterprise LTSC from ISO)
  --uefi <path/to/uefi.img> Override UEFI image (default: selected dist/UEFI-sheng image)
  --flash-uefi dualboot|auto|legacy-slot|no
                            UEFI flash mode:
                              dualboot    = single-slot boot menu, preserve the stock kernel (alias: yes)
                              auto        = (default for update-drivers) Auto-detect & update existing Single-slot Dualboot or legacy UEFI slot in-place inside WinPE (NEVER overwrites stock HyperOS)
                              legacy-slot = Legacy 2-slot mode (fresh install ONLY; requires --confirm-legacy-slot in --non-interactive)
                              no          = (default for install) Temporary fastboot boot only (does not modify boot_a/boot_b)
  --confirm-single-boot     Non-interactive confirmation that erasing 'super' & 'rescue' in --mode single is intended
  --confirm-legacy-slot     Non-interactive confirmation that active boot slot is Stock HyperOS before --flash-uefi legacy-slot
  --boot-restore keep|switch-slot|flash
                            Boot partition action for --restore-android:
                              keep        = Leave boot_a/boot_b unchanged (stays in Fastboot after GPT restore)
                              switch-slot = Legacy 2-slot: switch active A/B slot back to verified bootable HyperOS slot
                              flash       = Flash strictly validated genuine stock HyperOS boot.img to active boot_<slot>
  --stock-boot <boot.img>   Genuine stock HyperOS boot.img for --restore-android (implies --boot-restore flash)
  --backup-gpt <gpt.bin>    Optional original 45,056-byte stock gpt_both0.bin backup for --restore-android
  --non-interactive         Do not prompt (use CLI flags / defaults)
  --dry-run                 Generate/verify payload or GPT only, do not touch tablet
EOF
}

set_action_cli() {
  local next_act="$1"
  if [[ -n "$ACTION" && "$ACTION" != "$next_act" ]]; then
    ACTION_CONFLICT="$ACTION vs $next_act"
  fi
  ACTION="$next_act"
}

require_opt_val() {
  local opt="$1"
  local argc="$2"
  local val="${3:-}"
  if [[ "$argc" -lt 2 || -z "$val" || "$val" == -* ]]; then
    echo "[ERROR] Missing or invalid value for option '$opt' (got '${val:-<missing>}')."
    usage
    exit 1
  fi
}

parse_yes_no() {
  local raw="$1"
  local def="$2"
  local cleaned
  cleaned="$(printf '%s' "$raw" | sed -e 's/^[[:space:]]*//' -e 's/[[:space:]]*$//' | tr '[:upper:]' '[:lower:]')"
  if [[ -z "$cleaned" ]]; then
    printf '%s' "$def"
    return 0
  fi
  case "$cleaned" in
    y|yes) printf 'yes'; return 0 ;;
    n|no)  printf 'no';  return 0 ;;
    *) return 1 ;;
  esac
}

while [[ $# -gt 0 ]]; do
  case "$1" in
    --release-dir) require_opt_val "$1" "$#" "${2:-}"; RELEASE_DIR="$2"; shift 2 ;;
    --action) require_opt_val "$1" "$#" "${2:-}"; set_action_cli "$2"; shift 2 ;;
    --update-drivers) set_action_cli "update-drivers"; shift ;;
    --restore-android) set_action_cli "restore-android"; shift ;;
    --ram) require_opt_val "$1" "$#" "${2:-}"; RAM_GB="$2"; INSTALL_ONLY_USED="${INSTALL_ONLY_USED} $1"; shift 2 ;;
    --mode) require_opt_val "$1" "$#" "${2:-}"; MODE="$2"; INSTALL_ONLY_USED="${INSTALL_ONLY_USED} $1"; shift 2 ;;
    --win-gb) require_opt_val "$1" "$#" "${2:-}"; WIN_GB="$2"; INSTALL_ONLY_USED="${INSTALL_ONLY_USED} $1"; shift 2 ;;
    --repartition) require_opt_val "$1" "$#" "${2:-}"; REPARTITION="$2"; INSTALL_ONLY_USED="${INSTALL_ONLY_USED} $1"; shift 2 ;;
    --wipe-userdata) require_opt_val "$1" "$#" "${2:-}"; WIPE_USERDATA="$2"; shift 2 ;;
    --user) require_opt_val "$1" "$#" "${2:-}"; WIN_USER="$2"; INSTALL_ONLY_USED="${INSTALL_ONLY_USED} $1"; shift 2 ;;
    --pass)
      if [[ $# -lt 2 || "$2" == -* ]]; then
        echo "[ERROR] Missing or option-shaped value for '--pass' (pass \"\" for empty password)."
        usage
        exit 1
      fi
      WIN_PASS="$2"
      INSTALL_ONLY_USED="${INSTALL_ONLY_USED} $1"
      shift 2
      ;;
    --iso) require_opt_val "$1" "$#" "${2:-}"; ISO_PATH="$2"; INSTALL_ONLY_USED="${INSTALL_ONLY_USED} $1"; shift 2 ;;
    --download-iso) AUTO_DOWNLOAD_ISO=1; INSTALL_ONLY_USED="${INSTALL_ONLY_USED} $1"; shift ;;
    --index) require_opt_val "$1" "$#" "${2:-}"; WIM_INDEX="$2"; INSTALL_ONLY_USED="${INSTALL_ONLY_USED} $1"; shift 2 ;;
    --uefi) require_opt_val "$1" "$#" "${2:-}"; UEFI_IMG="$2"; INSTALL_ONLY_USED="${INSTALL_ONLY_USED} $1"; shift 2 ;;
    --flash-uefi) require_opt_val "$1" "$#" "${2:-}"; FLASH_UEFI="$2"; INSTALL_ONLY_USED="${INSTALL_ONLY_USED} $1"; shift 2 ;;
    --confirm-single-boot) CONFIRM_SINGLE_BOOT=1; INSTALL_ONLY_USED="${INSTALL_ONLY_USED} $1"; shift ;;
    --confirm-legacy-slot) CONFIRM_LEGACY_SLOT=1; INSTALL_ONLY_USED="${INSTALL_ONLY_USED} $1"; shift ;;
    --boot-restore) require_opt_val "$1" "$#" "${2:-}"; BOOT_RESTORE="$2"; RESTORE_ONLY_USED="${RESTORE_ONLY_USED} $1"; shift 2 ;;
    --stock-boot) require_opt_val "$1" "$#" "${2:-}"; STOCK_BOOT="$2"; RESTORE_ONLY_USED="${RESTORE_ONLY_USED} $1"; shift 2 ;;
    --backup-gpt) require_opt_val "$1" "$#" "${2:-}"; BACKUP_GPT="$2"; RESTORE_ONLY_USED="${RESTORE_ONLY_USED} $1"; shift 2 ;;
    --lang)
      case "${2:-}" in
        zh|en) SHENG_LANG="$2"; shift 2 ;;
        *) echo "[ERROR] --lang zh | en" >&2; exit 1 ;;
      esac ;;
    --non-interactive) NON_INTERACTIVE=1; shift ;;
    --dry-run) SKIP_FLASH=1; shift ;;
    -h|--help) usage; exit 0 ;;
    *) echo "[ERROR] Unknown option: $1"; usage; exit 1 ;;
  esac
done

if [[ -z "$SHENG_LANG" && "$NON_INTERACTIVE" == 1 ]]; then SHENG_LANG=en; fi
while [[ -z "$SHENG_LANG" ]]; do
  cat "$SCRIPT_DIR/lang/menu.txt"
  printf '[1/2/Q] '
  IFS= read -r selection || exit 1
  case "${selection%$'\r'}" in
    1) SHENG_LANG=zh ;;
    2) SHENG_LANG=en ;;
    q|Q) exit 0 ;;
  esac
done
export SHENG_LANG PYTHONUTF8=1 PYTHONIOENCODING=utf-8
# Load strings as data. Bash 3.2 on macOS has no associative arrays.
ui_count=0
while IFS='=' read -r key value; do
  [[ "$key" =~ ^[A-Z0-9_]+$ && -n "$value" ]] || exit 1
  printf -v "UI_$key" '%s' "$value"
  ui_count=$((ui_count + 1))
done < "$SCRIPT_DIR/lang/$SHENG_LANG.txt"
if [[ "$ui_count" != 132 ]]; then
  echo "[ERROR] Incomplete installer/lang/$SHENG_LANG.txt" >&2
  exit 1
fi

echo "========================================================================"
echo "$UI_TITLE"
echo "========================================================================"

if [[ -n "$ACTION_CONFLICT" ]]; then
  echo "[ERROR] $UI_CONFLICT: $ACTION_CONFLICT"
  exit 1
fi

if ! command -v python3 >/dev/null 2>&1; then
  echo "[ERROR] $UI_PYTHON"
  echo "  macOS: brew install python"
  echo "  Linux: sudo apt install python3"
  exit 1
fi

if [[ "$NON_INTERACTIVE" == "0" && -z "$ACTION" ]]; then
  echo ""
  echo "$UI_OPERATION"
  echo "$UI_FRESH"
  echo "$UI_UPDATE"
  echo "$UI_RESTORE"
  read -rp "$UI_CHOOSE3: " action_choice
  case "${action_choice:-1}" in
    1) ACTION="install" ;;
    2) ACTION="update-drivers" ;;
    3) ACTION="restore-android" ;;
    *) echo "[ERROR] $UI_INVALID"; exit 1 ;;
  esac
fi

ACTION="${ACTION:-install}"
if [[ "$ACTION" != "install" && "$ACTION" != "update-drivers" && "$ACTION" != "restore-android" ]]; then
  echo "[ERROR] $UI_BAD_ACTION"
  exit 1
fi
if [[ "$ACTION" == "restore-android" && -n "$INSTALL_ONLY_USED" ]]; then
  echo "[ERROR] $UI_INSTALL_ONLY: $INSTALL_ONLY_USED"
  exit 1
fi
if [[ "$ACTION" != "restore-android" && -n "$RESTORE_ONLY_USED" ]]; then
  echo "[ERROR] $UI_RESTORE_ONLY: $RESTORE_ONLY_USED"
  exit 1
fi

resolve_release_root() {
  python3 - "$RELEASE_DIR" "$SCRIPT_DIR" "$PWD" "$ACTION" <<'PYEOF'
from __future__ import annotations
import re, sys
from pathlib import Path

rel_arg, script_dir, cwd, action = sys.argv[1], sys.argv[2], sys.argv[3], sys.argv[4]

def is_valid_install_root(p: Path) -> bool:
    gpt_py = p / "installer" / "gen_dual_gpt.py"
    pdb_py = p / "installer" / "patch_dualboot.py"
    ra_py = p / "installer" / "restore_android.py"
    efb_py = p / "installer" / "ensure_fastboot.py"
    if not (
        (p / "installer" / "generate_payload.py").is_file()
        and ra_py.is_file()
        and gpt_py.is_file()
        and pdb_py.is_file()
        and efb_py.is_file()
        and (p / "dist" / "UEFI-sheng.img").is_file()
        and (p / "dist" / "drivers").is_dir()
    ):
        return False
    try:
        gpt_txt = gpt_py.read_text(encoding="utf-8", errors="ignore")
        pdb_txt = pdb_py.read_text(encoding="utf-8", errors="ignore")
        ra_txt = ra_py.read_text(encoding="utf-8", errors="ignore")
        efb_txt = efb_py.read_text(encoding="utf-8", errors="ignore")
        return (
            "--fastboot-hex" in gpt_txt
            and "validate_backup_stock_gpt" in gpt_txt
            and "validate_stock_boot_bytes" in pdb_txt
            and "preflight-fresh-repart" in ra_txt
            and "expected-total-userdata" in ra_txt
            and "check_getvar_all_no_foreign_parts" in ra_txt
            and "ensure_fastboot" in efb_txt
        )
    except OSError:
        return False

def is_valid_restore_root(p: Path) -> bool:
    gpt_py = p / "installer" / "gen_dual_gpt.py"
    pdb_py = p / "installer" / "patch_dualboot.py"
    ra_py = p / "installer" / "restore_android.py"
    efb_py = p / "installer" / "ensure_fastboot.py"
    if not (
        ra_py.is_file()
        and gpt_py.is_file()
        and pdb_py.is_file()
        and efb_py.is_file()
    ):
        return False
    try:
        gpt_txt = gpt_py.read_text(encoding="utf-8", errors="ignore")
        pdb_txt = pdb_py.read_text(encoding="utf-8", errors="ignore")
        ra_txt = ra_py.read_text(encoding="utf-8", errors="ignore")
        efb_txt = efb_py.read_text(encoding="utf-8", errors="ignore")
        return (
            "--restore-stock" in gpt_txt
            and "validate_backup_stock_gpt" in gpt_txt
            and "validate_stock_boot_bytes" in pdb_txt
            and "def run_restore" in ra_txt
            and "preflight-fresh-repart" in ra_txt
            and "expected-total-userdata" in ra_txt
            and "check_getvar_all_no_foreign_parts" in ra_txt
            and "ensure_fastboot" in efb_txt
        )
    except OSError:
        return False

def ver_key(name: str) -> tuple:
    m = re.search(r"v?(\d+(?:\.\d+)+)", name, re.I)
    if m:
        nums = tuple(int(x) for x in m.group(1).split("."))
        return (1, nums, name.lower())
    return (0, (), name.lower())

check_fn = is_valid_restore_root if action == "restore-android" else is_valid_install_root

def scan_base(base: Path) -> Path | None:
    if not base.is_dir():
        return None
    for cand in (base, base.parent):
        if check_fn(cand):
            return cand.resolve()
    try:
        entries = [d for d in base.iterdir() if d.is_dir() and d.name.lower().startswith("sharkywoa-sheng")]
    except OSError:
        entries = []
    entries.sort(key=lambda d: ver_key(d.name), reverse=True)
    for d in entries:
        for cand in (d, d / "SharkyWoA-sheng"):
            if check_fn(cand):
                return cand.resolve()
    return None

if rel_arg:
    found = scan_base(Path(rel_arg).expanduser())
    if found:
        print(found)
        raise SystemExit(0)
    raise SystemExit(1)

for base in (Path(script_dir), Path(cwd)):
    found = scan_base(base)
    if found:
        print(found)
        raise SystemExit(0)
raise SystemExit(1)
PYEOF
}

if ! REPO_ROOT="$(resolve_release_root)"; then
  echo "[ERROR] $UI_RELEASE"
  exit 1
fi
INSTALLER_DIR="$REPO_ROOT/installer"
WORK_DIR="${WORK_DIR_OVERRIDE:-$REPO_ROOT/out_installer}"
echo "[OK] $UI_ROOT: $REPO_ROOT"

FASTBOOT_EXE="fastboot"
ensure_fastboot_ready() {
  local fb_resolved
  if ! fb_resolved="$(python3 "$INSTALLER_DIR/ensure_fastboot.py" --release-dir "$REPO_ROOT" --work-dir "$WORK_DIR")"; then
    echo "[ERROR] $UI_FASTBOOT"
    exit 1
  fi
  if [[ -z "$fb_resolved" || ! -f "$fb_resolved" ]]; then
    echo "[ERROR] $UI_FASTBOOT: $fb_resolved"
    exit 1
  fi
  local fb_dir
  FASTBOOT_EXE="$fb_resolved"
  fb_dir="$(dirname "$FASTBOOT_EXE")"
  export WINSHENG_FASTBOOT="$FASTBOOT_EXE"
  export PATH="$fb_dir:$PATH"
}

if [[ "$ACTION" == "restore-android" ]]; then
  if [[ "$SKIP_FLASH" == "0" ]]; then
    ensure_fastboot_ready
  fi
  RESTORE_ARGS=(
    "$INSTALLER_DIR/restore_android.py"
    --work-dir "$WORK_DIR"
  )
  [[ -n "$BOOT_RESTORE" ]] && RESTORE_ARGS+=(--boot-restore "$BOOT_RESTORE")
  [[ -n "$STOCK_BOOT" ]] && RESTORE_ARGS+=(--stock-boot "$STOCK_BOOT")
  [[ -n "$BACKUP_GPT" ]] && RESTORE_ARGS+=(--backup-gpt "$BACKUP_GPT")
  [[ -n "$WIPE_USERDATA" ]] && RESTORE_ARGS+=(--wipe-userdata "$WIPE_USERDATA")
  [[ "$NON_INTERACTIVE" == "1" ]] && RESTORE_ARGS+=(--non-interactive)
  [[ "$SKIP_FLASH" == "1" ]] && RESTORE_ARGS+=(--dry-run)
  exec python3 "${RESTORE_ARGS[@]}"
fi

if [[ "$SKIP_FLASH" == "0" ]]; then
  ensure_fastboot_ready
fi
for tool in wimlib-imagex mcopy; do
  if ! command -v "$tool" >/dev/null 2>&1; then
    if [[ "$SKIP_FLASH" == "1" && "$tool" == "mcopy" ]]; then continue; fi
    echo "[ERROR] $UI_MISSING: $tool"
    echo "  macOS: brew install wimlib dosfstools mtools"
    echo "  Linux: sudo apt install wimtools dosfstools mtools"
    exit 1
  fi
done
if [[ "$SKIP_FLASH" == "0" ]] && ! command -v mkfs.vfat >/dev/null 2>&1 && ! command -v mkfs.fat >/dev/null 2>&1; then
  echo "[ERROR] $UI_MISSING: mkfs.vfat / dosfstools"
  exit 1
fi

pick_local_iso() {
  local iso_list=()
  while IFS= read -r line; do
    [[ -n "$line" ]] && iso_list+=("$line")
  done < <(python3 - "$SCRIPT_DIR" "$PWD" "$REPO_ROOT" "$(dirname "$REPO_ROOT")" "$WORK_DIR" <<'PYEOF'
import sys
from pathlib import Path

seen = set()
found = []
for raw in sys.argv[1:]:
    if not raw:
        continue
    d = Path(raw)
    if not d.is_dir():
        continue
    try:
        for p in d.iterdir():
            if p.is_file() and p.suffix.lower() == ".iso":
                rp = p.resolve()
                key = str(rp).lower()
                if key not in seen:
                    seen.add(key)
                    found.append(rp)
    except OSError:
        pass

found.sort(key=lambda p: (p.name.lower(), str(p).lower()))
for p in found:
    print(p)
PYEOF
  )

  if [[ "${#iso_list[@]}" -gt 0 ]]; then
    echo ""
    echo "$UI_ISO_FOUND"
    local idx=1
    for f in "${iso_list[@]}"; do
      local sz_gib
      sz_gib="$(python3 -c 'import os,sys; print(f"{os.path.getsize(sys.argv[1])/(1024**3):.2f} GiB")' "$f" 2>/dev/null || echo "?")"
      echo "  ${idx}) $(basename "$f") (${sz_gib}) [${f}]"
      idx=$((idx + 1))
    done
    local sel=""
    read -rp "$UI_ISO_SELECT: " sel
    sel="${sel:-1}"
    if [[ "$sel" =~ ^[0-9]+$ ]] && (( sel >= 1 && sel <= ${#iso_list[@]} )); then
      ISO_PATH="${iso_list[$((sel - 1))]}"
      echo "[OK] $UI_ISO_OK: $ISO_PATH"
    else
      sel="${sel%\"}"
      sel="${sel#\"}"
      sel="${sel%\'}"
      sel="${sel#\'}"
      ISO_PATH="${sel/#\~/$HOME}"
    fi
  else
    local raw_iso=""
    read -rp "$UI_ISO_PATH: " raw_iso
    raw_iso="${raw_iso%\"}"
    raw_iso="${raw_iso#\"}"
    raw_iso="${raw_iso%\'}"
    raw_iso="${raw_iso#\'}"
    ISO_PATH="${raw_iso/#\~/$HOME}"
  fi
}

if [[ "$NON_INTERACTIVE" == "0" ]]; then
  if [[ -z "$ISO_PATH" && "$AUTO_DOWNLOAD_ISO" == "0" ]]; then
    echo ""
    echo "$UI_ISO"
    echo "$UI_DOWNLOAD"
    echo "$UI_LOCAL"
    read -rp "$UI_CHOOSE2: " iso_src_choice
    case "${iso_src_choice:-1}" in
      1) AUTO_DOWNLOAD_ISO=1 ;;
      2) pick_local_iso ;;
      *) echo "[ERROR] $UI_INVALID"; exit 1 ;;
    esac
  fi

  if [[ -z "$RAM_GB" && -z "$UEFI_IMG" ]]; then
    echo ""
    echo "$UI_RAM"
    echo "  1) 8GB RAM  (UEFI-sheng.img)"
    echo "  2) 12GB RAM (UEFI-sheng-12gb.img)"
    echo "  3) 16GB RAM (UEFI-sheng-16gb.img)"
    read -rp "$UI_CHOOSE3: " ram_choice
    case "${ram_choice:-1}" in
      1) RAM_GB="8" ;;
      2) RAM_GB="12" ;;
      3) RAM_GB="16" ;;
      *) echo "[ERROR] $UI_INVALID"; exit 1 ;;
    esac
  fi

  if [[ -z "$MODE" ]]; then
    echo ""
    if [[ "$ACTION" == "update-drivers" ]]; then
      echo "$UI_LAYOUT"
      echo "$UI_DUAL_NOW"
      echo "$UI_SINGLE_NOW"
    else
      echo "$UI_MODE"
      echo "$UI_DUAL"
      echo "$UI_SINGLE"
    fi
    read -rp "$UI_CHOOSE2: " choice
    case "${choice:-1}" in
      1) MODE="dual" ;;
      2) MODE="single" ;;
      *) echo "[ERROR] $UI_INVALID"; exit 1 ;;
    esac
  fi

  if [[ "$ACTION" == "install" ]]; then
    if [[ "$MODE" == "dual" ]]; then
      if [[ -z "$REPARTITION" ]]; then
        read -rp "$UI_RESIZE: " rp
        if ! REPARTITION="$(parse_yes_no "$rp" "yes")"; then
          echo "[ERROR] $UI_INVALID"
          exit 1
        fi
      fi
      if [[ "$REPARTITION" == "yes" && -z "$WIN_GB" ]]; then
        read -rp "$UI_SIZE: " WIN_GB
        WIN_GB="${WIN_GB:-64}"
      fi
      if [[ "$REPARTITION" == "yes" && ( -z "$WIPE_USERDATA" || "$WIPE_USERDATA" == "yes" ) ]]; then
        echo ""
        echo "$UI_WIPE1"
        echo "$UI_WIPE2"
        echo "$UI_WIPE3"
        read -rp "$UI_WIPE: " wu
        if ! wu_parsed="$(parse_yes_no "$wu" "no")"; then
          echo "[ERROR] $UI_INVALID"
          exit 1
        fi
        if [[ "$wu_parsed" != "yes" ]]; then
          echo "$UI_CANCEL"
          echo "$UI_EXISTING"
          exit 1
        fi
        WIPE_USERDATA="yes"
      fi
    fi

    if [[ -z "$WIN_USER" ]]; then
      read -rp "$UI_USER: " WIN_USER
      WIN_USER="${WIN_USER:-sheng}"
    fi
    if [[ -z "$WIN_PASS" ]]; then
      read -rsp "$UI_PASS: " WIN_PASS
      echo ""
    fi
  fi

  if [[ -z "$FLASH_UEFI" ]]; then
    echo ""
    if [[ "$ACTION" == "update-drivers" ]]; then
      echo "$UI_UPDATE_METHOD"
      echo "$UI_AUTO"
      echo "$UI_MIGRATE"
      echo "$UI_TEMP3"
      read -rp "$UI_CHOOSE3: " flash_uefi_choice
      case "${flash_uefi_choice:-1}" in
        1) FLASH_UEFI="auto" ;;
        2) FLASH_UEFI="dualboot" ;;
        3) FLASH_UEFI="no" ;;
        *) echo "[ERROR] $UI_INVALID"; exit 1 ;;
      esac
    else
      echo "$UI_BOOT_METHOD"
      echo "$UI_MENU"
      echo "$UI_TEMP2"
      echo "$UI_LEGACY"
      read -rp "$UI_CHOOSE3: " flash_uefi_choice
      case "${flash_uefi_choice:-1}" in
        1) FLASH_UEFI="dualboot" ;;
        2) FLASH_UEFI="no" ;;
        3) FLASH_UEFI="legacy-slot" ;;
        *) echo "[ERROR] $UI_INVALID"; exit 1 ;;
      esac
    fi
  fi
fi

download_official_iso() {
  mkdir -p "$WORK_DIR"
  local dst="$WORK_DIR/$DEFAULT_WIN11_ISO_NAME"
  local cur_sz=0
  if [[ -f "$dst" ]]; then
    cur_sz="$(wc -c < "$dst" | tr -d '[:space:]')"
    if [[ "$cur_sz" == "$DEFAULT_WIN11_ISO_BYTES" ]]; then
      echo "[OK] Reusing verified official en-US ISO: $dst (6.80 GiB)"
      ISO_PATH="$dst"
      return 0
    fi
    echo "[INFO] Resuming incomplete ISO download ($((cur_sz / 1048576)) / $((DEFAULT_WIN11_ISO_BYTES / 1048576)) MiB)..."
  else
    echo "$UI_GET_ISO"
    echo "       URL: $DEFAULT_WIN11_ISO_URL"
  fi
  if ! command -v curl >/dev/null 2>&1; then
    echo "[ERROR] $UI_MISSING: curl"
    exit 1
  fi
  curl -fL -C - --retry 5 --retry-delay 3 --progress-bar -o "$dst" "$DEFAULT_WIN11_ISO_URL"
  cur_sz="$(wc -c < "$dst" | tr -d '[:space:]')"
  if [[ "$cur_sz" != "$DEFAULT_WIN11_ISO_BYTES" ]]; then
    echo "[ERROR] $UI_ISO_RETRY: $cur_sz/$DEFAULT_WIN11_ISO_BYTES"
    exit 1
  fi
  echo "[OK] Official en-US Windows 11 ARM64 ISO downloaded & size-verified: $dst"
  ISO_PATH="$dst"
}

if [[ "$AUTO_DOWNLOAD_ISO" == "1" && -n "$ISO_PATH" ]]; then
  echo "[ERROR] $UI_ISO_ONE"
  exit 1
fi
if [[ "$AUTO_DOWNLOAD_ISO" == "1" && -z "$ISO_PATH" ]]; then
  if [[ "$SKIP_FLASH" == "1" ]]; then
    echo "[DRY-RUN] Would auto-download official en-US ISO from Microsoft CDN to $WORK_DIR/$DEFAULT_WIN11_ISO_NAME"
  else
    download_official_iso
  fi
fi
if [[ "$SKIP_FLASH" == "0" && -z "$ISO_PATH" ]]; then
  echo "[ERROR] $UI_ISO_NEED"
  exit 1
fi
if [[ -n "$ISO_PATH" && ! -f "$ISO_PATH" ]]; then
  echo "[ERROR] $UI_ISO_BAD: $ISO_PATH"
  exit 1
fi

ACTION="${ACTION:-install}"
if [[ "$ACTION" != "install" && "$ACTION" != "update-drivers" ]]; then
  echo "[ERROR] $UI_BAD_ACTION"
  exit 1
fi
if [[ "$ACTION" == "update-drivers" && ( -n "$REPARTITION" || -n "$WIPE_USERDATA" ) ]]; then
  echo "[ERROR] $UI_UPDATE_LAYOUT"
  exit 1
fi
RAM_GB="${RAM_GB:-8}"
if [[ "$RAM_GB" != "8" && "$RAM_GB" != "12" && "$RAM_GB" != "16" ]]; then
  echo "[ERROR] $UI_BAD_RAM"
  exit 1
fi
if [[ -z "$UEFI_IMG" ]]; then
  if [[ "$RAM_GB" == "12" ]]; then
    UEFI_IMG="$REPO_ROOT/dist/UEFI-sheng-12gb.img"
  elif [[ "$RAM_GB" == "16" ]]; then
    UEFI_IMG="$REPO_ROOT/dist/UEFI-sheng-16gb.img"
  else
    UEFI_IMG="$REPO_ROOT/dist/UEFI-sheng.img"
  fi
fi
DUALBOOT_SHIM="$REPO_ROOT/dist/BootShim.Dualboot.bin"
if [[ "$RAM_GB" == "12" ]]; then
  UEFI_FD="$REPO_ROOT/dist/SILICIUM_UEFI_12GB.fd"
elif [[ "$RAM_GB" == "16" ]]; then
  UEFI_FD="$REPO_ROOT/dist/SILICIUM_UEFI_16GB.fd"
else
  UEFI_FD="$REPO_ROOT/dist/SILICIUM_UEFI.fd"
fi
MODE="${MODE:-dual}"
if [[ "$MODE" != "dual" && "$MODE" != "single" ]]; then
  echo "[ERROR] $UI_BAD_MODE"
  exit 1
fi
if [[ "$ACTION" == "update-drivers" ]]; then
  REPARTITION="no"
elif [[ "$MODE" == "single" ]]; then
  if [[ -n "$REPARTITION" ]]; then
    echo "[ERROR] $UI_SINGLE_LAYOUT"
    exit 1
  fi
  REPARTITION="no"
else
  REPARTITION="${REPARTITION:-yes}"
fi
if [[ "$REPARTITION" != "yes" && "$REPARTITION" != "no" ]]; then
  echo "[ERROR] $UI_BAD_BOOL: --repartition"
  exit 1
fi
if [[ "$ACTION" == "install" && "$MODE" == "dual" && "$REPARTITION" == "yes" ]]; then
  WIPE_USERDATA="${WIPE_USERDATA:-yes}"
  if [[ "$WIPE_USERDATA" == "no" ]]; then
    echo "[ERROR] $UI_WIPE_REQUIRED"
    echo "$UI_WIPE2"
    echo "$UI_EXISTING"
    exit 1
  fi
else
  if [[ -n "$WIPE_USERDATA" ]]; then
    echo "[ERROR] $UI_WIPE_ONLY"
    exit 1
  fi
  WIPE_USERDATA="no"
fi
if [[ "$WIPE_USERDATA" != "yes" && "$WIPE_USERDATA" != "no" ]]; then
  echo "[ERROR] $UI_BAD_BOOL: --wipe-userdata"
  exit 1
fi
WIN_GB="${WIN_GB:-64}"
WIN_USER="${WIN_USER:-sheng}"
if [[ "$ACTION" == "update-drivers" ]]; then
  FLASH_UEFI="${FLASH_UEFI:-auto}"
else
  FLASH_UEFI="${FLASH_UEFI:-no}"
fi
if [[ "$FLASH_UEFI" == "yes" ]]; then
  FLASH_UEFI="dualboot"
fi
if [[ "$FLASH_UEFI" != "auto" && "$FLASH_UEFI" != "dualboot" && "$FLASH_UEFI" != "legacy-slot" && "$FLASH_UEFI" != "no" ]]; then
  echo "[ERROR] $UI_FLASH_MODE"
  exit 1
fi
if [[ "$ACTION" == "install" && "$FLASH_UEFI" == "auto" ]]; then
  FLASH_UEFI="no"
fi
if [[ "$FLASH_UEFI" == "legacy-slot" ]]; then
  if [[ "$ACTION" == "update-drivers" || ( "$ACTION" == "install" && "$MODE" == "dual" && "$REPARTITION" == "no" ) ]]; then
    echo "[ERROR] $UI_OLD_LAYOUT"
    echo "$UI_USE_MENU"
    exit 1
  fi
  if [[ "$SKIP_FLASH" == "0" && "$NON_INTERACTIVE" == "1" && "$CONFIRM_LEGACY_SLOT" != "1" ]]; then
    echo "[ERROR] $UI_NEED_LEGACY"
    echo "$UI_USE_MENU"
    exit 1
  fi
fi
if [[ "$MODE" == "single" && "$SKIP_FLASH" == "0" && "$NON_INTERACTIVE" == "1" && "$CONFIRM_SINGLE_BOOT" != "1" ]]; then
  echo "[ERROR] $UI_NEED_SINGLE"
  echo "$UI_S_SAME"
  echo "$UI_S_WARN"
  exit 1
fi
if [[ "$FLASH_UEFI" == "dualboot" ]]; then
  if [[ ! -f "$DUALBOOT_SHIM" || ! -f "$UEFI_FD" ]]; then
    echo "[ERROR] $UI_NO_IMAGE: dist/BootShim.Dualboot.bin, $UEFI_FD"
    exit 1
  fi
fi

if [[ "$ACTION" == "install" && "$MODE" == "dual" && "$WIN_GB" -lt 32 ]]; then
  echo "[ERROR] $UI_BAD_SIZE"
  exit 1
fi

UEFI_FLASH_DESC="$UI_F_TEMP"
if [[ "$FLASH_UEFI" == "dualboot" ]]; then
  UEFI_FLASH_DESC="$UI_F_MENU"
elif [[ "$FLASH_UEFI" == "auto" ]]; then
  UEFI_FLASH_DESC="$UI_F_AUTO"
elif [[ "$FLASH_UEFI" == "legacy-slot" ]]; then
  UEFI_FLASH_DESC="$UI_F_LEGACY"
fi

echo ""
echo "$UI_SUMMARY"
echo "$UI_ACTION: $ACTION"
echo "  RAM / UEFI  : ${RAM_GB}GB ($(basename "$UEFI_IMG"))"
echo "$UI_FLASH: $UEFI_FLASH_DESC"
echo "$UI_PART: $MODE"
if [[ "$ACTION" == "install" ]]; then
  [[ "$MODE" == "dual" ]] && echo "$UI_REPART: $REPARTITION (Windows = ${WIN_GB} GB, ESP = 300 MiB, WipeUserdata = $WIPE_USERDATA)"
  echo "$UI_NAME: $WIN_USER"
  echo "$UI_PASSWORD: $([[ -z "$WIN_PASS" ]] && echo "$UI_EMPTY" || echo '********')"
  echo "$UI_INDEX: $([[ "$WIM_INDEX" == "0" ]] && echo "$UI_DETECT" || echo "$WIM_INDEX")"
else
  echo "$UI_SAFE"
fi
echo "  ISO         : ${ISO_PATH:-<none>}"
echo ""

rm -rf "$WORK_DIR/payload"
STAGE_IMG="$WORK_DIR/winstage.img"
GEN_ARGS=(
  "$INSTALLER_DIR/generate_payload.py"
  --action "$ACTION"
  --mode "$MODE"
  --win-gb "$WIN_GB"
  --username "$WIN_USER"
  --password "$WIN_PASS"
  --index "$WIM_INDEX"
  --flash-uefi "$FLASH_UEFI"
  --out "$WORK_DIR/payload"
)
if [[ "$NON_INTERACTIVE" == "1" ]]; then
  GEN_ARGS+=(--non-interactive)
fi
if [[ -n "$ISO_PATH" ]]; then
  GEN_ARGS+=(--iso "$ISO_PATH")
else
  GEN_ARGS+=(--skip-iso)
fi
if [[ "$FLASH_UEFI" == "auto" ]]; then
  GEN_ARGS+=(--uefi-img "$UEFI_IMG")
  if [[ -f "$DUALBOOT_SHIM" && -f "$UEFI_FD" ]]; then
    GEN_ARGS+=(--dualboot-shim "$DUALBOOT_SHIM" --uefi-fd "$UEFI_FD")
  fi
elif [[ "$FLASH_UEFI" == "dualboot" ]]; then
  GEN_ARGS+=(--uefi-img "$UEFI_IMG" --dualboot-shim "$DUALBOOT_SHIM" --uefi-fd "$UEFI_FD")
fi
if [[ "$SKIP_FLASH" == "0" ]]; then
  GEN_ARGS+=(--build-stage-img "$STAGE_IMG" --stage-mb 0)
fi

echo "$UI_PAYLOAD"
WINSHENG_CLEAN_PAYLOAD_BEFORE_SPARSE=1 python3 "${GEN_ARGS[@]}"

if [[ "$SKIP_FLASH" == "1" ]]; then
  echo "$UI_DRY: $WORK_DIR/payload"
  exit 0
fi

echo ""
echo "[STEP 1/4] $UI_WAIT"
SERIAL="$(python3 "$INSTALLER_DIR/restore_android.py" --helper wait-verify-device)"
echo "[OK] Verified single fastboot device: serial=$SERIAL (product=sheng, unlocked=yes)"

if [[ ! -f "$UEFI_IMG" ]]; then
  echo "[ERROR] $UI_NO_IMAGE: $UEFI_IMG"
  exit 1
fi

LEGACY_CUR_SLOT=""
LEGACY_OTHER_SLOT=""
if [[ "$FLASH_UEFI" == "legacy-slot" ]]; then
  LEGACY_CUR_SLOT="$(python3 "$INSTALLER_DIR/restore_android.py" --helper get-slot --serial "$SERIAL")"
  if [[ "$LEGACY_CUR_SLOT" == "b" ]]; then
    LEGACY_OTHER_SLOT="a"
  else
    LEGACY_OTHER_SLOT="b"
  fi
  if [[ "$NON_INTERACTIVE" == "0" ]]; then
    echo ""
    echo "$UI_L_WARN: boot_$LEGACY_OTHER_SLOT"
    echo "$UI_L_ACTIVE: boot_$LEGACY_CUR_SLOT"
    echo "$UI_L_RISK"
    echo "$UI_L_LOSS"
    read -rp "$UI_L_CONFIRM boot_$LEGACY_CUR_SLOT: " legacy_confirm
    if [[ "$legacy_confirm" != "FLASH-INACTIVE" ]]; then
      echo "$UI_CANCEL"
      exit 1
    fi
  fi
fi

if [[ "$ACTION" == "install" && "$MODE" == "dual" && "$REPARTITION" == "yes" ]]; then
  echo "[STEP 2/4] $UI_GPT"
  echo "$UI_PROTECT"
  UDATA_SZ="$(python3 "$INSTALLER_DIR/restore_android.py" --helper preflight-fresh-repart --serial "$SERIAL")"
  python3 "$INSTALLER_DIR/gen_dual_gpt.py" --fastboot-hex --userdata-size "$UDATA_SZ" --win-gb "$WIN_GB" --out "$WORK_DIR/gpt_both0_dual.bin"
  mkdir -p "$REPO_ROOT/out_installer"
  cp "$WORK_DIR/gpt_both0_dual.bin" "$REPO_ROOT/out_installer/repartition.pending"
  "$FASTBOOT_EXE" -s "$SERIAL" flash partition:0 "$WORK_DIR/gpt_both0_dual.bin"
  "$FASTBOOT_EXE" -s "$SERIAL" reboot bootloader
  python3 "$INSTALLER_DIR/restore_android.py" --helper wait-reboot --serial "$SERIAL"
  # Verify Dual-Boot partitions, requested WIN_GB, and exact pre-repartition LUN 0 total capacity BEFORE userdata erase!
  python3 "$INSTALLER_DIR/restore_android.py" --helper verify-mode --serial "$SERIAL" --mode dual --expected-win-gb "$WIN_GB" --expected-total-userdata "$UDATA_SZ"
  if [[ "$WIPE_USERDATA" == "yes" ]]; then
    echo "[STEP 2b/4] $UI_ERASING"
    "$FASTBOOT_EXE" -s "$SERIAL" erase userdata
    "$FASTBOOT_EXE" -s "$SERIAL" erase metadata
    rm -f "$REPO_ROOT/out_installer/repartition.pending"
  fi
else
  echo "[STEP 2/4] $UI_SKIP_GPT"
  if [[ "$MODE" == "dual" && -e "$REPO_ROOT/out_installer/repartition.pending" ]]; then
    echo "[ERROR] $UI_PENDING: $REPO_ROOT/out_installer/repartition.pending"
    exit 1
  fi
  python3 "$INSTALLER_DIR/restore_android.py" --helper verify-mode --serial "$SERIAL" --mode "$MODE"
fi

TARGET_STAGE_PART="winstage"
TARGET_ESP_PART="winesp"
if [[ "$MODE" == "single" ]]; then
  TARGET_STAGE_PART="super"
  TARGET_ESP_PART="rescue"
  if [[ "$NON_INTERACTIVE" == "0" ]]; then
    echo ""
    echo "$UI_S_WARN"
    echo "$UI_S_SAME"
    echo "$UI_S_UNKNOWN"
    echo "$UI_S_LOSS"
    read -rp "$UI_S_CONFIRM: " sb_confirm
    if [[ "$sb_confirm" != "ERASE-SUPER" ]]; then
      echo "$UI_CANCEL"
      exit 1
    fi
  fi
fi
echo "[STEP 3/4] $UI_STAGING: $TARGET_STAGE_PART, $TARGET_ESP_PART"
"$FASTBOOT_EXE" -s "$SERIAL" erase "$TARGET_STAGE_PART"
python3 "$INSTALLER_DIR/flash_raw_sparse.py" --serial "$SERIAL" --partition "$TARGET_STAGE_PART" --image "$STAGE_IMG"
rm -f "$STAGE_IMG"
# Erase previous ESP ONLY after winstage has flashed cleanly so UEFI boots WinPE on winstage
# while never leaving the device unbootable if flashing is interrupted.
"$FASTBOOT_EXE" -s "$SERIAL" erase "$TARGET_ESP_PART"

echo "[STEP 3b/4] $UI_RESTART_FB"
"$FASTBOOT_EXE" -s "$SERIAL" reboot bootloader
python3 "$INSTALLER_DIR/restore_android.py" --helper wait-reboot --serial "$SERIAL"

if [[ "$ACTION" == "update-drivers" ]]; then
  echo "[STEP 4/4] $UI_WINPE_UPDATE"
  echo "$UI_SAFE"
else
  echo "[STEP 4/4] $UI_WINPE_INSTALL"
  echo "$UI_FORMAT"
fi
if [[ "$FLASH_UEFI" == "legacy-slot" ]]; then
  CUR_SLOT="$(python3 "$INSTALLER_DIR/restore_android.py" --helper get-slot --serial "$SERIAL")"
  if [[ "$CUR_SLOT" != "$LEGACY_CUR_SLOT" ]]; then
    echo "[ERROR] $UI_SLOT_CHANGE: $LEGACY_CUR_SLOT/$CUR_SLOT"
    exit 1
  fi
  OTHER_SLOT="$LEGACY_OTHER_SLOT"
  echo "[STEP 4a/4] [Legacy 2-Slot] Flashing $(basename "$UEFI_IMG") to inactive slot 'boot_${OTHER_SLOT}' (preserving Android on 'boot_${CUR_SLOT}')..."
  "$FASTBOOT_EXE" -s "$SERIAL" flash "boot_${OTHER_SLOT}" "$UEFI_IMG"
  "$FASTBOOT_EXE" -s "$SERIAL" set_active "$OTHER_SLOT"
fi
"$FASTBOOT_EXE" -s "$SERIAL" boot "$UEFI_IMG"
echo ""
echo "[OK] $UI_POWER"
if [[ "$FLASH_UEFI" == "dualboot" ]]; then
  echo "$UI_END_MENU"
  echo "$UI_END_REBOOT"
elif [[ "$FLASH_UEFI" == "auto" ]]; then
  echo "$UI_END_AUTO"
elif [[ "$FLASH_UEFI" == "legacy-slot" ]]; then
  echo "     UEFI flashed to boot_${OTHER_SLOT} (active); stock Android preserved on boot_${CUR_SLOT}."
  echo "$UI_END_REBOOT"
else
  echo "$UI_END_TEMP: $(basename "$UEFI_IMG")"
fi
