import { createHash } from 'node:crypto';
import { readdir, readFile } from 'node:fs/promises';
import { join } from 'node:path';
import { fileURLToPath } from 'node:url';
import pg from 'pg';

const { Client } = pg;
const migrationsDir = new URL('./migrations/', import.meta.url);
const migrationsPath = fileURLToPath(migrationsDir);
const client = new Client();

try {
  await client.connect();
  await client.query('SELECT pg_advisory_lock(92837465)');
  await client.query(`CREATE TABLE IF NOT EXISTS schema_migrations (
    version TEXT PRIMARY KEY,
    checksum TEXT NOT NULL,
    applied_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
  )`);

  const files = (await readdir(migrationsDir)).filter((file) => /^\d+_.+\.sql$/.test(file)).sort();
  const applied = new Map((await client.query('SELECT version, checksum FROM schema_migrations ORDER BY version')).rows.map((row) => [row.version, row.checksum]));
  for (const file of files) {
    const sql = await readFile(join(migrationsPath, file), 'utf8');
    const checksum = createHash('sha256').update(sql).digest('hex');
    if (applied.has(file)) {
      if (applied.get(file) !== checksum) throw new Error(`Migration historique modifiée: ${file}`);
      continue;
    }
    await client.query('BEGIN');
    try {
      await client.query(sql);
      await client.query('INSERT INTO schema_migrations (version, checksum) VALUES ($1, $2)', [file, checksum]);
      await client.query('COMMIT');
      console.log(`Migration appliquée: ${file}`);
    } catch (error) {
      await client.query('ROLLBACK');
      throw error;
    }
  }
} finally {
  await client.query('SELECT pg_advisory_unlock(92837465)').catch(() => undefined);
  await client.end().catch(() => undefined);
}
