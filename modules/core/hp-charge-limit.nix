{ pkgs, config, ... }:

let
  hpChargeLimit = pkgs.callPackage ../../packages/hp-charge-limit-rs { };
  stateDir = "/var/lib/battery-limit";

  batteryLimit = pkgs.writeShellScriptBin "battery-limit" ''
    set -euo pipefail

    STATE_DIR="${stateDir}"
    STATE_FILE="$STATE_DIR/settings"
    UNIT="hp-charge-limit-rs.service"
    HPCL="${hpChargeLimit}/bin/hp-charge-limit-rs"
    SYSTEMCTL="${pkgs.systemd}/bin/systemctl"

    usage() {
      cat <<'EOF'
    Usage:
      sudo battery-limit <percent>            Stop at <percent>%, resume 5% lower
      sudo battery-limit set <stop> [start]   Stop at <stop>%, resume at <start>% (default stop-5)
      sudo battery-limit off | full | 100     Disable limiter, normal charging
      sudo battery-limit status               Show limiter and battery status
      sudo battery-limit limits               Show configured threshold

    Thresholds: 1-99 for a limit; 100/off means no limit.
    EOF
    }

    if [[ "$#" -eq 0 ]]; then usage; exit 0; fi
    case "$1" in
      -h|--help|help) usage; exit 0 ;;
    esac

    if [[ "$EUID" -ne 0 ]]; then
      if command -v sudo >/dev/null 2>&1; then
        exec sudo -- "$0" "$@"
      fi
      echo "Run as root (e.g. with sudo)." >&2
      exit 1
    fi

    clear_limit() {
      "$SYSTEMCTL" stop "$UNIT" >/dev/null 2>&1 || true
      rm -f "$STATE_FILE"
      "$HPCL" set auto >/dev/null 2>&1 || true
      echo "Battery limit disabled; normal charging restored."
    }

    set_limit() {
      local stop="$1"
      local start=""
      if [[ "$#" -ge 2 ]]; then start="$2"; fi

      if ! [[ "$stop" =~ ^[0-9]+$ ]]; then
        echo "Invalid stop threshold: $stop" >&2
        exit 1
      fi
      if [[ "$stop" -eq 100 ]]; then
        clear_limit
        return
      fi
      if (( stop < 1 || stop > 99 )); then
        echo "Stop threshold must be 1-99 (use 100/off for no limit)." >&2
        exit 1
      fi
      if [[ -z "$start" ]]; then
        if (( stop > 5 )); then start=$(( stop - 5 )); else start=0; fi
      fi
      if ! [[ "$start" =~ ^[0-9]+$ ]]; then
        echo "Invalid start threshold: $start" >&2
        exit 1
      fi
      if (( start < 0 || start >= stop )); then
        echo "Start threshold must be 0..stop-1." >&2
        exit 1
      fi

      install -d -m 0755 "$STATE_DIR"
      printf '%s %s\n' "$stop" "$start" > "$STATE_FILE.tmp"
      mv "$STATE_FILE.tmp" "$STATE_FILE"
      "$SYSTEMCTL" restart "$UNIT"
      echo "Battery limit set: stop at $stop%, resume at $start%."
    }

    show_status() {
      echo "== battery-limit =="
      if [[ -f "$STATE_FILE" ]]; then
        local stop="" start=""
        read -r stop start < "$STATE_FILE" || true
        echo "Threshold:  stop at $stop%, resume at $start%"
      else
        echo "Threshold:  off (normal charging)"
      fi
      local svc=""
      svc="$("$SYSTEMCTL" is-active "$UNIT" 2>/dev/null || true)"
      echo "Service:    $svc"
      echo
      echo "== battery =="
      "$HPCL" status || true
    }

    cmd="$1"
    case "$cmd" in
      status) show_status ;;
      limits)
        if [[ -f "$STATE_FILE" ]]; then
          read -r stop start < "$STATE_FILE"
          echo "stop=$stop start=$start"
        else
          echo "off"
        fi
        ;;
      off|full|disable) clear_limit ;;
      set)
        if [[ "$#" -lt 2 ]]; then
          echo "Missing threshold." >&2
          usage >&2
          exit 2
        fi
        if [[ "$#" -ge 3 ]]; then
          set_limit "$2" "$3"
        else
          set_limit "$2"
        fi
        ;;
      *)
        if [[ "$cmd" =~ ^[0-9]+$ ]]; then
          if [[ "$#" -ge 2 ]]; then
            set_limit "$cmd" "$2"
          else
            set_limit "$cmd"
          fi
        else
          echo "Unknown command: $cmd" >&2
          usage >&2
          exit 2
        fi
        ;;
    esac
  '';

  batteryLimitDaemon = pkgs.writeShellScriptBin "battery-limit-daemon" ''
    set -euo pipefail

    STATE_FILE="${stateDir}/settings"
    HPCL="${hpChargeLimit}/bin/hp-charge-limit-rs"

    if [[ ! -f "$STATE_FILE" ]]; then
      exit 0
    fi

    read -r stop start < "$STATE_FILE" || exit 0
    if ! [[ "$stop" =~ ^[0-9]+$ ]]; then
      echo "Invalid battery-limit state file: $STATE_FILE" >&2
      exit 1
    fi
    if ! [[ "$start" =~ ^[0-9]+$ ]]; then
      echo "Invalid battery-limit state file: $STATE_FILE" >&2
      exit 1
    fi

    exec "$HPCL" daemon \
      --stop "$stop" \
      --start "$start" \
      --run-mode inhibit \
      --off-mode hold \
      --off-min 40 \
      --stop-mode auto \
      --interval 30
  '';
in
{
  boot.kernelModules = [ "acpi_call" ];
  boot.extraModulePackages = [ config.boot.kernelPackages.acpi_call ];

  environment.systemPackages = [ pkgs.acpica-tools hpChargeLimit batteryLimit ];

  systemd.services.hp-charge-limit-rs = {
    description = "Battery charge limiter via HP WMI";
    wantedBy = [ "multi-user.target" ];
    after = [ "local-fs.target" ];
    path = [ pkgs.acpica-tools hpChargeLimit ];
    serviceConfig = {
      Type = "simple";
      ExecStart = "${batteryLimitDaemon}/bin/battery-limit-daemon";
      Restart = "on-failure";
      RestartSec = 5;
      TimeoutStopSec = 135;
      StateDirectory = "battery-limit";
      ProtectSystem = "full";
      ProtectHome = "yes";
      PrivateTmp = true;
      NoNewPrivileges = true;
    };
  };
}
