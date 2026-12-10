import http from 'k6/http'
import { check } from 'k6'

// Medición de carga ligera/Fase 3: SPA servida por Nginx + health del backend vía proxy HTTPS.
// Ejecutar (sin instalar k6 en el host):
//   docker run --rm -v "${PWD}/scripts:/scripts" grafana/k6 run /scripts/stress-health.js
const BASE = __ENV.TARGET_BASE_URL || 'https://host.docker.internal:6050'

export const options = {
  insecureSkipTLSVerify: true,
  scenarios: {
    health_and_home: {
      executor: 'constant-vus',
      vus: 20,
      duration: '30s',
    },
  },
  thresholds: {
    http_req_failed: ['rate<0.01'],
    checks: ['rate>0.99'],
  },
}

export default function () {
  const health = http.get(`${BASE}/api/health`, { tags: { name: 'health' } })
  check(health, { 'health 200': (r) => r.status === 200 })

  const home = http.get(`${BASE}/`, { tags: { name: 'home' } })
  check(home, { 'home 200': (r) => r.status === 200 })
}
