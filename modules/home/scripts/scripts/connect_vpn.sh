#!/usr/bin/env bash
set -euo pipefail

vpn_host="vpn.bernina.com:443"
profile="$HOME/Nextcloud2/desktop.rdp"
rdp=false
webview=true
reset_password=false
transport=auto
renderer=(SDL_RENDER_DRIVER=vulkan,opengl)
diagnostics=()
use_upn=false
if [[ ${0##*/} == work-rdp ]]; then rdp=true; fi

for arg in "$@"; do
  case "$arg" in
    --rdp) rdp=true ;;
    --webview) webview=true ;;
    --browser) webview=false ;;
    --reset-password) reset_password=true ;;
    --direct) transport=direct ;;
    --gateway) transport=auto ;;
    --original) renderer=() ;;
    --measure) diagnostics=(/log-filters:com.freerdp.core.autodetect:TRACE) ;;
    --rpc) transport=rpc ;;
    --upn) use_upn=true ;;
    -h|--help)
      echo "connect-vpn [--rdp] [--browser]    VPN only, or launch Work Desktop"
      echo "work-rdp [--browser] [--reset-password] [--direct | --gateway | --rpc] [--upn] [--original] [--measure]"
      echo "Use --original to restore FreeRDP's default renderer."
      echo "Use --measure to log TCP and RDP round-trip times during startup."
      echo "Use RD Gateway over FortiVPN. Use --direct only when the PC is reachable on port 3389."
      echo "Use --upn for a full email at the gateway or --browser for external SSO."
      echo "Use --reset-password to replace the Windows password in GNOME Keyring."
      exit 0 ;;
    *) echo "Unknown option $arg" >&2; exit 2 ;;
  esac
done

if $rdp; then
  # Scope saved credentials to the account and both endpoints in the Windows profile.
  host="" gateway="" account=""
  while IFS= read -r field; do
    field=${field%$'\r'}
    case "$field" in
      "full address:s:"*) host=${field#*:s:} ;;
      "gatewayhostname:s:"*) gateway=${field#*:s:} ;;
      "username:s:"*) account=${field#*:s:} ;;
    esac
  done < <(iconv -f UTF-16 -t UTF-8 "$profile")
  if [[ ! $host =~ ^[a-zA-Z0-9.-]+$ || ! $gateway =~ ^[a-zA-Z0-9.-]+$ || -z $account ]]; then
    echo "Check the computer, gateway and username in $profile." >&2
    exit 1
  fi
  # Only share the saved Windows password with the company's configured gateway.
  if [[ ${gateway,,} != rdg.bernina.com ]]; then
    echo "The profile's gateway has changed. Check it before using saved credentials." >&2
    exit 1
  fi
  umask 077
  state="${XDG_STATE_HOME:-$HOME/.local/state}/work-rdp"
  mkdir -p "$state"
  log="$state/last.log"
  printf '%(%F %T)T Work Desktop, transport %s, renderer %s\n' -1 "$transport" "${renderer[0]:-auto}" > "$log"
fi

# NixOS installs the privileged wrapper separately from the sudo package.
sudo=/run/wrappers/bin/sudo
vpn=$(readlink -e "$(type -P openfortivpn)")
"$sudo" -v
if [[ ! -c /dev/ppp ]]; then
  "$sudo" /run/current-system/sw/bin/modprobe ppp_async
fi

echo "Sign in with your work account and approve the Microsoft Authenticator request."
vpn_cmd=("$sudo" -n "$vpn" "$vpn_host" --pppd-accept-remote)
if $webview; then
  # The helper logs every SSO redirect to stderr. Keep those URLs private.
  if ! cookie=$(openfortivpn-webview "$vpn_host" 2>/dev/null) ||
     [[ $cookie != SVPNCOOKIE=?* || $cookie == *$'\n'* ]]; then
    echo "No VPN session. Use --browser to sign in with your normal browser." >&2
    exit 1
  fi
  coproc TUNNEL { exec "${vpn_cmd[@]}" --cookie-on-stdin <<<"$cookie"; }
  unset cookie
else
  coproc TUNNEL { exec "${vpn_cmd[@]}" --saml-login; }
fi
vpn_pid=$TUNNEL_PID
exec {vpn_log}<&"${TUNNEL[0]}"

cleanup() {
  if [[ -n ${sample_pid:-} ]]; then kill "$sample_pid" 2>/dev/null || true; fi
  if [[ -n ${rdp_pid:-} && -n ${HYPRLAND_INSTANCE_SIGNATURE:-} ]]; then
    hyprctl eval "if work_rdp and work_rdp.pid == $rdp_pid then work_rdp.stop() end" >/dev/null || true
  fi
  if [[ -n ${direct_profile:-} ]]; then rm -f -- "$direct_profile"; fi
  if [[ -n ${rdp_pid:-} ]]; then kill "$rdp_pid" 2>/dev/null || true; fi
  if ! kill -TERM "$vpn_pid" 2>/dev/null && [[ -d /proc/$vpn_pid ]]; then
    echo "Could not signal the VPN. Press Ctrl+C to disconnect." >&2
  fi
  wait "$vpn_pid" 2>/dev/null || true
}
trap cleanup EXIT
trap 'exit 130' INT
trap 'exit 143' HUP TERM

# Open the browser as the desktop user only once the SAML listener is ready.
wait_for_tunnel() {
  local line opened=false
  while IFS= read -r line; do
    printf '%s\n' "$line"
    case "$line" in
      *"Authenticate at "*)
        if ! $opened; then
          opened=true
          xdg-open "https://$vpn_host/remote/saml/start?redirect=1" </dev/null &
        fi
        ;;
      *"Tunnel is up and running."*) return 0 ;;
    esac
  done
  echo "The VPN stopped before it was ready." >&2
  if ! $webview; then echo "Try again with --webview for embedded sign-in." >&2; fi
  return 1
}

wait_for_tunnel <&"$vpn_log"
cat <&"$vpn_log" &
if ! $rdp; then
  echo "VPN connected. Press Ctrl+C to disconnect."
  wait "$vpn_pid"
  exit 0
fi

echo "VPN connected." >> "$log"
login=$account
gateway_args=()
if [[ $transport == direct ]]; then
  # Preserve monitor and device settings without changing the synced Windows file.
  direct_profile=$(mktemp --suffix=.rdp "${XDG_RUNTIME_DIR:-/tmp}/work-rdp.XXXXXXXX")
  iconv -f UTF-16 -t UTF-8 "$profile" |
    awk 'tolower($0) !~ /^(gateway|promptcredentialonce:|password 51:)/' > "$direct_profile"
  profile=$direct_profile
  echo "Connecting directly to $host over FortiVPN." | tee -a "$log"
else
  # The saved Remmina gateway profile uses the short Windows username.
  if ! $use_upn; then login=${account%@*}; fi
  gateway_args=("/gateway:g:$gateway,type:$transport,timeout:12000")
  echo "Connecting via $gateway ($transport)." | tee -a "$log"
fi

keyring="$HOME/.local/lib/work-rdp/secret-tool"
# Reuse the Windows password saved on the direct connection for both routes.
key=(application work-rdp server "$host" gateway direct user "$account")
password=""
if ! $reset_password; then
  password=$("$keyring" lookup "${key[@]}") || password=""
fi
if [[ -z $password ]]; then
  echo "Enter your Windows work password in the dialog. GNOME Keyring will remember it."
  password=$(zenity --password --title="Windows work password for $account")
  [[ -n $password ]] || exit 1
  if ! printf %s "$password" | "$keyring" store --label="Windows work account ($host)" "${key[@]}"; then
    echo "Keyring unavailable. Using this password for this session only." >&2
  fi
fi
[[ $password != *$'\n'* && $password != *$'\r'* ]] || exit 1
if [[ ! -d /proc/$vpn_pid ]]; then
  echo "The VPN closed before Windows sign-in. Reconnect to try again." | tee -a "$log" >&2
  exit 1
fi

# Keep only client diagnostics. Do not record the VPN sign-in or credentials.
record_diagnostics() {
  awk -v logfile="$log" '
    /com\.freerdp\.core\.autodetect/ {
      if (samples < 120 && match($0, /baseRTT=[0-9]+, bandwidth=[0-9]+, averageRTT=[0-9]+/)) {
        samples++
        print "RDP " substr($0, RSTART, RLENGTH) >> logfile
        fflush(logfile)
      }
      next
    }
    /\[handleEvent\]/ { next }
    /\[client_common_save_session_info\].*Logon Info/ {
      print "Windows sign-in succeeded." >> logfile
      fflush(logfile)
      next
    }
    { print; fflush() }
    /rdg_establish_data_connection.*ERRCONNECT_ACCESS_DENIED/ && !denied++ {
      print "Remote Desktop Gateway denied sign-in. Check your Windows domain and work password."
      print "If the saved password is incorrect, run ~/.local/bin/work-rdp --gateway --reset-password"
      fflush()
    }
    /\[(INFO|WARN|ERROR|FATAL)\]/ && tolower($0) !~ /password|cookie|token|authorization|https?:\/\// {
      print >> logfile
      fflush(logfile)
    }'
}

# Sample only this client's TCP timing during startup. Never log socket addresses.
sample_latency() {
  local i
  for i in {1..8}; do
    sleep 4
    [[ -d /proc/$rdp_pid ]] || return 0
    ss -HOnitp state established '( dport = :443 or dport = :3389 )' 2>/dev/null |
      awk -v pid="$rdp_pid" -v elapsed="$((i * 4))" '
        index($0, "pid=" pid ",") && match($0, /rtt:[0-9.]+\/[0-9.]+/) {
          rtt=substr($0, RSTART+4, RLENGTH-4)
          retries=match($0, /retrans:[0-9]+\/[0-9]+/) ? substr($0,RSTART+8,RLENGTH-8) : "0/0"
          printf "TCP +%ds RTT/variation %s ms, retransmits %s\n", elapsed, rtt, retries
        }' >> "$log" || return 0
  done
}

# Suspend local Alt bindings only while one of this client's windows has focus.
# Keep a compositor-level exit available even when FreeRDP grabs the keyboard.
install_work_bindings() {
  local lua
  lua=$(cat <<'LUA'
if work_rdp then work_rdp.stop() end
local name = "work-rdp"
local session = { pid = pid }
local function focus(w)
  if w and w.pid == session.pid then
    hl.dispatch(hl.dsp.submap(name))
  elseif hl.get_current_submap() == name then
    hl.dispatch(hl.dsp.submap("reset"))
  end
end
hl.define_submap(name, function()
  session.exit = hl.bind("SUPER + Escape", function()
    local w = hl.get_active_window()
    focus(nil)
    if w and w.pid == session.pid then
      hl.exec_cmd("kill -TERM " .. session.pid)
    end
  end, { dont_inhibit = true, description = "Disconnect Work Desktop" })
  session.power = hl.bind("ALT + SHIFT + Escape", hl.dsp.exec_cmd("shutdown-script"),
    { dont_inhibit = true, description = "Local power menu" })
end)
session.listener = hl.on("window.active", focus)
function session.stop()
  session.listener:remove()
  session.exit:remove()
  session.power:remove()
  focus(nil)
  work_rdp = nil
end
work_rdp = session
focus(hl.get_active_window())
LUA
)
  hyprctl eval "local pid = $rdp_pid
$lua"
}

# Explicit /gateway:g with no separate username reuses the Windows credentials.
# /args-from keeps the password off the command line and out of the environment.
echo "Opening Work Desktop. Closing FreeRDP also disconnects this VPN."
echo "Left Ctrl+Left Shift+F12 disconnects. Super+Escape is the Hyprland fallback."
# KDC discovery stalls on this VPN. Limit the workaround to this FreeRDP process.
echo "Starting FreeRDP with Kerberos and U2U disabled." >> "$log"
printf '%s\n' "$profile" "/v:$host" "/u:$login" "/p:$password" \
  '/auth-pkg-list:!kerberos,!u2u' "${gateway_args[@]}" /timeout:10000 \
  "${diagnostics[@]}" \
  /auto-reconnect-max-retries:1 -sdl-connection-dialog /multimon /f -smart-sizing |
  SDL_VIDEO_DISPLAY_PRIORITY=DP-1 env "${renderer[@]}" sdl-freerdp /args-from:stdin > >(record_diagnostics) 2>&1 &
rdp_pid=$!
unset password
if (( ${#diagnostics[@]} )); then
  sample_latency &
  sample_pid=$!
fi
if [[ -n ${HYPRLAND_INSTANCE_SIGNATURE:-} ]]; then
  if ! install_work_bindings >> "$log" 2>&1; then
    echo "Could not set up Hyprland shortcuts. Use Left Ctrl+Left Shift+F12 to disconnect." >&2
  fi
fi
status=0
wait -n "$vpn_pid" "$rdp_pid" || status=$?
echo "Session ended with status $status." >> "$log"
if (( status != 0 )); then
  echo "Connection ended. Diagnostics saved in $log" >&2
fi
exit "$status"
