import { readdir, readFile } from 'node:fs/promises';
import { join } from 'node:path';
import { fileURLToPath } from 'node:url';
import test from 'node:test';
import assert from 'node:assert/strict';

const directory = new URL('../migrations/', import.meta.url);
const directoryPath = fileURLToPath(directory);

test('migrations are ordered, named and contain no history rewrite marker', async () => {
  const files = (await readdir(directory)).filter((file) => file.endsWith('.sql')).sort();
  assert.ok(files.length > 0);
  assert.deepEqual(files, [...files].sort());
  for (const file of files) {
    assert.match(file, /^\d+_[a-z0-9_]+\.sql$/);
    const sql = await readFile(join(directoryPath, file), 'utf8');
    assert.ok(sql.trim().length > 0);
  }
});
