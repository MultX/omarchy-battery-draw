#!/usr/bin/env bash
set -euo pipefail

ACTION="${1:-}"
BAT="${2:-}"

if [[ ! "${BAT}" =~ ^BAT[0-9]+$ ]]; then
  printf 'Invalid battery name: %s\n' "${BAT}" >&2
  exit 2
fi

SYSFS_DIR="/sys/class/power_supply/${BAT}"
END_FILE="${SYSFS_DIR}/charge_control_end_threshold"
START_FILE="${SYSFS_DIR}/charge_control_start_threshold"

if [[ ! -e "${END_FILE}" ]]; then
  printf 'Charge threshold not supported for %s\n' "${BAT}" >&2
  exit 3
fi

case "${ACTION}" in
  set)
    START="${3:-}"
    STOP="${4:-}"
    if [[ ! "${START}" =~ ^[0-9]+$ || ! "${STOP}" =~ ^[0-9]+$ ]]; then
      printf 'Thresholds must be integers\n' >&2
      exit 2
    fi
    if (( START < 0 || STOP > 100 || START >= STOP )); then
      printf 'Invalid threshold range: %s..%s\n' "${START}" "${STOP}" >&2
      exit 2
    fi

    if command -v tlp >/dev/null 2>&1 && [[ -d /etc/tlp.d ]]; then
      TMP="$(mktemp /etc/tlp.d/.10-battery-thresholds.conf.XXXXXX)"
      cat >"${TMP}" <<EOF
# Managed by Battery Draw plugin
START_CHARGE_THRESH_${BAT}=${START}
STOP_CHARGE_THRESH_${BAT}=${STOP}
EOF
      chmod 0644 "${TMP}"
      mv -f "${TMP}" /etc/tlp.d/10-battery-thresholds.conf
      tlp setcharge "${START}" "${STOP}" "${BAT}"
    else
      if [[ -w "${START_FILE}" ]]; then
        printf '%s\n' "${START}" >"${START_FILE}"
      fi
      printf '%s\n' "${STOP}" >"${END_FILE}"
    fi
    ;;

  fullcharge)
    if command -v tlp >/dev/null 2>&1; then
      tlp fullcharge "${BAT}"
    else
      if [[ -w "${START_FILE}" ]]; then
        printf '0\n' >"${START_FILE}"
      fi
      printf '100\n' >"${END_FILE}"
    fi
    ;;

  *)
    printf 'Usage: %s <set BAT0 START STOP | fullcharge BAT0>\n' "$0" >&2
    exit 2
    ;;
esac
