#!/usr/bin/env bash
# Usage: ./run.sh [variant ...]   variants: go java-default java-tuned java-native
# Env:   CPUS=1 MEM=512m VUS=32 WARMUP=20s DURATION=60s
# Needs: docker, k6, jq, curl, awk
set -euo pipefail
cd "$(dirname "$0")"

CPUS="${CPUS:-1}"; MEM="${MEM:-512m}"
VUS="${VUS:-32}"; WARMUP="${WARMUP:-20s}"; DURATION="${DURATION:-60s}"
PORT=8080
TUNED_OPTS="-XX:+UseSerialGC -Xms64m -Xmx128m -XX:MaxMetaspaceSize=96m -Xss512k -XX:ReservedCodeCacheSize=48m"
VARIANTS=("$@"); [ ${#VARIANTS[@]} -eq 0 ] && VARIANTS=(go java-default java-tuned)
mkdir -p results
OUT=results/summary.csv
[ -f "$OUT" ] || echo "variant,startup_ms,idle_mb,peak_mb,rps,p50_ms,p95_ms,p99_ms,error_rate,cpus,mem_limit" > "$OUT"

mem_mb() { # container memory in MB from docker stats
  docker stats --no-stream --format '{{.MemUsage}}' "$1" | awk '{
    s=$1; u=s; gsub(/[0-9.]/,"",u); gsub(/[A-Za-z]/,"",s); v=s+0
    if(u=="KiB")v/=1024; else if(u=="GiB")v*=1024; else if(u=="B")v/=1048576
    printf "%.1f", v }'
}

build() {
  case "$1" in
    go) docker build -q -t bench-go ./go-app >/dev/null ;;
    java-default|java-tuned)
      docker image inspect bench-spring >/dev/null 2>&1 || docker build -q -t bench-spring ./spring-app >/dev/null ;;
    java-native)
      docker image inspect bench-spring-native >/dev/null 2>&1 || \
      (cd spring-app && mvn -q -B -Pnative spring-boot:build-image -DskipTests \
         -Dspring-boot.build-image.imageName=bench-spring-native) ;;
  esac
}

for v in "${VARIANTS[@]}"; do
  echo "=== $v ==="
  build "$v"
  NAME="bench-$v"; docker rm -f "$NAME" >/dev/null 2>&1 || true

  case "$v" in
    go)           IMG=bench-go;            ENVARGS=() ;;
    java-default) IMG=bench-spring;        ENVARGS=() ;;
    java-tuned)   IMG=bench-spring;        ENVARGS=(-e "JAVA_OPTS=$TUNED_OPTS") ;;
    java-native)  IMG=bench-spring-native; ENVARGS=() ;;
  esac

  START=$(date +%s%N)
  docker run -d --name "$NAME" --cpus "$CPUS" --memory "$MEM" -p $PORT:8080 "${ENVARGS[@]+"${ENVARGS[@]}"}" "$IMG" >/dev/null
  until curl -fs "http://localhost:$PORT/health" >/dev/null 2>&1; do sleep 0.02; done
  STARTUP_MS=$(( ($(date +%s%N) - START) / 1000000 ))

  sleep 10
  IDLE=$(mem_mb "$NAME")

  PEAKFILE=$(mktemp); echo 0 > "$PEAKFILE"
  ( while true; do
      m=$(mem_mb "$NAME" 2>/dev/null || echo 0)
      awk -v m="$m" -v p="$(cat "$PEAKFILE")" 'BEGIN{ print (m>p)?m:p }' > "$PEAKFILE.t" && mv "$PEAKFILE.t" "$PEAKFILE"
      sleep 1
    done ) & SAMPLER=$!

  JSON="results/$v.json"
  VUS=$VUS WARMUP=$WARMUP DURATION=$DURATION BASE_URL="http://localhost:$PORT" \
    k6 run --quiet --summary-trend-stats="avg,med,p(95),p(99)" --summary-export "$JSON" k6/load.js || true

  kill $SAMPLER 2>/dev/null || true; wait $SAMPLER 2>/dev/null || true
  PEAK=$(cat "$PEAKFILE"); rm -f "$PEAKFILE"

  RPS=$(jq '.metrics["http_reqs{phase:measure}"].rate' "$JSON")
  P50=$(jq '.metrics["http_req_duration{phase:measure}"].med' "$JSON")
  P95=$(jq '.metrics["http_req_duration{phase:measure}"]["p(95)"]' "$JSON")
  P99=$(jq '.metrics["http_req_duration{phase:measure}"]["p(99)"]' "$JSON")
  ERR=$(jq '.metrics["http_req_failed{phase:measure}"].value // 0' "$JSON")

  echo "$v,$STARTUP_MS,$IDLE,$PEAK,$RPS,$P50,$P95,$P99,$ERR,$CPUS,$MEM" >> "$OUT"
  docker rm -f "$NAME" >/dev/null
done

echo; column -s, -t "$OUT"
