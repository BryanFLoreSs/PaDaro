// Removes queued resident-ids and profile-avatars objects after an administrator
// approves an account deletion or deactivation request.
//
// Secrets required:
//   SUPABASE_URL, SUPABASE_ANON_KEY, SUPABASE_SERVICE_ROLE_KEY

import { createClient } from 'https://esm.sh/@supabase/supabase-js@2';
import {
  groupCleanupItemsByBucket,
  MAX_CLEANUP_ATTEMPTS,
  type StorageCleanupItem,
} from '../_shared/storage_cleanup.ts';

const CORS_HEADERS = {
  'Access-Control-Allow-Origin': '*',
  'Access-Control-Allow-Headers': 'authorization, x-client-info, apikey, content-type',
  'Access-Control-Allow-Methods': 'POST, OPTIONS',
  'Content-Type': 'application/json',
};

function jsonResponse(body: Record<string, unknown>, status = 200): Response {
  return new Response(JSON.stringify(body), { status, headers: CORS_HEADERS });
}

Deno.serve(async (req: Request) => {
  if (req.method === 'OPTIONS') {
    return new Response('ok', { headers: CORS_HEADERS });
  }
  if (req.method !== 'POST') {
    return jsonResponse({ error: 'Method not allowed' }, 405);
  }

  const supabaseUrl = Deno.env.get('SUPABASE_URL');
  const anonKey = Deno.env.get('SUPABASE_ANON_KEY');
  const serviceKey = Deno.env.get('SUPABASE_SERVICE_ROLE_KEY');
  if (!supabaseUrl || !serviceKey) {
    return jsonResponse({ error: 'Storage cleanup is not configured' }, 500);
  }

  const authHeader = req.headers.get('Authorization') || '';
  const bearerToken = authHeader.startsWith('Bearer ') ? authHeader.slice(7).trim() : '';
  if (!bearerToken) {
    return jsonResponse({ error: 'Unauthorized' }, 401);
  }

  const admin = createClient(supabaseUrl, serviceKey);

  // Authorize either service_role (scheduled sweep) or an active System Administrator.
  if (bearerToken !== serviceKey) {
    if (!anonKey) {
      return jsonResponse({ error: 'Unauthorized' }, 401);
    }
    const callerClient = createClient(supabaseUrl, anonKey, {
      global: { headers: { Authorization: authHeader } },
    });
    const { data: userData, error: userErr } = await callerClient.auth.getUser();
    if (userErr || !userData?.user) {
      return jsonResponse({ error: 'Unauthorized' }, 401);
    }
    const { data: staffRow, error: staffErr } = await admin
      .from('user_accounts')
      .select('account_role, account_status')
      .eq('auth_user_id', userData.user.id)
      .maybeSingle();

    if (staffErr || !staffRow || staffRow.account_role !== 'administrator' || staffRow.account_status !== 'active') {
      return jsonResponse({ error: 'Administrator access required' }, 403);
    }
  }

  let requestIdFilter: number | null = null;
  try {
    const raw = await req.text();
    if (raw.trim()) {
      const parsed = JSON.parse(raw);
      const parsedId = Number(parsed?.request_id);
      if (Number.isInteger(parsedId) && parsedId > 0) {
        requestIdFilter = parsedId;
      }
    }
  } catch {
    return jsonResponse({ error: 'Invalid JSON body' }, 400);
  }

  let query = admin
    .from('storage_cleanup_queue')
    .select('cleanup_id, bucket_id, object_path, attempts')
    .eq('status', 'pending')
    .lt('attempts', MAX_CLEANUP_ATTEMPTS)
    .order('created_at', { ascending: true })
    .limit(50);

  if (requestIdFilter !== null) {
    query = query.eq('request_id', requestIdFilter);
  }

  const { data: rows, error: fetchErr } = await query;
  if (fetchErr) {
    return jsonResponse({ error: fetchErr.message }, 500);
  }

  const pendingRows = (rows || []) as (StorageCleanupItem & { attempts: number })[];
  if (pendingRows.length === 0) {
    return jsonResponse({ ok: true, processed: 0, deleted: 0, failed: 0 });
  }

  const batches = groupCleanupItemsByBucket(pendingRows);
  const attemptsById = new Map(pendingRows.map((r) => [r.cleanup_id, r.attempts || 0]));
  let deleted = 0;
  let failed = 0;

  for (const batch of batches) {
    const { error: removeErr } = await admin.storage.from(batch.bucketId).remove(batch.paths);
    if (!removeErr) {
      const { error: updateErr } = await admin
        .from('storage_cleanup_queue')
        .update({
          status: 'deleted',
          last_error: null,
          processed_at: new Date().toISOString(),
        })
        .in('cleanup_id', batch.cleanupIds);

      if (updateErr) {
        failed += batch.cleanupIds.length;
      } else {
        deleted += batch.cleanupIds.length;
      }
    } else {
      const message = String(removeErr.message || 'Storage remove failed').slice(0, 500);
      for (const cleanupId of batch.cleanupIds) {
        const nextAttempts = (attemptsById.get(cleanupId) ?? 0) + 1;
        await admin
          .from('storage_cleanup_queue')
          .update({
            attempts: nextAttempts,
            status: nextAttempts >= MAX_CLEANUP_ATTEMPTS ? 'failed' : 'pending',
            last_error: message,
          })
          .eq('cleanup_id', cleanupId);
      }
      failed += batch.cleanupIds.length;
    }
  }

  return jsonResponse({
    ok: true,
    processed: pendingRows.length,
    deleted,
    failed,
  });
});
