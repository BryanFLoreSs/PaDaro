import React, { useCallback, useEffect, useState } from 'react';
import { NOTIFICATION_CATEGORY_META, NOTIFICATION_TEMPLATES, sendNotificationEmail } from '../../lib/notifications.js';
import { manila } from '../../lib/formatters.js';
import { reportWebError } from '../../lib/telemetry.js';

const AUDIENCES = [
  { id: 'all_residents', label: 'All Active Users' },
  { id: 'overdue_borrowers', label: 'Overdue Renters' },
  { id: 'moderators', label: 'All Moderators' },
  { id: 'user', label: 'Specific User' },
];

const AUDIENCE_LABELS = Object.fromEntries(AUDIENCES.map(opt => [opt.id, opt.label]));

const EMAIL_STATUS_LABELS = {
  sent: 'Sent',
  failed: 'Failed',
  skipped: 'Skipped',
  in_app_only: 'In-app only',
};

const CATEGORIES = [
  { id: 'announcement', label: 'Announcement' },
  { id: 'promotion', label: 'Promotion' },
  { id: 'booking_request', label: 'Booking Update' },
  { id: 'schedule', label: 'Schedule Arrangement' },
  { id: 'message', label: 'Message' },
  { id: 'overdue_alert', label: 'Overdue Reminder' },
  { id: 'id_verification', label: 'ID Verification' },
  { id: 'listing_review', label: 'Listing Review' },
  { id: 'payment', label: 'Payment Update' },
  { id: 'system', label: 'System Update' },
];

export function NotificationsView({ client, refreshKey, onConfirm, onNotice, onError }) {
  const [audience, setAudience] = useState('all_residents');
  const [recipientUserId, setRecipientUserId] = useState('');
  const [category, setCategory] = useState('announcement');
  const [title, setTitle] = useState('');
  const [body, setBody] = useState('');
  const [sendEmail, setSendEmail] = useState(true);
  const [sending, setSending] = useState(false);
  const [residents, setResidents] = useState([]);
  const [history, setHistory] = useState([]);
  const [loading, setLoading] = useState(true);

  const loadData = useCallback(async () => {
    setLoading(true);
    try {
      const [accountsRes, historyRes] = await Promise.all([
        client.rpc('admin_list_resident_accounts', { page_limit: 500, page_offset: 0 }),
        client.rpc('admin_list_sent_notifications', { limit_count: 100 }),
      ]);
      if (accountsRes.error) throw accountsRes.error;
      setResidents(accountsRes.data || []);
      if (!historyRes.error) {
        setHistory(historyRes.data || []);
      }
    } catch (problem) {
      onError?.(problem?.message || 'Could not load notifications console.');
      reportWebError(client, 'web_admin', 'admin_notifications_load', problem);
    } finally {
      setLoading(false);
    }
  }, [client, onError]);

  useEffect(() => {
    loadData();
  }, [loadData, refreshKey]);

  function applyTemplate(tpl) {
    setAudience(tpl.audience);
    setCategory(tpl.category);
    setTitle(tpl.title);
    setBody(tpl.body);
  }

  async function dispatchNotification(cleanTitle, cleanBody) {
    setSending(true);
    try {
      const result = await sendNotificationEmail(client, {
        audience,
        recipient_user_id: audience === 'user' ? Number(recipientUserId) : undefined,
        category,
        title: cleanTitle,
        body: cleanBody,
        send_email: sendEmail,
      });
      const emailSummary = sendEmail
        ? ` · ${result.emails_sent || 0} email(s) sent`
        : ' · In-app only';
      onNotice?.(
        `Notification dispatched to ${result.recipient_count || 0} recipient(s)${emailSummary}.`,
      );
      setTitle('');
      setBody('');
      loadData();
    } catch (problem) {
      onError?.(problem?.message || 'Could not send notification.');
      reportWebError(client, 'web_admin', 'send_notification_email', problem);
    } finally {
      setSending(false);
    }
  }

  async function handleSubmit(event) {
    event.preventDefault();
    const cleanTitle = title.trim();
    const cleanBody = body.trim();
    if (!cleanTitle || !cleanBody) {
      onError?.('Enter both a subject/title and message body.');
      return;
    }
    if (audience === 'user' && !recipientUserId) {
      onError?.('Select a user to notify.');
      return;
    }

    const isBroadcast = audience !== 'user';
    if (isBroadcast && onConfirm) {
      const audienceLabel =
        audience === 'all_residents'
          ? 'all active residents'
          : audience === 'overdue_borrowers'
            ? 'overdue borrowers'
            : 'moderators';
      onConfirm({
        title: `Send notification to ${audienceLabel}?`,
        body: sendEmail
          ? `This will immediately send "${cleanTitle}" in-app and via branded email to ${audienceLabel}.`
          : `This will immediately send "${cleanTitle}" as an in-app notification to ${audienceLabel}.`,
        confirmLabel: sendEmail ? 'Send Notification & Email' : 'Send Notification',
        onConfirm: () => dispatchNotification(cleanTitle, cleanBody),
      });
      return;
    }

    await dispatchNotification(cleanTitle, cleanBody);
  }

  const emailBadgeTone = status =>
    status === 'sent'
      ? 'good'
      : status === 'failed'
        ? 'danger'
        : status === 'skipped'
          ? 'attention'
          : 'muted';

  return (
    <section aria-label="Notifications and Email" className="analytics-stack">
      <div className="section-head">
        <div>
          <h2>Notifications &amp; Email</h2>
          <p className="muted">Send in-app alerts and branded emails for important PaDaro updates.</p>
        </div>
      </div>

      <div className="analytics-grid">
        <article className="chart-card span-2">
          <div className="chart-head">
            <div>
              <h3>Compose Update</h3>
              <p className="muted">Pick a smart preset or write a custom message.</p>
            </div>
            <div className="preset-row" role="group" aria-label="Quick message templates">
              {NOTIFICATION_TEMPLATES.map(tpl => (
                <button
                  key={tpl.id}
                  type="button"
                  className="quiet compact"
                  disabled={sending}
                  onClick={() => applyTemplate(tpl)}
                >
                  {tpl.label}
                </button>
              ))}
            </div>
          </div>

          <form className="composer-form" onSubmit={handleSubmit}>
            <div className="composer-row">
              <label className="form-field">
                Audience
                <select
                  value={audience}
                  onChange={e => setAudience(e.target.value)}
                  disabled={sending}
                >
                  {AUDIENCES.map(opt => (
                    <option key={opt.id} value={opt.id}>{opt.label}</option>
                  ))}
                </select>
              </label>

              <label className="form-field">
                Category
                <select
                  value={category}
                  onChange={e => setCategory(e.target.value)}
                  disabled={sending}
                >
                  {CATEGORIES.map(opt => (
                    <option key={opt.id} value={opt.id}>{opt.label}</option>
                  ))}
                </select>
              </label>

              {audience === 'user' && (
                <label className="form-field">
                  User
                  <select
                    value={recipientUserId}
                    onChange={e => setRecipientUserId(e.target.value)}
                    disabled={sending}
                  >
                    <option value="">Select user…</option>
                    {residents.map(r => (
                      <option key={r.user_id} value={r.user_id}>
                        {r.full_name} ({r.email || `#${r.user_id}`})
                      </option>
                    ))}
                  </select>
                </label>
              )}
            </div>

            <label className="form-field">
              Subject / Title
              <input
                type="text"
                maxLength={140}
                placeholder="e.g., Important PaDaro Equipment Update"
                value={title}
                onChange={e => setTitle(e.target.value)}
                disabled={sending}
                required
              />
            </label>

            <label className="form-field">
              Message
              <textarea
                rows={4}
                maxLength={2000}
                placeholder="Write clear, helpful details for users or moderators…"
                value={body}
                onChange={e => setBody(e.target.value)}
                disabled={sending}
                required
              />
            </label>

            <div className="composer-footer">
              <label className="checkbox-field">
                <input
                  type="checkbox"
                  checked={sendEmail}
                  onChange={e => setSendEmail(e.target.checked)}
                  disabled={sending}
                />
                <span>Also dispatch branded email</span>
              </label>
              <button type="submit" className="primary" disabled={sending}>
                {sending && <span className="spinner" aria-hidden="true" />}
                {sending ? 'Sending…' : sendEmail ? 'Send Notification & Email' : 'Send In-App Notification'}
              </button>
            </div>
          </form>
        </article>
      </div>

      <article className="chart-card">
        <div className="chart-head">
          <div>
            <h3>Delivery History</h3>
            <p className="muted">Recent notifications and email dispatch status.</p>
          </div>
        </div>
        {loading && history.length === 0 ? (
          <p className="muted chart-empty">Loading history…</p>
        ) : history.length === 0 ? (
          <p className="muted chart-empty">No notifications sent yet.</p>
        ) : (
          <div className="mini-table-wrap">
            <table className="mini-table">
              <thead>
                <tr>
                  <th scope="col">Sent</th>
                  <th scope="col">Audience / Recipient</th>
                  <th scope="col">Update</th>
                  <th scope="col">Email Status</th>
                  <th scope="col">Sent By</th>
                </tr>
              </thead>
              <tbody>
                {history.map(item => (
                  <tr key={item.notification_id}>
                    <td className="muted">{manila(item.created_at)}</td>
                    <td>
                      {item.audience === 'user'
                        ? (item.recipient_name || `User #${item.recipient_user_id}`)
                        : (AUDIENCE_LABELS[item.audience] || item.audience.replaceAll('_', ' '))}
                    </td>
                    <td>
                      <div style={{ display: 'flex', alignItems: 'center', gap: 'var(--space-2)', flexWrap: 'wrap' }}>
                        <strong>{item.title}</strong>
                        <span className="badge muted">
                          {NOTIFICATION_CATEGORY_META[item.category]?.label || item.category.replace('_', ' ')}
                        </span>
                      </div>
                      <div className="muted">{item.body.slice(0, 110)}{item.body.length > 110 ? '…' : ''}</div>
                    </td>
                    <td>
                      <span className={`badge ${emailBadgeTone(item.email_status)}`}>
                        {EMAIL_STATUS_LABELS[item.email_status] || item.email_status.replaceAll('_', ' ')}
                      </span>
                      {item.email_error && <div className="muted" style={{ fontSize: '0.78rem' }}>{item.email_error}</div>}
                    </td>
                    <td className="muted">{item.sender_name || 'System'}</td>
                  </tr>
                ))}
              </tbody>
            </table>
          </div>
        )}
      </article>
    </section>
  );
}
