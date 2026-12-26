export const MAX_CLEANUP_ATTEMPTS = 5;

export const ALLOWED_BUCKETS = new Set(['resident-ids', 'profile-avatars']);

export interface StorageCleanupItem {
  cleanup_id: number;
  bucket_id: string;
  object_path: string;
}

export interface BucketCleanupBatch {
  bucketId: string;
  cleanupIds: number[];
  paths: string[];
}

export function normalizeCleanupPath(bucketId: string, rawPath: string): string | null {
  if (!ALLOWED_BUCKETS.has(bucketId)) return null;
  const trimmed = rawPath.trim().replace(/^\/+/, '');
  if (!trimmed) return null;
  const segments = trimmed.split('/');
  if (segments.some((s) => s === '..' || s === '.' || s.length === 0)) {
    return null;
  }
  return trimmed;
}

export function groupCleanupItemsByBucket(items: StorageCleanupItem[]): BucketCleanupBatch[] {
  const byBucket = new Map<string, { cleanupIds: number[]; paths: Set<string> }>();

  for (const item of items) {
    const normalized = normalizeCleanupPath(item.bucket_id, item.object_path);
    if (!normalized) continue;

    let entry = byBucket.get(item.bucket_id);
    if (!entry) {
      entry = { cleanupIds: [], paths: new Set() };
      byBucket.set(item.bucket_id, entry);
    }
    entry.cleanupIds.push(item.cleanup_id);
    entry.paths.add(normalized);
  }

  return Array.from(byBucket.entries()).map(([bucketId, entry]) => ({
    bucketId,
    cleanupIds: entry.cleanupIds,
    paths: Array.from(entry.paths),
  }));
}
