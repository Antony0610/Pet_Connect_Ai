import React, { useState } from 'react';
import { Radio, BatteryCharging, ShieldCheck, AlertTriangle } from 'lucide-react';
import { usePointerSheen } from '../hooks/useMotion';

interface TelemetryPreviewProps {
  onOpenQrSimulator: () => void;
}

/**
 * Interactive centerpiece preview card showing the planned Smart Collar
 * clinical telemetry aesthetic. Explicitly labeled as a hardware R&D preview.
 */
export const TelemetryPreview: React.FC<TelemetryPreviewProps> = ({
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
            {lostMode ? 'LOST MODE ACTIVE' : 'HARDWARE R&D PREVIEW'}
          </span>
        </div>

        <span
          className={`pill-badge ${lostMode ? 'danger' : 'success'}`}
        >
          TAG-001
        </span>
      </div>

      {/* Mode Switcher */}
      <div
        role="tablist"
        aria-label="Collar preview state"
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

      {/* Animated SVG Pulse Trace */}
      <div
        style={{
          padding: '18px 16px',
          borderRadius: 'var(--radius-md)',
          backgroundColor: accentSoft,
          marginBottom: '20px',
          transition: 'background-color 0.3s ease',
        }}
      >
        <div
          style={{
            display: 'flex',
            justifyContent: 'space-between',
            alignItems: 'center',
            marginBottom: '10px',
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
            {lostMode ? 'GPS BEACON INTERVAL · 5S' : 'RESTING PULSE TRACE · BLE 5.3'}
          </span>
          <Radio size={14} color={accent} />
        </div>

        <svg
          viewBox="0 0 360 64"
          width="100%"
          height="64"
          fill="none"
          aria-hidden="true"
        >
          <path
            d="M0 36 H52 L66 36 L76 16 L88 54 L98 28 L108 36 H178 L192 36 L202 10 L214 56 L224 24 L234 36 H304 L318 36 L328 18 L340 50 L350 36 H360"
            stroke={accent}
            strokeWidth="2.2"
            strokeLinecap="round"
            strokeLinejoin="round"
            className="telemetry-line"
          />
        </svg>
      </div>

      {/* Tabular Readout Strip */}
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
          <div className="eyebrow-mono" style={{ fontSize: '0.64rem' }}>STATE</div>
          <div
            className="tabular"
            style={{
              fontFamily: 'var(--font-mono)',
              fontWeight: 700,
              fontSize: '0.95rem',
              marginTop: '4px',
              color: accent,
            }}
          >
            {lostMode ? 'ALERT' : 'NOMINAL'}
          </div>
        </div>
        <div>
          <div className="eyebrow-mono" style={{ fontSize: '0.64rem' }}>LINK</div>
          <div
            className="tabular"
            style={{
              fontFamily: 'var(--font-mono)',
              fontWeight: 700,
              fontSize: '0.95rem',
              marginTop: '4px',
            }}
          >
            {lostMode ? '4G LTE' : 'BLE 5.3'}
          </div>
        </div>
        <div>
          <div className="eyebrow-mono" style={{ fontSize: '0.64rem' }}>POWER</div>
          <div
            className="tabular"
            style={{
              fontFamily: 'var(--font-mono)',
              fontWeight: 700,
              fontSize: '0.95rem',
              marginTop: '4px',
              display: 'inline-flex',
              alignItems: 'center',
              gap: '4px',
            }}
          >
            <BatteryCharging size={14} color={accent} />
            <span>92%</span>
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
