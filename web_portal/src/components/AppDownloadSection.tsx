import React, { useEffect, useRef, useState } from 'react';
import {
  Download,
  Copy,
  Check,
  ShieldCheck,
  ChevronDown,
  ArrowUpRight,
  Stethoscope,
  Compass,
  Sparkles,
  Cpu,
  Smartphone,
} from 'lucide-react';
import {
  APP_APK_SHA256,
  APP_APK_SIZE_LABEL,
  APP_APK_URL,
  APP_MIN_ANDROID,
  APP_VERSION,
  GITHUB_RELEASES_URL,
} from '../lib/constants';
import { usePointerSheen } from '../hooks/useMotion';

interface RoleTab {
  id: string;
  label: string;
  icon: React.ReactNode;
  eyebrow: string;
  title: string;
  points: string[];
  badge: string;
}

const ROLE_TABS: RoleTab[] = [
  {
    id: 'owner',
    label: 'Owner',
    icon: <Sparkles size={14} aria-hidden="true" />,
    eyebrow: 'PET OWNER PORTAL',
    title: 'Health Passport, AI Guide & Lost Mode',
    points: [
      'Real vaccine schedules, document vault & PDF health passport export',
      'Animated 3D AI companion for care questions, symptom triage & toxicity checks',
      'Instant emergency QR collar pass, Lost Mode alerts & adoption listings',
    ],
    badge: 'English + Malayalam',
  },
  {
    id: 'vet',
    label: 'Vet',
    icon: <Stethoscope size={14} aria-hidden="true" />,
    eyebrow: 'VETERINARIAN PORTAL',
    title: 'Queue, Consultations & Digital Rx',
    points: [
      'Live patient queue, appointment scheduling & clinical records',
      'Dosage calculator helper and digital prescription PDF workflows',
      'Pharmacy stock tracking & clinic analytics dashboard',
    ],
    badge: 'Clinic Workspace',
  },
  {
    id: 'rescue',
    label: 'Rescue',
    icon: <Compass size={14} aria-hidden="true" />,
    eyebrow: 'VOLUNTEER & RESCUE',
    title: 'Live Dispatch & Community Sightings',
    points: [
      'Nearby rescue requests with distance calculation & mission tracking',
      'Community sighting feed linked directly to active Lost Mode alerts',
      'Emergency operations center and mission completion logs',
    ],
    badge: 'Field Ready',
  },
  {
    id: 'collar',
    label: 'Collar',
    icon: <Cpu size={14} aria-hidden="true" />,
    eyebrow: 'SMART COLLAR TRACK',
    title: 'BLE Pairing & Geofence Recovery',
    points: [
      'Companion BLE scanner & OpenStreetMap geofence boundaries',
      'Activity and rest tracking views synced with Supabase Realtime',
      'Hardware prototype on Seeed XIAO ESP32-C6 + LTE/GNSS module',
    ],
    badge: 'Active R&D',
  },
];

export const AppDownloadSection: React.FC = () => {
  const [activeIndex, setActiveIndex] = useState(0);
  const [showChecksum, setShowChecksum] = useState(false);
  const [copiedLink, setCopiedLink] = useState(false);
  const [copiedHash, setCopiedHash] = useState(false);
  const copyTimerRef = useRef<ReturnType<typeof setTimeout> | null>(null);
  const handleSheen = usePointerSheen();

  useEffect(() => {
    return () => {
      if (copyTimerRef.current) clearTimeout(copyTimerRef.current);
    };
  }, []);

  const currentTab = ROLE_TABS[activeIndex];

  const handleCopy = async (text: string, type: 'link' | 'hash') => {
    try {
      await navigator.clipboard?.writeText(text);
      if (type === 'link') setCopiedLink(true);
      else setCopiedHash(true);
      if (copyTimerRef.current) clearTimeout(copyTimerRef.current);
      copyTimerRef.current = setTimeout(() => {
        setCopiedLink(false);
        setCopiedHash(false);
      }, 2200);
    } catch {
      // Clipboard unavailable in restricted contexts
    }
  };

  const handleKeyDown = (e: React.KeyboardEvent) => {
    if (e.key === 'ArrowRight') {
      e.preventDefault();
      setActiveIndex((prev) => (prev + 1) % ROLE_TABS.length);
    } else if (e.key === 'ArrowLeft') {
      e.preventDefault();
      setActiveIndex((prev) => (prev - 1 + ROLE_TABS.length) % ROLE_TABS.length);
    }
  };

  return (
    <div
      className="dossier-card"
      onMouseMove={handleSheen}
      style={{ padding: 'clamp(22px, 3.5vw, 32px)' }}
    >
      <div className="download-split">
        {/* Left: Role & Feature Showcase */}
        <div style={{ minWidth: 0 }}>
          <span className="eyebrow-mono" style={{ marginBottom: '8px', color: 'var(--primary)' }}>
            <Smartphone size={14} aria-hidden="true" />
            <span>ANDROID COMPANION APP</span>
          </span>
          <h2
            style={{
              fontSize: 'clamp(1.6rem, 3vw, 2.2rem)',
              fontWeight: 500,
              marginBottom: '10px',
            }}
          >
            Everything beyond the web pass lives in the app.
          </h2>
          <p
            style={{
              color: 'var(--text-secondary)',
              fontSize: '0.92rem',
              lineHeight: 1.58,
              marginBottom: '18px',
            }}
          >
            The web portal handles public QR scans, registry lookups, and browsing. Install the Android app for full daily care across all four portals.
          </p>

          {/* Sliding Segmented Role Tabs */}
          <div
            role="tablist"
            aria-label="Mobile app portal features"
            onKeyDown={handleKeyDown}
            className="seg-track"
            style={{
              gridTemplateColumns: `repeat(${ROLE_TABS.length}, minmax(0, 1fr))`,
              marginBottom: '16px',
            }}
          >
            <span
              aria-hidden="true"
              className="seg-slider"
              style={{
                width: `calc(${100 / ROLE_TABS.length}% - 2px)`,
                transform: `translateX(${activeIndex * 100}%)`,
              }}
            />
            {ROLE_TABS.map((tab, idx) => (
              <button
                key={tab.id}
                type="button"
                role="tab"
                id={`app-tab-${tab.id}`}
                aria-controls="app-feature-panel"
                aria-selected={activeIndex === idx}
                onClick={() => setActiveIndex(idx)}
                className="seg-btn"
                style={{
                  fontSize: '0.78rem',
                  padding: '8px 6px',
                  color: activeIndex === idx ? 'var(--primary)' : 'var(--text-muted)',
                }}
              >
                {tab.icon}
                <span>{tab.label}</span>
              </button>
            ))}
          </div>

          <div
            id="app-feature-panel"
            role="tabpanel"
            aria-labelledby={`app-tab-${currentTab.id}`}
            key={currentTab.id}
            className="stage-swap"
            style={{
              padding: '16px 18px',
              borderRadius: 'var(--radius-md)',
              backgroundColor: 'var(--bg-inset)',
              border: '1px solid var(--border-subtle)',
            }}
          >
            <div
              style={{
                display: 'flex',
                alignItems: 'center',
                justifyContent: 'space-between',
                gap: '8px',
                flexWrap: 'wrap',
                marginBottom: '8px',
              }}
            >
              <span className="eyebrow-mono" style={{ fontSize: '0.68rem', color: 'var(--primary)' }}>
                {currentTab.eyebrow}
              </span>
              <span className={`pill-badge ${currentTab.id === 'collar' ? 'amber' : 'success'}`}>
                {currentTab.badge}
              </span>
            </div>
            <h3 style={{ fontSize: '1.15rem', fontWeight: 500, marginBottom: '10px' }}>
              {currentTab.title}
            </h3>
            <ul
              style={{
                paddingLeft: '18px',
                display: 'flex',
                flexDirection: 'column',
                gap: '6px',
                color: 'var(--text-secondary)',
                fontSize: '0.88rem',
                lineHeight: 1.5,
              }}
            >
              {currentTab.points.map((pt) => (
                <li key={pt}>{pt}</li>
              ))}
            </ul>
          </div>
        </div>

        {/* Right: Release Card & Install Actions */}
        <div
          style={{
            padding: '20px',
            borderRadius: 'var(--radius-md)',
            backgroundColor: 'var(--bg-surface-elevated)',
            border: '1px solid var(--border-medium)',
            display: 'flex',
            flexDirection: 'column',
            gap: '14px',
          }}
        >
          <div style={{ display: 'flex', alignItems: 'center', justifyContent: 'space-between', gap: '10px', flexWrap: 'wrap' }}>
            <div style={{ display: 'flex', alignItems: 'center', gap: '10px' }}>
              <img
                src="/brand-logo.png"
                alt=""
                aria-hidden="true"
                width={42}
                height={42}
                style={{
                  width: '42px',
                  height: '42px',
                  borderRadius: '11px',
                  objectFit: 'cover',
                  border: '1px solid var(--border-medium)',
                }}
              />
              <div>
                <div style={{ fontWeight: 700, fontSize: '0.98rem', color: 'var(--text-primary)' }}>
                  PetConnect AI
                </div>
                <div className="eyebrow-mono" style={{ fontSize: '0.66rem' }}>
                  {APP_VERSION} · {APP_APK_SIZE_LABEL} · {APP_MIN_ANDROID}
                </div>
              </div>
            </div>
            <span className="pill-badge amber">PLAY SOON</span>
          </div>

          <a
            href={APP_APK_URL}
            target="_blank"
            rel="noopener noreferrer"
            className="btn-primary"
            style={{ width: '100%', padding: '12px 16px' }}
          >
            <Download size={16} />
            <span>Download Android APK ({APP_VERSION})</span>
          </a>

          <div style={{ display: 'grid', gridTemplateColumns: '1fr 1fr', gap: '8px' }}>
            <button
              type="button"
              onClick={() => handleCopy(APP_APK_URL, 'link')}
              className="btn-secondary"
              style={{ fontSize: '0.82rem', padding: '8px 10px' }}
            >
              {copiedLink ? <Check size={14} color="var(--primary)" /> : <Copy size={14} />}
              <span>{copiedLink ? 'Link Copied' : 'Copy Link'}</span>
            </button>

            <a
              href={GITHUB_RELEASES_URL}
              target="_blank"
              rel="noopener noreferrer"
              className="btn-secondary"
              style={{ fontSize: '0.82rem', padding: '8px 10px' }}
            >
              <span>Releases</span>
              <ArrowUpRight size={14} />
            </a>
          </div>

          <div
            style={{
              padding: '10px 12px',
              borderRadius: '8px',
              backgroundColor: 'var(--bg-surface)',
              border: '1px solid var(--border-subtle)',
              fontSize: '0.78rem',
              color: 'var(--text-secondary)',
              lineHeight: 1.48,
            }}
          >
            <div style={{ display: 'flex', alignItems: 'center', gap: '6px', fontWeight: 700, color: 'var(--primary)', marginBottom: '2px' }}>
              <ShieldCheck size={14} aria-hidden="true" />
              <span>Direct Sideload Build</span>
            </div>
            Download on Android, tap the APK, and allow your browser to install. iOS &amp; Google Play builds are planned next.
          </div>

          <button
            type="button"
            onClick={() => setShowChecksum((v) => !v)}
            aria-expanded={showChecksum}
            style={{
              display: 'flex',
              alignItems: 'center',
              justifyContent: 'space-between',
              fontSize: '0.76rem',
              fontFamily: 'var(--font-mono)',
              color: 'var(--text-muted)',
              padding: '4px 2px',
              minHeight: '32px',
            }}
          >
            <span>VERIFY APK SHA-256 CHECKSUM</span>
            <ChevronDown
              size={14}
              style={{
                transform: showChecksum ? 'rotate(180deg)' : 'rotate(0deg)',
                transition: 'transform 0.22s ease',
              }}
            />
          </button>

          {showChecksum && (
            <div
              className="stage-swap"
              style={{
                padding: '10px 12px',
                borderRadius: '8px',
                backgroundColor: 'var(--bg-inset)',
                border: '1px solid var(--border-subtle)',
                fontSize: '0.7rem',
                fontFamily: 'var(--font-mono)',
                wordBreak: 'break-all',
                color: 'var(--text-secondary)',
              }}
            >
              <div>{APP_APK_SHA256}</div>
              <button
                type="button"
                onClick={() => handleCopy(APP_APK_SHA256, 'hash')}
                style={{
                  marginTop: '6px',
                  display: 'inline-flex',
                  alignItems: 'center',
                  gap: '5px',
                  color: 'var(--primary)',
                  fontWeight: 700,
                  fontSize: '0.72rem',
                  minHeight: '28px',
                }}
              >
                {copiedHash ? <Check size={12} /> : <Copy size={12} />}
                <span>{copiedHash ? 'Copied checksum' : 'Copy SHA-256'}</span>
              </button>
            </div>
          )}
        </div>
      </div>
    </div>
  );
};
