import React from 'react';
import { ShieldCheck, ArrowUpRight } from 'lucide-react';
import { APP_APK_URL, APP_VERSION, GITHUB_REPO_URL } from '../lib/constants';

interface FooterProps {
  navigate: (route: string) => void;
}

export const Footer: React.FC<FooterProps> = ({ navigate }) => {
  return (
    <footer
      style={{
        marginTop: 'auto',
        borderTop: '1px solid var(--border-subtle)',
        backgroundColor: 'var(--bg-canvas)',
        padding: '50px 24px 32px',
        color: 'var(--text-secondary)',
      }}
    >
      <div
        style={{
          maxWidth: '1280px',
          margin: '0 auto',
          display: 'grid',
          gridTemplateColumns: 'repeat(auto-fit, minmax(220px, 1fr))',
          gap: '40px',
          marginBottom: '40px',
        }}
      >
        {/* Brand & Description */}
        <div>
          <div style={{ display: 'flex', alignItems: 'center', gap: '10px', marginBottom: '14px' }}>
            <svg width="24" height="24" viewBox="0 0 28 28" fill="none" aria-hidden="true">
              <circle cx="14" cy="14" r="12" stroke="var(--primary)" strokeWidth="1.8" />
              <path
                d="M6.5 14h3.2l2-4.6 3.1 9.2 2.2-4.6h4.5"
                stroke="var(--primary)"
                strokeWidth="1.9"
                strokeLinecap="round"
                strokeLinejoin="round"
              />
              <circle cx="14" cy="2" r="2" fill="var(--accent-amber)" />
            </svg>
            <span style={{
              fontFamily: 'var(--font-display)',
              fontSize: '1.15rem',
              fontWeight: 600,
              letterSpacing: '-0.025em',
              color: 'var(--text-primary)',
            }}>
              PetConnect
            </span>
          </div>
          <p style={{ fontSize: '0.88rem', lineHeight: '1.6', color: 'var(--text-muted)', marginBottom: '16px' }}>
            Connected health monitoring, verified emergency passes, and community lost pet network.
          </p>
          <div style={{ display: 'flex', alignItems: 'center', gap: '6px' }}>
            <div style={{
              width: '6px',
              height: '6px',
              borderRadius: '50%',
              backgroundColor: 'var(--primary)'
            }} />
            <span style={{ fontSize: '0.78rem', fontFamily: 'var(--font-mono)', color: 'var(--text-muted)' }}>
              Supabase Cloud Connected
            </span>
          </div>
        </div>

        {/* Directory Links */}
        <div>
          <h4 style={{ color: 'var(--text-primary)', fontSize: '0.86rem', fontWeight: 700, marginBottom: '14px', letterSpacing: '0.04em', textTransform: 'uppercase' }}>
            PORTAL SERVICES
          </h4>
          <ul style={{ listStyle: 'none', display: 'flex', flexDirection: 'column', gap: '8px', fontSize: '0.88rem' }}>
            <li>
              <a
                onClick={() => navigate('emergency')}
                style={{ cursor: 'pointer', transition: 'color var(--transition-fast)' }}
                onMouseEnter={(e) => e.currentTarget.style.color = 'var(--text-primary)'}
                onMouseLeave={(e) => e.currentTarget.style.color = 'var(--text-secondary)'}
              >
                Emergency Health Pass (QR Scan)
              </a>
            </li>
            <li>
              <a
                onClick={() => navigate('missing')}
                style={{ cursor: 'pointer', transition: 'color var(--transition-fast)' }}
                onMouseEnter={(e) => e.currentTarget.style.color = 'var(--text-primary)'}
                onMouseLeave={(e) => e.currentTarget.style.color = 'var(--text-secondary)'}
              >
                Lost Pet Community Radar
              </a>
            </li>
            <li>
              <a
                onClick={() => navigate('adopt')}
                style={{ cursor: 'pointer', transition: 'color var(--transition-fast)' }}
                onMouseEnter={(e) => e.currentTarget.style.color = 'var(--text-primary)'}
                onMouseLeave={(e) => e.currentTarget.style.color = 'var(--text-secondary)'}
              >
                Adoption Directory
              </a>
            </li>
            <li>
              <a
                onClick={() => navigate('verify')}
                style={{ cursor: 'pointer', transition: 'color var(--transition-fast)' }}
                onMouseEnter={(e) => e.currentTarget.style.color = 'var(--text-primary)'}
                onMouseLeave={(e) => e.currentTarget.style.color = 'var(--text-secondary)'}
              >
                Vaccine & Rabies Registry
              </a>
            </li>
          </ul>
        </div>

        {/* Repository & App */}
        <div>
          <h4 style={{ color: 'var(--text-primary)', fontSize: '0.86rem', fontWeight: 700, marginBottom: '14px', letterSpacing: '0.04em', textTransform: 'uppercase' }}>
            RESOURCES
          </h4>
          <div style={{ display: 'flex', flexDirection: 'column', gap: '8px' }}>
            <a
              href={APP_APK_URL}
              target="_blank"
              rel="noopener noreferrer"
              style={{
                display: 'inline-flex',
                alignItems: 'center',
                gap: '6px',
                color: 'var(--text-secondary)',
                fontSize: '0.88rem',
                transition: 'color var(--transition-fast)',
              }}
              onMouseEnter={(e) => e.currentTarget.style.color = 'var(--text-primary)'}
              onMouseLeave={(e) => e.currentTarget.style.color = 'var(--text-secondary)'}
            >
              <span>Download Android APK ({APP_VERSION})</span>
              <ArrowUpRight size={14} />
            </a>

            <a
              href={GITHUB_REPO_URL}
              target="_blank"
              rel="noopener noreferrer"
              style={{
                display: 'inline-flex',
                alignItems: 'center',
                gap: '6px',
                color: 'var(--text-secondary)',
                fontSize: '0.88rem',
                transition: 'color var(--transition-fast)',
              }}
              onMouseEnter={(e) => e.currentTarget.style.color = 'var(--text-primary)'}
              onMouseLeave={(e) => e.currentTarget.style.color = 'var(--text-secondary)'}
            >
              <span>GitHub Repository</span>
              <ArrowUpRight size={14} />
            </a>
          </div>
        </div>
      </div>

      {/* Bottom Bar */}
      <div
        style={{
          maxWidth: '1280px',
          margin: '0 auto',
          paddingTop: '20px',
          borderTop: '1px solid var(--border-subtle)',
          display: 'flex',
          flexWrap: 'wrap',
          alignItems: 'center',
          justifyContent: 'space-between',
          gap: '12px',
          fontSize: '0.8rem',
          color: 'var(--text-muted)',
        }}
      >
        <div style={{ display: 'flex', alignItems: 'center', gap: '6px' }}>
          <ShieldCheck size={14} />
          <span>PetConnect AI • Zero-PII Sovereign Emergency Verification</span>
        </div>
        <div>
          <span>ISO 11784/11785 Microchip Compatible</span>
        </div>
      </div>
    </footer>
  );
};
