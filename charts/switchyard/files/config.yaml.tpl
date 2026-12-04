listen: ":8080"
providers:
  - {name: primary, type: mock, latency: 40ms}
  - {name: backup, type: mock, latency: 120ms}
  - {name: broken, type: mock, fail_status: 503}
routes:
  smart: __ROUTE__
keys:
  - {name: demo, key: ${SWITCHYARD_DEMO_KEY}, rpm: 6000}
pricing:
  model-a: {input: 3, output: 15}
  model-b: {input: 1, output: 5}
retry: {max_attempts: 1, base_backoff: 50ms, max_backoff: 200ms}
cache: {max_entries: 10000, ttl: __CACHE_TTL__}
