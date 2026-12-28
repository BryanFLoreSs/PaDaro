import React, { useEffect, useId, useLayoutEffect, useRef } from 'react';
import { createPortal } from 'react-dom';

const TONES = {
  good: 'good',
  attention: 'attention',
  danger: 'danger',
  info: 'info',
  muted: 'muted',
  active: 'good',
  approved: 'good',
  returned: 'good',
  administrator: 'good',
  verified: 'good',
  paid: 'good',
  healthy: 'good',
  inactive: 'muted',
  resident: 'muted',
  waived: 'muted',
  pending: 'attention',
  pending_id: 'attention',
  unpaid: 'attention',
  awaiting_release: 'attention',
  degraded: 'attention',
  rejected: 'danger',
  rejected_id: 'danger',
  failed: 'danger',
  overdue: 'danger',
  released: 'info',
  web_admin: 'info',
};

const LABELS = {
  active: 'Active',
  inactive: 'Inactive',
  approved: 'Approved',
  rejected: 'Rejected',
  pending: 'Pending review',
  awaiting_release: 'Awaiting pickup',
  released: 'With renter',
  returned: 'Returned',
  overdue: 'Overdue',
  resident: 'User',
  web_admin: 'Moderator',
  administrator: 'System Admin',
  verified: 'ID Verified',
  pending_id: 'ID Pending',
  rejected_id: 'ID Rejected',
  paid: 'Paid',
  unpaid: 'Unpaid',
  failed: 'Payment failed',
  waived: 'Waived',
  healthy: 'Healthy',
  degraded: 'Attention',
};

export function Badge({ value, children }) {
  return <span className={`badge ${TONES[value] || 'muted'}`}>{children || LABELS[value] || value}</span>;
}

export function BrandMark({ size = 40 }) {
  return (
    <svg className="brand-mark" width={size} height={size} viewBox="0 0 100 100" role="img" aria-label="PaDaro">
      <rect width="100" height="100" rx="28" fill="#b84111" />
      <path
        fillRule="evenodd"
        fill="#fffdf9"
        d="M 25 27.5 A 6.5 6.5 0 0 1 31.5 21 H 56 A 18 18 0 0 1 56 57 H 38 V 72.5 A 6.5 6.5 0 0 1 25 72.5 Z M 38 33 H 55 A 6 6 0 0 1 55 45 H 38 Z"
      />
      <path d="M 47 67 Q 60 61.5 73 64" fill="none" stroke="#f9d5be" strokeWidth="6.5" strokeLinecap="round" />
      <path d="M 47 76 Q 57 71.5 67 73.5" fill="none" stroke="#f9d5be" strokeWidth="6.5" strokeLinecap="round" />
    </svg>
  );
}

export function StatusAlert({ kind, onDismiss, children }) {
  return (
    <div className={kind} role={kind === 'error' ? 'alert' : 'status'}>
      {kind === 'error' ? (
        <svg width="18" height="18" viewBox="0 0 24 24" fill="none" stroke="currentColor" strokeWidth="2.2" strokeLinecap="round" strokeLinejoin="round" aria-hidden="true">
          <circle cx="12" cy="12" r="10" /><path d="M12 8v4" /><path d="M12 16h.01" />
        </svg>
      ) : (
        <svg width="18" height="18" viewBox="0 0 24 24" fill="none" stroke="currentColor" strokeWidth="2.2" strokeLinecap="round" strokeLinejoin="round" aria-hidden="true">
          <circle cx="12" cy="12" r="10" /><path d="m9 12 2 2 4-4" />
        </svg>
      )}
      <span className="toast-text">{children}</span>
      {onDismiss && (
        <button
          type="button"
          className="toast-dismiss"
          aria-label="Dismiss notification"
          onClick={onDismiss}
        >
          ×
        </button>
      )}
    </div>
  );
}

export function AnchoredPopover({
  anchorRef,
  open,
  onClose,
  label,
  role = 'dialog',
  maxWidth = 300,
  children,
}) {
  const panelRef = useRef(null);
  const onCloseRef = useRef(onClose);
  const wasOpenRef = useRef(false);
  onCloseRef.current = onClose;
  const [pos, setPos] = React.useState(null);

  useLayoutEffect(() => {
    if (!open) {
      setPos(null);
      if (wasOpenRef.current) {
        wasOpenRef.current = false;
        anchorRef.current?.focus();
      }
      return;
    }
    wasOpenRef.current = true;

    function updatePosition() {
      const anchor = anchorRef.current;
      if (!anchor) return;
      const rect = anchor.getBoundingClientRect();
      const panelWidth = Math.min(maxWidth, window.innerWidth - 24);
      const estimatedHeight = 200;
      const openAbove =
        window.innerHeight - rect.bottom < estimatedHeight && rect.top > estimatedHeight;
      const left = Math.max(
        12,
        Math.min(rect.right - panelWidth, window.innerWidth - panelWidth - 12),
      );
      const maxHeight = Math.max(
        160,
        openAbove ? rect.top - 20 : window.innerHeight - rect.bottom - 20,
      );
      setPos({
        left,
        width: panelWidth,
        maxHeight,
        top: openAbove ? undefined : rect.bottom + 8,
        bottom: openAbove ? window.innerHeight - rect.top + 8 : undefined,
      });
    }

    updatePosition();

    function handlePointerDown(event) {
      if (
        panelRef.current?.contains(event.target) ||
        anchorRef.current?.contains(event.target)
      ) {
        return;
      }
      onCloseRef.current?.();
    }

    function handleKeyDown(event) {
      if (event.key === 'Escape') {
        event.preventDefault();
        onCloseRef.current?.();
      }
    }

    const focusFrame = requestAnimationFrame(() => {
      const firstFocusable = panelRef.current?.querySelector(
        'button:not([disabled]), input:not([disabled]), [href], [tabindex]:not([tabindex="-1"])',
      );
      if (firstFocusable && typeof firstFocusable.focus === 'function') {
        firstFocusable.focus();
      } else {
        panelRef.current?.focus();
      }
    });

    window.addEventListener('resize', updatePosition);
    window.addEventListener('scroll', updatePosition, true);
    document.addEventListener('pointerdown', handlePointerDown);
    document.addEventListener('keydown', handleKeyDown);
    return () => {
      cancelAnimationFrame(focusFrame);
      window.removeEventListener('resize', updatePosition);
      window.removeEventListener('scroll', updatePosition, true);
      document.removeEventListener('pointerdown', handlePointerDown);
      document.removeEventListener('keydown', handleKeyDown);
    };
  }, [open, anchorRef, maxWidth]);

  if (!open || !pos) return null;

  return createPortal(
    <div
      ref={panelRef}
      className="action-popover"
      role={role}
      tabIndex={-1}
      aria-label={label}
      style={{
        left: `${pos.left}px`,
        width: `${pos.width}px`,
        maxHeight: `${pos.maxHeight}px`,
        top: pos.top !== undefined ? `${pos.top}px` : undefined,
        bottom: pos.bottom !== undefined ? `${pos.bottom}px` : undefined,
      }}
    >
      {children}
    </div>,
    document.body,
  );
}

export function ConfirmDialog({ dialog, busy, onConfirm, onCancel }) {
  const modalRef = useRef(null);
  const cancelRef = useRef(null);
  const onCancelRef = useRef(onCancel);
  onCancelRef.current = onCancel;
  const isOpen = Boolean(dialog);

  useEffect(() => {
    if (!isOpen) return;
    const previousFocus = document.activeElement;
    cancelRef.current?.focus();
    return () => {
      if (previousFocus && typeof previousFocus.focus === 'function') {
        previousFocus.focus();
      }
    };
  }, [isOpen]);

  useEffect(() => {
    if (!isOpen) return;
    function handleKeyDown(event) {
      if (event.key === 'Escape' && !busy) {
        event.preventDefault();
        onCancelRef.current();
        return;
      }
      if (event.key === 'Tab' && modalRef.current) {
        const focusable = modalRef.current.querySelectorAll(
          'button:not([disabled]), [href], input:not([disabled]), select:not([disabled]), textarea:not([disabled]), [tabindex]:not([tabindex="-1"])',
        );
        if (focusable.length === 0) return;
        const first = focusable[0];
        const last = focusable[focusable.length - 1];
        if (event.shiftKey && document.activeElement === first) {
          event.preventDefault();
          last.focus();
        } else if (!event.shiftKey && document.activeElement === last) {
          event.preventDefault();
          first.focus();
        }
      }
    }
    window.addEventListener('keydown', handleKeyDown);
    return () => window.removeEventListener('keydown', handleKeyDown);
  }, [isOpen, busy]);

  if (!dialog) return null;

  return (
    <div
      className="modal-backdrop"
      onClick={event => {
        if (event.target === event.currentTarget && !busy) onCancel();
      }}
    >
      <div
        ref={modalRef}
        className="modal-card confirm-modal"
        role="dialog"
        aria-modal="true"
        aria-labelledby="confirm-dialog-title"
        aria-describedby="confirm-dialog-message"
      >
        <h2 id="confirm-dialog-title">{dialog.title}</h2>
        <p id="confirm-dialog-message" className="muted">{dialog.message}</p>
        <div className="modal-actions">
          <button
            ref={cancelRef}
            type="button"
            className="quiet"
            disabled={busy}
            onClick={onCancel}
          >
            Cancel
          </button>
          <button
            type="button"
            className={dialog.tone === 'danger' ? 'danger-solid' : 'primary'}
            disabled={busy}
            onClick={onConfirm}
          >
            {busy ? 'Saving…' : dialog.confirmLabel}
          </button>
        </div>
      </div>
    </div>
  );
}

export function SearchBar({ label, placeholder, value, onChange, resultCount, totalCount }) {
  const searchId = useId();
  return (
    <div className="search-row">
      <label className="sr-only" htmlFor={searchId}>{label}</label>
      <div className="search-field">
        <svg className="search-icon" width="18" height="18" viewBox="0 0 24 24" fill="none" stroke="currentColor" strokeWidth="2" strokeLinecap="round" strokeLinejoin="round" aria-hidden="true">
          <circle cx="11" cy="11" r="8" /><path d="m21 21-4.3-4.3" />
        </svg>
        <input
          id={searchId}
          type="search"
          value={value}
          placeholder={placeholder}
          onChange={event => onChange(event.target.value)}
        />
        {value && (
          <button
            type="button"
            className="quiet compact search-clear"
            aria-label="Clear search"
            onClick={() => onChange('')}
          >
            Clear
          </button>
        )}
      </div>
      {value.trim() && (
        <span className="muted search-meta" role="status" aria-live="polite">
          {resultCount} of {totalCount} matching
        </span>
      )}
    </div>
  );
}

export function PaginationBar({ page, totalPages, hasNext, totalItems, busy, onPageChange }) {
  if (totalItems === 0 || totalPages <= 1) return null;
  return (
    <div className="pager">
      <button type="button" className="quiet compact" disabled={busy || page <= 0} onClick={() => onPageChange(page - 1)}>
        Previous
      </button>
      <span className="muted">Page {page + 1} of {totalPages} · {totalItems} records</span>
      <button type="button" className="quiet compact" disabled={busy || !hasNext} onClick={() => onPageChange(page + 1)}>
        Next
      </button>
    </div>
  );
}
