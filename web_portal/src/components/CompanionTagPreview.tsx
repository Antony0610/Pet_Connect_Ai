import React, { useState } from 'react';
import {
  QrCode,
  ShieldCheck,
  Radio,
  MapPin,
  Cpu,
  AlertTriangle,
  Sparkles,
} from 'lucide-react';
import { usePointerSheen } from '../hooks/useMotion';

interface CompanionTagPreviewProps {
  onOpenQrSimulator: () => void;
}

/**
 * Interactive preview card showcasing authentic PetConnect features:
 * - Safe Zone: Emergency QR Health Pass, microchip ID & vaccine registry badge.
 * - Lost Alert: Community Lost Pet Radar wave & sighting relay flow.
 */
export const CompanionTagPreview: React.FC<CompanionTagPreviewProps> = ({
  onOpenQrSimulator,
}) => {
  const [lostMode, setLostMode] = useState(false);
  const handleMove = usePointerSheen();

  const accent = lostMode ? 'var(--danger)' : 'var(--primary)';
  const accentSoft = lostMode ? 'var(--danger-subtle)' : 'var(--primary-subtle)';

  const handleKeyDown = (e: React.KeyboardEvent) => {
    if (e.key === 'ArrowRight' || e.key === 'ArrowLeft') {
      e.preventDefault();
      setLostMode((prev) => !prev);
    }
  };

  return (
    <div
      className="dossier-card animate-slide-up"
      onMouseMove={handleMove}
      style={{
        padding: '24px',
        borderColor: lostMode
          ? 'color-mix(in srgb, var(--danger) 42%, transparent)'
          : undefined,
        animationDelay: '140ms',
      }}
    >
      {/* Top Stamp Header */}
      <div
        style={{
          display: 'flex',
          alignItems: 'center',
          justifyContent: 'space-between',
          gap: '10px',
          marginBottom: '18px',
          flexWrap: 'wrap',
        }}
      >
        <div style={{ display: 'flex', alignItems: 'center', gap: '10px' }}>
          <span className={`live-beacon ${lostMode ? 'danger' : ''}`} />
          <span className="eyebrow-mono" style={{ color: accent }}>
            {lostMode ? 'LOST RADAR PREVIEW' : 'INTERACTIVE TAG PREVIEW'}
          </span>
        </div>

        <span className={`pill-badge ${lostMode ? 'danger' : 'amber'}`}>
          SIMULATED
        </span>
      </div>

      {/* Mode Switcher with Sliding Pill */}
      <div
        role="tablist"
        aria-label="Companion tag preview mode"
        onKeyDown={handleKeyDown}
        className="seg-track"
        style={{
          gridTemplateColumns: '1fr 1fr',
          marginBottom: '18px',
        }}
      >
        <span
          aria-hidden="true"
          className="seg-slider"
          style={{
            width: 'calc(50% - 4px)',
            transform: lostMode ? 'translateX(100%)' : 'translateX(0%)',
          }}
        />
        <button
          type="button"
          role="tab"
          id="tab-safe-zone"
          aria-controls="tag-preview-panel"
          aria-selected={!lostMode}
          onClick={() => setLostMode(false)}
          className="seg-btn"
          style={{ color: !lostMode ? 'var(--primary)' : 'var(--text-muted)' }}
        >
          <ShieldCheck size={14} />
          <span>Safe Zone</span>
        </button>

        <button
          type="button"
          role="tab"
          id="tab-lost-alert"
          aria-controls="tag-preview-panel"
          aria-selected={lostMode}
          onClick={() => setLostMode(true)}
          className="seg-btn"
          style={{ color: lostMode ? 'var(--danger)' : 'var(--text-muted)' }}
        >
          <AlertTriangle size={14} />
          <span>Lost Alert</span>
        </button>
      </div>

      {/* Authentic PetConnect Animation Stage */}
      <div
        id="tag-preview-panel"
        role="tabpanel"
        aria-labelledby={lostMode ? 'tab-lost-alert' : 'tab-safe-zone'}
        style={{
          padding: '20px 16px',
          borderRadius: 'var(--radius-md)',
          backgroundColor: accentSoft,
          marginBottom: '18px',
          transition: 'background-color 0.28s ease',
          display: 'flex',
          flexDirection: 'column',
          alignItems: 'center',
          gap: '12px',
        }}
      >
        <div
          key={lostMode ? 'lost' : 'safe'}
          className="stage-swap"
          style={{
            width: '100%',
            display: 'flex',
            flexDirection: 'column',
            alignItems: 'center',
            gap: '12px',
          }}
        >
          <div
            style={{
              width: '100%',
              display: 'flex',
              justifyContent: 'space-between',
              alignItems: 'center',
              gap: '8px',
            }}
          >
            <span
              style={{
                fontFamily: 'var(--font-mono)',
                fontSize: '0.7rem',
                fontWeight: 600,
                letterSpacing: '0.08em',
                color: accent,
              }}
            >
              {lostMode ? 'COMMUNITY SIGHTING RADAR' : 'EMERGENCY QR HEALTH PASS'}
            </span>
            {lostMode ? (
              <Radio size={14} color={accent} aria-hidden="true" />
            ) : (
              <QrCode size={14} color={accent} aria-hidden="true" />
            )}
          </div>

          <div
            style={{
              position: 'relative',
              width: '104px',
              height: '104px',
              display: 'flex',
              alignItems: 'center',
              justifyContent: 'center',
            }}
          >
            {lostMode ? (
              <>
                <span className="radar-ring" />
                <span className="radar-ring radar-ring-delay-1" />
                <span className="radar-ring radar-ring-delay-2" />
                <div
                  style={{
                    position: 'relative',
                    zIndex: 2,
                    width: '50px',
                    height: '50px',
                    borderRadius: '50%',
                    backgroundColor: 'var(--danger)',
                    color: 'var(--on-danger)',
                    display: 'flex',
                    alignItems: 'center',
                    justifyContent: 'center',
                    boxShadow: 'var(--shadow-md)',
                  }}
                >
                  <MapPin size={22} />
                </div>
              </>
            ) : (
              <>
                <div
                  className="collar-orbit"
                  aria-hidden="true"
                  style={{
                    position: 'absolute',
                    inset: 0,
                    borderRadius: '50%',
                    border:
                      '1.5px dashed color-mix(in srgb, var(--primary) 42%, transparent)',
                  }}
                />
                <img
                  src="/brand-logo.png"
                  alt="PetConnect Companion Emblem"
                  width={66}
                  height={66}
                  style={{
                    width: '66px',
                    height: '66px',
                    borderRadius: '18px',
                    objectFit: 'cover',
                    boxShadow: 'var(--shadow-md)',
                    border: '2px solid var(--bg-surface)',
                    position: 'relative',
                    zIndex: 2,
                  }}
                />
                <span
                  className="sparkle-twinkle"
                  aria-hidden="true"
                  style={{
                    position: 'absolute',
                    top: '8px',
                    right: '8px',
                    color: 'var(--accent-amber)',
                    zIndex: 3,
                  }}
                >
                  <Sparkles size={16} />
                </span>
              </>
            )}
          </div>

          <div
            style={{
              fontSize: '0.82rem',
              fontWeight: 500,
              color: 'var(--text-secondary)',
              textAlign: 'center',
              maxWidth: '290px',
            }}
          >
            {lostMode
              ? 'Neighbors & rescuers scan the collar tag or drop a sighting pin to relay directly to the guardian.'
              : 'One scan surfaces drug allergies, chronic conditions, vaccine status, and guardian contact actions.'}
          </div>
        </div>
      </div>

      {/* Authentic Feature Readout Strip */}
      <div
        style={{
          display: 'grid',
          gridTemplateColumns: 'repeat(3, 1fr)',
          gap: '10px',
          paddingBottom: '16px',
          borderBottom: '1px solid var(--border-subtle)',
          marginBottom: '16px',
        }}
      >
        <div>
          <div className="eyebrow-mono" style={{ fontSize: '0.64rem' }}>PASS</div>
          <div
            className="tabular"
            style={{
              fontFamily: 'var(--font-mono)',
              fontWeight: 700,
              fontSize: '0.88rem',
              marginTop: '4px',
              color: accent,
            }}
          >
            {lostMode ? 'ALERT' : 'ACTIVE'}
          </div>
        </div>
        <div>
          <div className="eyebrow-mono" style={{ fontSize: '0.64rem' }}>IDENTITY</div>
          <div
            className="tabular"
            style={{
              fontFamily: 'var(--font-mono)',
              fontWeight: 700,
              fontSize: '0.88rem',
              marginTop: '4px',
            }}
          >
            {lostMode ? 'RADAR' : 'QR + ID'}
          </div>
        </div>
        <div>
          <div className="eyebrow-mono" style={{ fontSize: '0.64rem' }}>HARDWARE</div>
          <div
            className="tabular"
            style={{
              fontFamily: 'var(--font-mono)',
              fontWeight: 700,
              fontSize: '0.88rem',
              marginTop: '4px',
              display: 'inline-flex',
              alignItems: 'center',
              gap: '4px',
            }}
          >
            <Cpu size={14} color={accent} aria-hidden="true" />
            <span>R&amp;D</span>
          </div>
        </div>
      </div>

      <button
        type="button"
        onClick={onOpenQrSimulator}
        className="btn-secondary"
        style={{ width: '100%', padding: '10px 16px', fontSize: '0.85rem' }}
      >
        Test Interactive Collar QR Flow
      </button>
    </div>
  );
};
