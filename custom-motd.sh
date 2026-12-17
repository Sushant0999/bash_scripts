
#!/bin/bash

# ==========================================================
# VIKING SERVER - PROFESSIONAL SYSTEM STATUS
# ==========================================================

[ -n "$PS1" ] || return 0
[ -t 1 ] || return 0

export LC_ALL=C

GREEN='\033[0;32m'
YELLOW='\033[1;33m'
RED='\033[0;31m'
RESET='\033[0m'

# ---------------- SYSTEM ----------------

HOST=$(hostname)
KERNEL=$(uname -r)
ARCH=$(uname -m)
UPTIME=$(uptime -p 2>/dev/null || uptime)
NOW=$(date '+%Y-%m-%d %H:%M:%S')
OS=$(. /etc/os-release 2>/dev/null; echo "${PRETTY_NAME:-Kali Linux}")

CORES=$(grep -c '^processor' /proc/cpuinfo)

CPU_MODEL=$(awk -F': ' '/model name|Hardware/ {print $2; exit}' /proc/cpuinfo)
[ -n "$CPU_MODEL" ] || CPU_MODEL="ARM Processor"

# ---------------- CPU ----------------

read_cpu() {
    awk '/^cpu / {
        total=0
        for(i=2;i<=NF;i++) total+=$i
        print total,$5
    }' /proc/stat
}

A=$(read_cpu)
sleep 0.4
B=$(read_cpu)

set -- $A
T1=$1
I1=$2

set -- $B
T2=$1
I2=$2

DT=$((T2-T1))
DI=$((I2-I1))

CPU=0
[ "$DT" -gt 0 ] && CPU=$((100*(DT-DI)/DT))

# ---------------- MEMORY ----------------

read MEM_TOTAL MEM_USED MEM_AVAILABLE <<EOF
$(awk '
/^MemTotal:/ {t=$2}
/^MemAvailable:/ {a=$2}
END {
    if(!a) a=t
    printf "%d %d %d",t/1024,(t-a)/1024,a/1024
}' /proc/meminfo)
EOF

RAM_PERCENT=$((MEM_USED*100/MEM_TOTAL))

SWAP=$(free -m 2>/dev/null | awk '/^Swap:/ {
    printf "%sMi / %sMi",$3,$2
}')
[ -n "$SWAP" ] || SWAP="Unavailable"

# ---------------- TEMPERATURE ----------------

TEMP="Unavailable"
TEMP_VALUE=""

for FILE in /sys/class/thermal/thermal_zone*/temp; do
    [ -r "$FILE" ] || continue
    VALUE=$(cat "$FILE" 2>/dev/null)

    case "$VALUE" in
        ''|*[!0-9]*) continue ;;
    esac

    TEMP_VALUE=$((VALUE > 1000 ? VALUE/1000 : VALUE))
    TEMP="${TEMP_VALUE} C"
    break
done

# ---------------- STORAGE ----------------

read DISK_TOTAL DISK_FREE DISK_PERCENT <<EOF
$(df -h / | awk 'NR==2 {
    print $2,$4,$5
}')
EOF

DISK_PERCENT=${DISK_PERCENT%%%}
case "$DISK_PERCENT" in
    ''|*[!0-9]*) DISK_PERCENT=0 ;;
esac

# ---------------- NETWORK ----------------

IP=$(hostname -I 2>/dev/null | awk '{print $1}')
[ -n "$IP" ] || IP="Unavailable"

INTERFACES=$(ls /sys/class/net 2>/dev/null |
    grep -v '^lo$' | tr '\n' ' ')
[ -n "$INTERFACES" ] || INTERFACES="Unavailable"

RX=0
TX=0

for IFACE in /sys/class/net/*; do
    [ -d "$IFACE" ] || continue
    NAME=$(basename "$IFACE")
    [ "$NAME" = "lo" ] && continue

    R=$(cat "$IFACE/statistics/rx_bytes" 2>/dev/null || echo 0)
    S=$(cat "$IFACE/statistics/tx_bytes" 2>/dev/null || echo 0)

    RX=$((RX+R))
    TX=$((TX+S))
done

RX=$(awk -v n="$RX" 'BEGIN {printf "%.1f MB",n/1048576}')
TX=$(awk -v n="$TX" 'BEGIN {printf "%.1f MB",n/1048576}')

# ---------------- PORTS ----------------

TCP=0
UDP=0
PORTS=""

if command -v ss >/dev/null 2>&1; then
    TCP=$(ss -lnt 2>/dev/null | tail -n +2 | wc -l)
    UDP=$(ss -lnu 2>/dev/null | tail -n +2 | wc -l)

    PORTS=$(ss -lntup 2>/dev/null | awk '
    NR>1 {
        proto=toupper($1)
        addr=$5
        proc=$NF
        sub(/^.*:/,"",addr)

        state=(proto=="TCP" ? "LISTEN" : "BOUND")

        printf "  %-4s %-7s %-7s %.18s\n",
        proto,addr,state,proc
    }' | head -n 5)
fi

[ -n "$PORTS" ] || PORTS="  Port information unavailable"

# ---------------- SECURITY ----------------

FAILED=0

if [ -r /var/log/auth.log ]; then
    FAILED=$(grep -c "Failed password" /var/log/auth.log 2>/dev/null || true)
fi

case "$FAILED" in
    ''|*[!0-9]*) FAILED=0 ;;
esac

USERS=$(who 2>/dev/null | wc -l)

SSH_SESSIONS=0
if command -v ss >/dev/null 2>&1; then
    SSH_SESSIONS=$(ss -tn state established 2>/dev/null |
        awk 'NR>1' | wc -l)
fi

LAST=$(last -n 2 -F "$USER" 2>/dev/null |
    grep -vE '^(wtmp|$)' | head -n 1)

[ -n "$LAST" ] || LAST="Unavailable"
LAST=$(echo "$LAST" | cut -c1-39)

# ---------------- PROCESSES ----------------

TOP_CPU=$(ps aux --sort=-%cpu 2>/dev/null |
    awk 'NR==2 {print $11}')
TOP_RAM=$(ps aux --sort=-%mem 2>/dev/null |
    awk 'NR==2 {print $11}')

[ -n "$TOP_CPU" ] || TOP_CPU="Unavailable"
[ -n "$TOP_RAM" ] || TOP_RAM="Unavailable"

# ---------------- SERVICES ----------------

check_service() {
    if command -v systemctl >/dev/null 2>&1; then
        systemctl is-active "$1" 2>/dev/null
    elif command -v service >/dev/null 2>&1; then
        service "$1" status >/dev/null 2>&1 && echo active || echo inactive
    else
        echo inactive
    fi
}

SSH=$(check_service ssh)
CRON=$(check_service cron)
NETWORK=$(check_service networking)

# ---------------- DOCKER ----------------

DOCKER="NOT INSTALLED"
DOCKER_COUNT="N/A"

if command -v docker >/dev/null 2>&1; then
    if docker info >/dev/null 2>&1; then
        DOCKER="ACTIVE"
        DOCKER_COUNT=$(docker ps -q 2>/dev/null | wc -l)
    else
        DOCKER="UNAVAILABLE"
    fi
fi

# ---------------- COLORS ----------------

health() {
    VALUE=$1
    WARN=$2
    CRIT=$3

    if [ "$VALUE" -ge "$CRIT" ]; then
        printf "${RED}CRITICAL${RESET}"
    elif [ "$VALUE" -ge "$WARN" ]; then
        printf "${YELLOW}WARNING${RESET}"
    else
        printf "${GREEN}HEALTHY${RESET}"
    fi
}

service_color() {
    if [ "$1" = "active" ]; then
        printf "${GREEN}ACTIVE${RESET}"
    else
        printf "${RED}INACTIVE${RESET}"
    fi
}

# ---------------- DASHBOARD ----------------

echo

echo "╔══════════════════════════════════════════════════════╗"
echo "║             VIKING SERVER - SYSTEM STATUS            ║"
echo "╠══════════════════════════════════════════════════════╣"

echo "║  SYSTEM INFORMATION                                  ║"
printf "║  Hostname       : %-37.37s ║\n" "$HOST"
printf "║  OS             : %-37.37s ║\n" "$OS"
printf "║  Kernel         : %-37.37s ║\n" "$KERNEL"
printf "║  Architecture   : %-37.37s ║\n" "$ARCH"
printf "║  Uptime         : %-37.37s ║\n" "$UPTIME"
printf "║  Server Time    : %-37.37s ║\n" "$NOW"

echo "╠══════════════════════════════════════════════════════╣"
echo "║  HARDWARE STATUS                                     ║"

printf "║  CPU Model      : %-37.37s ║\n" "$CPU_MODEL"
printf "║  CPU Cores      : %-37s ║\n" "$CORES"
printf "║  CPU Usage      : %-37b ║\n" "$(health "$CPU" 70 90) ${CPU}%"
printf "║  CPU Temp       : %-37.37s ║\n" "$TEMP"
printf "║  RAM Usage      : %-37b ║\n" "$(health "$RAM_PERCENT" 75 90) ${MEM_USED}MiB / ${MEM_TOTAL}MiB"
printf "║  RAM Available  : %-37s ║\n" "${MEM_AVAILABLE}MiB"
printf "║  Swap Usage     : %-37.37s ║\n" "$SWAP"

echo "╠══════════════════════════════════════════════════════╣"
echo "║  STORAGE                                             ║"

printf "║  Root Disk      : %-37b ║\n" "$(health "$DISK_PERCENT" 75 90) ${DISK_PERCENT}% Used"
printf "║  Disk Free      : %-37.37s ║\n" "$DISK_FREE"
printf "║  Disk Total     : %-37.37s ║\n" "$DISK_TOTAL"

echo "╠══════════════════════════════════════════════════════╣"
echo "║  NETWORK                                             ║"

printf "║  Private IP     : %-37.37s ║\n" "$IP"
printf "║  Interfaces     : %-37.37s ║\n" "$INTERFACES"
printf "║  RX Traffic     : %-37.37s ║\n" "$RX"
printf "║  TX Traffic     : %-37.37s ║\n" "$TX"

echo "╠══════════════════════════════════════════════════════╣"
echo "║  PORT MONITOR                                        ║"

printf "║  TCP Listening  : %-37s ║\n" "$TCP"
printf "║  UDP Bound      : %-37s ║\n" "$UDP"
printf "║  PROTO PORT STATE PROCESS                             ║"

echo
echo "$PORTS" | while IFS= read -r P; do
    printf "║%-54.54s║\n" "$P"
done

echo "╠══════════════════════════════════════════════════════╣"
echo "║  SECURITY                                            ║"

printf "║  Last Login     : %-37.37s ║\n" "$LAST"
printf "║  Failed Logins  : %-37b ║\n" "$(health "$FAILED" 6 15) $FAILED"
printf "║  Active Users   : %-37s ║\n" "$USERS"
printf "║  SSH Sessions   : %-37s ║\n" "$SSH_SESSIONS"

echo "╠══════════════════════════════════════════════════════╣"
echo "║  SERVICES                                            ║"

printf "║  SSH            : %-37b ║\n" "$(service_color "$SSH")"
printf "║  Cron           : %-37b ║\n" "$(service_color "$CRON")"
printf "║  Networking     : %-37b ║\n" "$(service_color "$NETWORK")"
printf "║  Docker         : %-37.37s ║\n" "$DOCKER"
printf "║  Docker Running : %-37s ║\n" "$DOCKER_COUNT"

echo "╠══════════════════════════════════════════════════════╣"
echo "║  TOP PROCESSES                                       ║"

printf "║  Highest CPU    : %-37.37s ║\n" "$TOP_CPU"
printf "║  Highest RAM    : %-37.37s ║\n" "$TOP_RAM"

echo "╠══════════════════════════════════════════════════════╣"
echo "║              WELCOME BACK, VIKING!                   ║"
echo "║             SERVER MONITORING ACTIVE                ║"
echo "╚══════════════════════════════════════════════════════╝"

echo
