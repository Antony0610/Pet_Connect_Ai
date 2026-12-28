import React from 'react';
import { Download, Smartphone, ArrowUpRight } from 'lucide-react';
import {
  APP_APK_SIZE_LABEL,
  APP_APK_URL,
  APP_MIN_ANDROID,
  APP_VERSION,
} from '../lib/constants';

interface AppDownloadBannerProps {
  title: string;
  description: string;
  compact?: boolean;
}

/**
 * Calm contextual strip encouraging web visitors to continue full workflows
 * (Health Passport, AI triage, lost-mode broadcasts, chat) in the Android app.
 */
export const AppDownloadBanner: React.FC<AppDownloadBannerProps> = ({
  title,
  description,
  compact = false,
}) => {
  return (
    <div
      className="dossier-card"
      style={{
        padding: compact ? '16px 18px' : '22px 24px',
        display: 'flex',
        flexWrap: 'wrap',
        alignItems: 'center',
        justifyContent: 'space-between',
        gap: '16px',
        backgroundColor: 'var(--bg-surface-elevated)',
        borderColor: 'var(--border-medium)',
        marginTop: compact ? '16px' : '24px',
      }}
    >
      <div style={{ display: 'flex', alignItems: 'center', gap: '14px', minWidth: 0, flex: '1 1 260px' }}>
        <div
          aria-hidden="true"
          style={{
            width: compact ? '38px' : '44px',
            height: compact ? '38px' : '44px',
            borderRadius: '12px',
            backgroundColor: 'var(--primary-subtle)',
            color: 'var(--primary)',
            display: 'flex',
            alignItems: 'center',
            justifyContent: 'center',
            flexShrink: 0,
          }}
        >
          <Smartphone size={compact ? 18 : 20} />
        </div>
        <div style={{ minWidth: 0 }}>
          <div
            style={{
              fontWeight: 700,
              fontSize: compact ? '0.9rem' : '0.98rem',
              color: 'var(--text-primary)',
              lineHeight: 1.3,
            }}
          >
            {title}
          </div>
          <div
            style={{
              color: 'var(--text-secondary)',
              fontSize: compact ? '0.8rem' : '0.85rem',
              marginTop: '2px',
              lineHeight: 1.45,
            }}
          >
            {description}
          </div>
        </div>
      </div>

      <div style={{ display: 'flex', alignItems: 'center', gap: '10px', flexWrap: 'wrap' }}>
        <a
          href={APP_APK_URL}
          target="_blank"
          rel="noopener noreferrer"
          className="btn-primary"
          style={{
            padding: compact ? '8px 14px' : '10px 16px',
            minHeight: compact ? '38px' : '42px',
            fontSize: compact ? '0.82rem' : '0.86rem',
            whiteSpace: 'nowrap',
          }}
        >
          <Download size={14} />
          <span>Get App ({APP_VERSION})</span>
          <ArrowUpRight size={13} />
        </a>
        {!compact && (
          <span
            className="eyebrow-mono"
            style={{ fontSize: '0.68rem', whiteSpace: 'nowrap' }}
          >
            {APP_APK_SIZE_LABEL} · {APP_MIN_ANDROID}
          </span>
        )}
      </div>
    </div>
  );
};
