import React, { useCallback, useEffect, useRef, useState } from 'react';
import {
  buildAccountConfirmConfig,
  buildAccountsCsv,
  canDeleteAccount,
  filterAccounts,
  paginateRows,
  searchAccounts,
} from '../../lib/admin_helpers.js';
import { downloadCsvFile, manila } from '../../lib/formatters.js';
import { reportWebError } from '../../lib/telemetry.js';
import { AnchoredPopover, Badge, PaginationBar, SearchBar } from '../../components/SharedUi.jsx';
import { DeletionRequestsPanel } from './DeletionRequestsPanel.jsx';

const PAGE_SIZE = 25;

function AccountRowActions({
  account,
  busy,
  onInspectId,
  onToggleModerator,
  onToggleStatus,
  onDelete,
}) {
  const [open, setOpen] = useState(false);
  const triggerRef = useRef(null);
  const canDelete = canDeleteAccount(account);

  return (
    <div className="actions">
      {account.id_document_path && (
        <button
          type="button"
          className="quiet compact"
          disabled={busy}
          onClick={() => onInspectId(account)}
        >
          Inspect ID
        </button>
      )}
      <button
        ref={triggerRef}
        type="button"
        className="quiet compact action-menu-trigger"
        disabled={busy}
        aria-label={`More actions for ${account.full_name}`}
        aria-haspopup="menu"
        aria-expanded={open}
        onClick={() => setOpen(current => !current)}
      >
        <svg width="16" height="16" viewBox="0 0 24 24" fill="currentColor" aria-hidden="true">
          <circle cx="5" cy="12" r="2" />
          <circle cx="12" cy="12" r="2" />
          <circle cx="19" cy="12" r="2" />
        </svg>
      </button>
      <AnchoredPopover
        anchorRef={triggerRef}
        open={open}
        onClose={() => setOpen(false)}
        label={`Actions for ${account.full_name}`}
        role="menu"
        maxWidth={196}
      >
        <div
          className="action-menu"
          onKeyDown={event => {
            const items = Array.from(event.currentTarget.querySelectorAll('[role="menuitem"]:not(:disabled)'));
            if (!items.length) return;
            const index = items.indexOf(document.activeElement);
            if (event.key === 'ArrowDown') {
              event.preventDefault();
              items[(index + 1) % items.length].focus();
            } else if (event.key === 'ArrowUp') {
              event.preventDefault();
              items[(index - 1 + items.length) % items.length].focus();
            } else if (event.key === 'Home') {
              event.preventDefault();
              items[0].focus();
            } else if (event.key === 'End') {
              event.preventDefault();
              items[items.length - 1].focus();
            }
          }}
        >
          <button
            type="button"
            role="menuitem"
            className="action-menu-item"
            disabled={busy}
            onClick={() => {
              setOpen(false);
              onToggleModerator(account);
            }}
          >
            {account.account_role === 'web_admin' ? 'Revoke Moderator' : 'Make Moderator'}
          </button>
          {account.account_role === 'resident' && (
            <button
              type="button"
              role="menuitem"
              className="action-menu-item"
              disabled={busy}
              onClick={() => {
                setOpen(false);
                onToggleStatus(account);
              }}
            >
              {account.account_status === 'active' ? 'Deactivate' : 'Activate'}
            </button>
          )}
          {canDelete && (
            <>
              <div className="action-menu-divider" role="separator" />
              <button
                type="button"
                role="menuitem"
                className="action-menu-item danger"
                disabled={busy}
                onClick={() => {
                  setOpen(false);
                  onDelete(account);
                }}
              >
                Delete account
              </button>
            </>
          )}
        </div>
      </AnchoredPopover>
    </div>
  );
}

export function AccountsView({
  client,
  refreshKey,
  busy,
  onRunAction,
  onConfirm,
  onInspectId,
  onNotice,
  onError,
}) {
  const [rows, setRows] = useState([]);
  const [loading, setLoading] = useState(true);
  const [filter, setFilter] = useState('all');
  const [query, setQuery] = useState('');
  const [page, setPage] = useState(0);

  const loadAccounts = useCallback(async () => {
    setLoading(true);
    try {
      const { data, error } = await client.rpc('admin_list_resident_accounts', {
        page_limit: 500,
        page_offset: 0,
      });
      if (error) throw error;
      setRows(data || []);
    } catch (problem) {
      onError?.(problem?.message || 'Could not load user accounts.');
      reportWebError(client, 'web_admin', 'admin_list_resident_accounts', problem);
    } finally {
      setLoading(false);
    }
  }, [client, onError]);

  useEffect(() => {
    loadAccounts();
  }, [loadAccounts, refreshKey]);

  const pendingIdCount = rows.filter(r => r.verification_status === 'pending').length;
  const modCount = rows.filter(r => r.account_role === 'web_admin').length;
  const activeCount = rows.filter(r => r.account_status === 'active').length;
  const inactiveCount = rows.filter(r => r.account_status === 'inactive').length;

  const filtered = searchAccounts(filterAccounts(rows, filter), query);
  const { items, page: currentPage, totalPages, hasNext } = paginateRows(filtered, page, PAGE_SIZE);

  function handleToggleStatus(account) {
    const nextStatus = account.account_status === 'active' ? 'inactive' : 'active';
    const cfg = buildAccountConfirmConfig('toggleStatus', account);
    onConfirm({
      ...cfg,
      onConfirm: () => onRunAction(
        () => client.rpc('set_resident_account_status', {
          target_user_id: account.user_id,
          new_status: nextStatus,
        }),
        `${account.full_name} is now ${nextStatus}.`,
      ),
    });
  }

  function handleToggleModerator(account) {
    const makeMod = account.account_role !== 'web_admin';
    onConfirm({
      title: makeMod ? `Promote ${account.full_name} to Moderator?` : `Revoke Moderator from ${account.full_name}?`,
      message: makeMod
        ? `${account.full_name} will access the Moderator Workspace for listing reviews, farm job moderation, ID verification, and the handover watchlist — with no access to revenue analytics, telemetry, or account controls.`
        : `Remove Moderator access from ${account.full_name}? They will return to a standard user account.`,
      confirmLabel: makeMod ? 'Make Moderator' : 'Revoke Moderator',
      tone: makeMod ? 'primary' : 'danger',
      onConfirm: () => onRunAction(
        () => client.rpc('set_resident_web_admin_role', {
          target_user_id: account.user_id,
          make_web_admin: makeMod,
        }),
        makeMod
          ? `${account.full_name} promoted to Moderator.`
          : `${account.full_name}'s Moderator access revoked.`,
      ),
    });
  }

  function handleDelete(account) {
    onConfirm({
      title: `Permanently delete ${account.full_name}?`,
      message: 'This removes the user account and login credentials. Only unused accounts with zero listings, requests, or reviews can be deleted.',
      confirmLabel: 'Delete account',
      tone: 'danger',
      onConfirm: () => onRunAction(
        () => client.rpc('admin_delete_resident_account', { target_user_id: account.user_id }),
        `${account.full_name} deleted.`,
      ),
    });
  }

  return (
    <section aria-label="Accounts and Team Governance">
      <div className="section-head">
        <div>
          <h2>Accounts & Team</h2>
          <p className="muted">Manage user accounts, ID verifications, and Moderator roles.</p>
        </div>
        {filtered.length > 0 && (
          <button
            type="button"
            className="quiet compact"
            disabled={busy || loading}
            onClick={() => {
              downloadCsvFile('padaro-accounts', buildAccountsCsv(filtered));
              onNotice?.(`Exported ${filtered.length} accounts to CSV.`);
            }}
          >
            Export CSV
          </button>
        )}
      </div>

      <DeletionRequestsPanel
        client={client}
        refreshKey={refreshKey}
        busy={busy}
        onRunAction={onRunAction}
        onConfirm={onConfirm}
        onError={onError}
      />

      <div className="row">
        <div className="segmented" role="group" aria-label="Filter accounts">
          <button aria-pressed={filter === 'all'} onClick={() => { setFilter('all'); setPage(0); }}>All ({rows.length})</button>
          <button aria-pressed={filter === 'pending_id'} onClick={() => { setFilter('pending_id'); setPage(0); }}>ID Pending ({pendingIdCount})</button>
          <button aria-pressed={filter === 'web_admin'} onClick={() => { setFilter('web_admin'); setPage(0); }}>Moderators ({modCount})</button>
          <button aria-pressed={filter === 'active'} onClick={() => { setFilter('active'); setPage(0); }}>Active ({activeCount})</button>
          <button aria-pressed={filter === 'inactive'} onClick={() => { setFilter('inactive'); setPage(0); }}>Inactive ({inactiveCount})</button>
        </div>
      </div>

      <SearchBar
        label="Search accounts"
        placeholder="Search name, email, #ID, role, or ID status…"
        value={query}
        onChange={next => { setQuery(next); setPage(0); }}
        resultCount={filtered.length}
        totalCount={rows.length}
      />

      {loading && rows.length === 0 ? (
        <div className="empty-card"><span className="spinner" aria-hidden="true" /> Loading accounts…</div>
      ) : items.length === 0 ? (
        <div className="empty-card"><p className="muted">No matching accounts.</p></div>
      ) : (
        <div className="table-wrap">
          <table>
            <thead>
              <tr>
                <th>User</th>
                <th>Role & Status</th>
                <th>ID</th>
                <th>Activity</th>
                <th className="col-actions">Actions</th>
              </tr>
            </thead>
            <tbody>
              {items.map(account => {
                const vStatus = account.verification_status || 'verified';
                const vBadge = vStatus === 'verified' ? 'verified' : vStatus === 'rejected' ? 'rejected_id' : 'pending_id';
                return (
                  <tr key={account.user_id}>
                    <td>
                      <div className="cell-title">
                        <strong>{account.full_name}</strong>
                        <span className="muted">#{account.user_id}</span>
                      </div>
                      <div className="muted">{account.email}</div>
                      <div className="muted">Joined {manila(account.registered_at)}</div>
                    </td>
                    <td>
                      <div className="badge-stack">
                        <Badge value={account.account_role} />
                        <Badge value={account.account_status} />
                      </div>
                    </td>
                    <td>
                      <Badge value={vBadge} />
                      {account.verification_notes && (
                        <p className="muted review-note">{account.verification_notes}</p>
                      )}
                    </td>
                    <td className="muted">
                      {account.listing_count || 0} listings · {account.request_count || 0} requests
                    </td>
                    <td className="col-actions">
                      <AccountRowActions
                        account={account}
                        busy={busy}
                        onInspectId={onInspectId}
                        onToggleModerator={handleToggleModerator}
                        onToggleStatus={handleToggleStatus}
                        onDelete={handleDelete}
                      />
                    </td>
                  </tr>
                );
              })}
            </tbody>
          </table>
        </div>
      )}

      <PaginationBar
        page={currentPage}
        totalPages={totalPages}
        hasNext={hasNext}
        totalItems={filtered.length}
        busy={busy}
        onPageChange={setPage}
      />
    </section>
  );
}
