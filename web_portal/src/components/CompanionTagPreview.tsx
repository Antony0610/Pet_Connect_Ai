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
 * Explicitly labeled as an interactive preview (simulated state, no fake vitals).
 */
export const CompanionTagPreview: React.FC<CompanionTagPreviewProps> = ({
  onOpenQrSimulator,
}) => {
  const [lostMode, setLostMode] = useState(false);
  const handleMove = usePointerSheen();

  const accent = lostMode ? 'var(--danger)' : 'var(--primary)';
  const accentSoft = lostMode ? 'var(--danger-subtle)' : 'var(--primary-subtle)';

  return (
    <div
      className="dossier-card animate-slide-up"
      onMouseMove={handleMove}
      style={{
        padding: '26px',
        borderColor: lostMode ? 'rgba(194, 81, 45, 0.38)' : undefined,
        animationDelay: '160ms',
      }}
    >
      {/* Top Stamp Header */}
      <div
        style={{
          display: 'flex',
          alignItems: 'center',
          justifyContent: 'space-between',
          gap: '12px',
          marginBottom: '22px',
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

      {/* Mode Switcher */}
      <div
        role="tablist"
        aria-label="Companion tag preview mode"
        style={{
          display: 'grid',
          gridTemplateColumns: '1fr 1fr',
          padding: '4px',
          borderRadius: 'var(--radius-md)',
          backgroundColor: 'var(--bg-inset)',
          border: '1px solid var(--border-subtle)',
          marginBottom: '22px',
          gap: '4px',
        }}
      >
        <button
          role="tab"
          aria-selected={!lostMode}
          onClick={() => setLostMode(false)}
          style={{
            padding: '8px 10px',
            borderRadius: '7px',
            fontSize: '0.8rem',
            fontWeight: 600,
            backgroundColor: !lostMode ? 'var(--bg-surface)' : 'transparent',
            color: !lostMode ? 'var(--primary)' : 'var(--text-muted)',
            boxShadow: !lostMode ? 'var(--shadow-sm)' : 'none',
            transition: 'all 0.24s var(--ease-editorial)',
            display: 'flex',
            alignItems: 'center',
            justifyContent: 'center',
            gap: '6px',
          }}
        >
          <ShieldCheck size={14} />
          <span>Safe Zone</span>
        </button>

        <button
          role="tab"
          aria-selected={lostMode}
          onClick={() => setLostMode(true)}
          style={{
            padding: '8px 10px',
            borderRadius: '7px',
            fontSize: '0.8rem',
            fontWeight: 600,
            backgroundColor: lostMode ? 'var(--bg-surface)' : 'transparent',
            color: lostMode ? 'var(--danger)' : 'var(--text-muted)',
            boxShadow: lostMode ? 'var(--shadow-sm)' : 'none',
            transition: 'all 0.24s var(--ease-editorial)',
            display: 'flex',
            alignItems: 'center',
            justifyContent: 'center',
            gap: '6px',
          }}
        >
          <AlertTriangle size={14} />
          <span>Lost Alert</span>
        </button>
      </div>

      {/* Authentic PetConnect Animation Stage */}
      <div
        style={{
          padding: '22px 16px',
          borderRadius: 'var(--radius-md)',
          backgroundColor: accentSoft,
          marginBottom: '20px',
          transition: 'background-color 0.3s ease',
          display: 'flex',
          flexDirection: 'column',
          alignItems: 'center',
          gap: '14px',
        }}
      >
        <div
          style={{
            width: '100%',
            display: 'flex',
            justifyContent: 'space-between',
            alignItems: 'center',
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
          {lostMode ? <Radio size={14} color={accent} /> : <QrCode size={14} color={accent} />}
        </div>

        {/* Visual Emblem: Collar QR Shield (Safe) or Concentric Lost-Pet Radar (Lost) */}
        <div
          style={{
            position: 'relative',
            width: '108px',
            height: '108px',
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
                  width: '52px',
                  height: '52px',
                  borderRadius: '50%',
                  backgroundColor: 'var(--danger)',
                  color: '#FFFFFF',
                  display: 'flex',
                  alignItems: 'center',
                  justifyContent: 'center',
                  boxShadow: '0 8px 24px rgba(194, 81, 45, 0.35)',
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
                  border: '1.5px dashed rgba(15, 76, 58, 0.32)',
                }}
              />
              <img
                src="/brand-logo.png"
                alt="PetConnect Companion Emblem"
                width={68}
                height={68}
                style={{
                  width: '68px',
                  height: '68px',
                  borderRadius: '20px',
                  objectFit: 'cover',
                  boxShadow: '0 10px 26px rgba(15, 76, 58, 0.25)',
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
            fontSize: '0.8rem',
            fontWeight: 500,
            color: 'var(--text-secondary)',
            textAlign: 'center',
            maxWidth: '280px',
          }}
        >
          {lostMode
            ? 'Neighbors & rescuers scan the collar tag or drop a sighting pin to relay directly to the guardian.'
            : 'One scan surfaces drug allergies, chronic conditions, vaccine status, and guardian contact actions.'}
        </div>
      </div>

      {/* Authentic Feature Readout Strip */}
      <div
        style={{
          display: 'grid',
          gridTemplateColumns: 'repeat(3, 1fr)',
          gap: '12px',
          paddingBottom: '20px',
          borderBottom: '1px solid var(--border-subtle)',
          marginBottom: '18px',
        }}
      >
        <div>
          <div className="eyebrow-mono" style={{ fontSize: '0.64rem' }}>PASS</div>
          <div
            className="tabular"
            style={{
              fontFamily: 'var(--font-mono)',
              fontWeight: 700,
              fontSize: '0.9rem',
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
              fontSize: '0.9rem',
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
              fontSize: '0.9rem',
              marginTop: '4px',
              display: 'inline-flex',
              alignItems: 'center',
              gap: '4px',
            }}
          >
            <Cpu size={14} color={accent} />
            <span>R&amp;D</span>
          </div>
        </div>
      </div>

      <button
        onClick={onOpenQrSimulator}
        className="btn-secondary"
        style={{ width: '100%', padding: '10px 16px', fontSize: '0.84rem' }}
      >
        Test Interactive Collar QR Flow
      </button>
    </div>
  );
};
