// Avoid the LMDB native cache crash on macOS; keep the Angular persistent cache.
process.env.NG_BUILD_CACHE_STORE ??= 'sqlite';
await import('../node_modules/@angular/cli/bin/ng.js');
