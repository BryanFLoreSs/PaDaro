import React, { useCallback, useEffect, useState } from 'react';
import {
  FARM_JOB_TASK_LABELS,
  filterFarmJobs,
  formatFarmJobPay,
  paginateRows,
  searchFarmJobs,
} from '../../lib/admin_helpers.js';
import { reportWebError } from '../../lib/telemetry.js';
import { dateRange } from '../../lib/formatters.js';
import { Badge, PaginationBar, SearchBar } from '../../components/SharedUi.jsx';

const PAGE_SIZE = 20;

const MODERATION_TONE = {
  approved: 'approved',
  flagged: 'pending',
  removed: 'rejected',
};

const JOB_STATUS_TONE = {
  open: 'approved',
  filled: 'info',
  closed: 'muted',
  cancelled: 'rejected',
};

const JOB_STATUS_LABELS = {
  open: 'Open',
  filled: 'Filled',
  closed: 'Closed',
  cancelled: 'Cancelled',
};

const MODERATION_LABELS = {
  approved: 'Approved',
  flagged: 'Flagged',
  removed: 'Removed',
};

export function FarmJobsView({
  client,
  refreshKey,
  busy,
  onRunAction,
  onConfirm,
  onError,
}) {
  const [rows, setRows] = useState([]);
  const [loading, setLoading] = useState(true);
  const [filter, setFilter] = useState('all');
  const [query, setQuery] = useState('');
  const [page, setPage] = useState(0);
  const [notesById, setNotesById] = useState({});

  const loadJobs = useCallback(async () => {
    setLoading(true);
    try {
      const { data, error } = await client.rpc('staff_list_farm_jobs', {
        status_filter: 'all',
        page_limit: 200,
        page_offset: 0,
      });
      if (error) throw error;
      setRows(data || []);
    } catch (problem) {
      onError?.(problem?.message || 'Could not load farm jobs.');
      reportWebError(client, 'web_admin', 'farm_jobs_load', problem);
    } finally {
      setLoading(false);
    }
  }, [client, onError]);

  useEffect(() => {
    loadJobs();
  }, [loadJobs, refreshKey]);

  const totalCount = rows.length;
  const openCount = rows.filter(r => r.job_status === 'open').length;
  const flaggedCount = rows.filter(r => r.moderation_status === 'flagged').length;
  const totalApplicants = rows.reduce(
    (sum, r) => sum + Number(r.applicant_count || 0),
    0,
  );

  const filtered = searchFarmJobs(filterFarmJobs(rows, filter), query);
  const { items, page: currentPage, totalPages, hasNext } = paginateRows(
    filtered,
    page,
    PAGE_SIZE,
  );

  async function moderate(job, nextStatus) {
    const notes = String(notesById[job.job_id] || '').trim() || null;
    const run = async () => {
      const ok = await onRunAction(
        () =>
          client.rpc('staff_moderate_farm_job', {
            target_job_id: job.job_id,
            next_moderation_status: nextStatus,
            notes,
          }),
        `"${job.title}" marked as ${nextStatus}.`,
      );
      if (ok) {
        setNotesById(prev => {
          const next = { ...prev };
          delete next[job.job_id];
          return next;
        });
      }
    };

    if (nextStatus === 'removed' && onConfirm) {
      onConfirm({
        title: `Remove "${job.title}"?`,
        body: 'This job post will be hidden from residents. You can review or re-approve it later if needed.',
        confirmLabel: 'Remove job',
        tone: 'danger',
        onConfirm: run,
      });
      return;
    }

    await run();
  }

  return (
    <section aria-label="Farm Jobs Oversight">
      <div className="section-head">
        <div>
          <h2>Farm Jobs</h2>
          <p className="muted">
            Monitor cultivating, harvesting, planting, hauling, and operator job postings.
          </p>
        </div>
      </div>

      <div className="kpi-grid">
        <div className="kpi-card">
          <span className="kpi-label">Total Jobs</span>
          <strong className="kpi-value">{totalCount}</strong>
        </div>
        <div className="kpi-card">
          <span className="kpi-label">Open Jobs</span>
          <strong className="kpi-value">{openCount}</strong>
        </div>
        <div className="kpi-card">
          <span className="kpi-label">Flagged</span>
          <strong className="kpi-value">{flaggedCount}</strong>
        </div>
        <div className="kpi-card">
          <span className="kpi-label">Applications</span>
          <strong className="kpi-value">{totalApplicants}</strong>
        </div>
      </div>

      <div className="toolbar">
        <div className="segmented" role="group" aria-label="Filter farm jobs">
          {[
            ['all', 'All'],
            ['open', 'Open'],
            ['filled', 'Filled'],
            ['approved', 'Approved'],
            ['flagged', 'Flagged'],
            ['removed', 'Removed'],
          ].map(([key, label]) => (
            <button
              key={key}
              type="button"
              aria-pressed={filter === key}
              onClick={() => {
                setFilter(key);
                setPage(0);
              }}
            >
              {label}
            </button>
          ))}
        </div>
        <SearchBar
          label="Search farm jobs"
          value={query}
          onChange={next => {
            setQuery(next);
            setPage(0);
          }}
          placeholder="Search title, crop, task, location, or poster…"
          resultCount={filtered.length}
          totalCount={rows.length}
        />
      </div>

      {loading ? (
        <p className="muted">Loading farm jobs…</p>
      ) : items.length === 0 ? (
        <p className="muted">No farm jobs match the current filter.</p>
      ) : (
        <div className="card-list">
          {items.map(job => (
            <article key={job.job_id} className="list-card">
              <div className="list-card-head">
                <div>
                  <h3>
                    #{job.job_id} · {job.title}
                  </h3>
                  <p className="muted">
                    {FARM_JOB_TASK_LABELS[job.task_type] || job.task_type}
                    {job.crop_type ? ` · ${job.crop_type}` : ''}
                    {' · '}
                    {formatFarmJobPay(job)}
                    {' · '}
                    {job.location_text}
                  </p>
                </div>
                <div className="badge-stack">
                  <Badge value={JOB_STATUS_TONE[job.job_status] || 'muted'}>
                    {JOB_STATUS_LABELS[job.job_status] || job.job_status}
                  </Badge>
                  <Badge value={MODERATION_TONE[job.moderation_status] || 'muted'}>
                    {MODERATION_LABELS[job.moderation_status] || job.moderation_status}
                  </Badge>
                </div>
              </div>

              <p>{job.description}</p>

              <p className="muted">
                Poster: <strong>{job.poster_name}</strong> ({job.poster_email})
                {' · '}
                Dates: {dateRange(job.work_start_date, job.work_end_date)}
                {' · '}
                Hired: {job.accepted_count}/{job.workers_needed} ({job.applicant_count} applicants)
              </p>

              {job.moderation_notes && (
                <p className="muted">
                  Latest moderation note: <strong>{job.moderation_notes}</strong>
                </p>
              )}

              <div className="action-row">
                <input
                  type="text"
                  value={notesById[job.job_id] ?? ''}
                  onChange={e =>
                    setNotesById(prev => ({
                      ...prev,
                      [job.job_id]: e.target.value,
                    }))
                  }
                  placeholder="Optional moderation note…"
                  aria-label={`Moderation note for job ${job.job_id}`}
                />
                <button
                  type="button"
                  className="quiet compact"
                  disabled={busy || job.moderation_status === 'approved'}
                  onClick={() => moderate(job, 'approved')}
                >
                  Approve
                </button>
                <button
                  type="button"
                  className="quiet compact"
                  disabled={busy || job.moderation_status === 'flagged'}
                  onClick={() => moderate(job, 'flagged')}
                >
                  Flag
                </button>
                <button
                  type="button"
                  className="danger compact"
                  disabled={busy || job.moderation_status === 'removed'}
                  onClick={() => moderate(job, 'removed')}
                >
                  Remove
                </button>
              </div>
            </article>
          ))}
        </div>
      )}

      <PaginationBar
        page={currentPage}
        totalPages={totalPages}
        totalItems={filtered.length}
        hasNext={hasNext}
        onPageChange={setPage}
        busy={busy}
      />
    </section>
  );
}
