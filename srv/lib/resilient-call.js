const cache = new Map();

async function withRetry(fn, { retries = 3, baseDelay = 200 } = {}) {
  for (let attempt = 0; attempt <= retries; attempt++) {
    try {
      return await fn();
    } catch (err) {
      if (attempt === retries) throw err;
      await new Promise((r) => setTimeout(r, baseDelay * 2 ** attempt)); // backoff exponencial
    }
  }
}

// cache + retry + fallback combinados: usado pra chamadas de serviço externo instáveis
async function cachedWithRetry(key, fn, { fallback, ttlMs = 60_000 } = {}) {
  const cached = cache.get(key);
  if (cached && cached.expiresAt > Date.now()) return cached.value;

  try {
    const value = await withRetry(fn);
    cache.set(key, { value, expiresAt: Date.now() + ttlMs });
    return value;
  } catch (err) {
    if (fallback !== undefined) return fallback;
    throw err;
  }
}

module.exports = { withRetry, cachedWithRetry };
