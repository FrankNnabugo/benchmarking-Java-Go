# Go (Gin) vs Spring Boot benchmark

Same API in both apps:
- `GET /health` -> `{"status":"ok"}`
- `POST /echo` with `{"name":"x","values":[...]}` -> uppercased name, count, sum, average

## Requirements
docker, k6, jq, curl, awk (Linux/macOS). `java-native` also needs Maven + JDK 21 on the host (it builds with Spring Boot buildpacks, which is slow and needs several GB of RAM).

## Run
```bash
./run.sh                       # go, java-default, java-tuned
./run.sh go java-native        # pick variants
CPUS=1 MEM=512m VUS=32 DURATION=60s ./run.sh
```
Results append to `results/summary.csv`. Delete it to start fresh.

## What is measured
| Column | Meaning |
|---|---|
| startup_ms | container start until `/health` returns 200 |
| idle_mb | memory 10 s after ready, no traffic |
| peak_mb | max memory sampled each second during warm-up + load |
| rps, p50/p95/p99 | measure phase only (warm-up excluded) |

## Fairness notes
- Identical CPU/memory limits per container; run one variant at a time.
- k6 runs on the same machine and competes for CPU. A second machine gives cleaner numbers.
- Repeat each variant 3+ times and report the median.
- Tuned-JVM flags are at the top of `run.sh`; document whatever you use.
- Record Go, JDK, Gin, and Spring Boot versions in your write-up.
- Nothing here has been run yet. Check the first run for build errors before trusting numbers.
