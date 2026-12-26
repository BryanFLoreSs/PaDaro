import {
  ALLOWED_BUCKETS,
  groupCleanupItemsByBucket,
  MAX_CLEANUP_ATTEMPTS,
  normalizeCleanupPath,
} from './storage_cleanup.ts';

function assertEquals<T>(actual: T, expected: T, msg = ''): void {
  const a = JSON.stringify(actual);
  const e = JSON.stringify(expected);
  if (a !== e) {
    throw new Error(`${msg ? msg + ': ' : ''}expected ${e}, got ${a}`);
  }
}

Deno.test('storage cleanup constants define expected buckets and retry limit', () => {
  assertEquals(MAX_CLEANUP_ATTEMPTS, 5);
  assertEquals(ALLOWED_BUCKETS.has('resident-ids'), true);
  assertEquals(ALLOWED_BUCKETS.has('profile-avatars'), true);
  assertEquals(ALLOWED_BUCKETS.has('equipment-photos'), false);
});

Deno.test('normalizeCleanupPath validates buckets, strips leading slashes, and blocks traversal', () => {
  assertEquals(normalizeCleanupPath('resident-ids', 'user-1/id.jpg'), 'user-1/id.jpg');
  assertEquals(normalizeCleanupPath('profile-avatars', '/user-1/avatar.png '), 'user-1/avatar.png');
  assertEquals(normalizeCleanupPath('equipment-photos', '12/photo.jpg'), null);
  assertEquals(normalizeCleanupPath('resident-ids', ''), null);
  assertEquals(normalizeCleanupPath('resident-ids', '../secret.txt'), null);
  assertEquals(normalizeCleanupPath('resident-ids', 'user-1/../other.jpg'), null);
  assertEquals(normalizeCleanupPath('resident-ids', 'user-1//id.jpg'), null);
});

Deno.test('groupCleanupItemsByBucket groups valid items, deduplicates paths, and skips invalid entries', () => {
  const batches = groupCleanupItemsByBucket([
    { cleanup_id: 1, bucket_id: 'resident-ids', object_path: '/u1/id.jpg' },
    { cleanup_id: 2, bucket_id: 'resident-ids', object_path: 'u1/id.jpg' },
    { cleanup_id: 3, bucket_id: 'profile-avatars', object_path: 'u1/avatar.png' },
    { cleanup_id: 4, bucket_id: 'equipment-photos', object_path: '99/photo.jpg' },
    { cleanup_id: 5, bucket_id: 'resident-ids', object_path: '../bad.jpg' },
  ]);

  assertEquals(batches, [
    { bucketId: 'resident-ids', cleanupIds: [1, 2], paths: ['u1/id.jpg'] },
    { bucketId: 'profile-avatars', cleanupIds: [3], paths: ['u1/avatar.png'] },
  ]);
});
