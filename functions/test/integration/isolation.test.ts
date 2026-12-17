/**
 * Test ortamı izolasyonu (2026-11-27 olayından sonra) — YALNIZCA izole emulator (scripts/test-functions-isolated.sh).
 * Storage emulator'ı dosya içeriklerini `<TEMP>/firebase/storage/blobs` altında tutar ve kapanışta bu klasörü siler.
 * İzole çalıştırıcı emulator'ları ayrı bir TEMP ile başlatır; bu test izole dosyaların YALNIZCA o klasöre yazıldığını,
 * canlı TEMP'e hiçbir şey yazılmadığını doğrular. (Canlı klasörün çalıştırma öncesi/sonrası değişmediği çalıştırıcıda
 * ayrıca denetlenir.)
 */
import { describe, test } from 'node:test';
import assert from 'node:assert/strict';
import { existsSync, readdirSync, readFileSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join, resolve } from 'node:path';
import { getStorage } from 'firebase-admin/storage';
import { PROJECT_ID } from './helpers';

const norm = (p: string) => resolve(p).toLowerCase();

describe('Test ortamı izolasyonu', () => {
  test('ayrı proje + ayrı TEMP; Storage içerikleri yalnızca izole klasöre yazılır', async () => {
    assert.notEqual(PROJECT_ID, 'demo-eko-okur', 'canlı proje kimliği kullanılmamalı');
    const live = process.env.EKO_LIVE_TEMP;
    assert.ok(live, 'çalıştırıcı canlı TEMP yolunu EKO_LIVE_TEMP ile vermeli');
    assert.notEqual(norm(tmpdir()), norm(live!), 'izole TEMP canlı TEMP ile aynı olmamalı');
    assert.ok(norm(tmpdir()).startsWith(norm(live!)) && /eko-okur-itest-/.test(tmpdir()), 'izole TEMP çalıştırıcının klasöründe');
    const port = (process.env.FIREBASE_STORAGE_EMULATOR_HOST ?? process.env.STORAGE_EMULATOR_HOST ?? '').split(':')[1];
    assert.notEqual(port, '9199', 'canlı Storage portu kullanılmamalı');

    const marker = `isolation-${Date.now()}-${Math.random().toString(36).slice(2)}`;
    const path = `isolationCheck/${marker}.txt`;
    const file = getStorage().bucket(`${PROJECT_ID}.appspot.com`).file(path);
    await file.save(Buffer.from(marker), { contentType: 'text/plain', resumable: false });
    const contains = (dir: string) =>
      existsSync(dir) && readdirSync(dir).some((f) => readFileSync(join(dir, f)).toString('utf8') === marker);
    assert.ok(contains(join(tmpdir(), 'firebase', 'storage', 'blobs')), 'içerik izole TEMP altındaki blobs klasöründe');
    assert.ok(!contains(join(live!, 'firebase', 'storage', 'blobs')), 'canlı TEMP altına HİÇBİR şey yazılmamalı');
    await file.delete();
  });
});
