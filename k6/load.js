import http from 'k6/http';
import { check } from 'k6';

const BASE = __ENV.BASE_URL || 'http://localhost:8080';
const VUS = parseInt(__ENV.VUS || '32');
const WARMUP = __ENV.WARMUP || '20s';
const DURATION = __ENV.DURATION || '60s';

export const options = {
  scenarios: {
    warmup: {
      executor: 'constant-vus', vus: VUS, duration: WARMUP,
      tags: { phase: 'warmup' },
    },
    measure: {
      executor: 'constant-vus', vus: VUS, duration: DURATION,
      startTime: WARMUP, tags: { phase: 'measure' },
    },
  },
  // Thresholds exist only so k6 exports measure-phase sub-metrics.
  thresholds: {
    'http_req_duration{phase:measure}': ['max>=0'],
    'http_reqs{phase:measure}': ['count>=0'],
    'http_req_failed{phase:measure}': ['rate>=0'],
  },
};

const payload = JSON.stringify({
  name: 'benchmark',
  values: Array.from({ length: 50 }, (_, i) => i * 1.5),
});
const params = { headers: { 'Content-Type': 'application/json' } };

export default function () {
  const r = http.post(`${BASE}/echo`, payload, params);
  check(r, { 'status 200': (x) => x.status === 200 });
}
