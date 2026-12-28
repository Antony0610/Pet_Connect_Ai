import React from 'react';
import { ShieldCheck, ArrowUpRight } from 'lucide-react';
import {
  APP_APK_URL,
  APP_VERSION,
  GITHUB_RELEASES_URL,
  GITHUB_REPO_URL,
} from '../lib/constants';
import { isSupabaseConfigured } from '../lib/supabase';
import { BrandLogo } from './BrandLogo';

interface FooterProps {
  navigate: (route: string) => void;
}

export const Footer: React.FC<FooterProps> = ({ navigate }) => {
  const linkStyle: React.CSSProperties = {
    display: 'inline-flex',
    alignItems: 'center',
    gap: '6px',
    minHeight: '34px',
    color: 'var(--text-secondary)',
    fontSize: '0.88rem',
    transition: 'color var(--transition-fast)',
  };

  return (
    <footer
      style={{
        marginTop: 'auto',
        borderTop: '1px solid var(--border-subtle)',
        backgroundColor: 'var(--bg-canvas)',
        padding: '44px 24px 28px',
        color: 'var(--text-secondary)',
      }}
    >
      <div
        style={{
          maxWidth: '1240px',
          margin: '0 auto',
          display: 'grid',
          gridTemplateColumns: 'repeat(auto-fit, minmax(min(100%, 240px), 1fr))',
          gap: '32px',
          marginBottom: '32px',
        }}
      >
        {/* Brand & Status */}
        <div>
          <button
            type="button"
            onClick={() => navigate('home')}
            aria-label="Go to PetConnect Home"
            style={{ marginBottom: '14px', display: 'inline-flex' }}
          >
            <BrandLogo size={28} wordmarkSize="1.15rem" />
          </button>
          <p
            style={{
              fontSize: '0.88rem',
              lineHeight: 1.6,
              color: 'var(--text-muted)',
              marginBottom: '14px',
              maxWidth: '300px',
            }}
          >
            Companion health records, verified emergency passes, adoptions, and community lost-pet recovery.
          </p>
          <div style={{ display: 'inline-flex', alignItems: 'center', gap: '8px' }}>
            <span
              aria-hidden="true"
              style={{
                width: '7px',
                height: '7px',
                borderRadius: '50%',
                backgroundColor: isSupabaseConfigured
                  ? 'var(--primary)'
                  : 'var(--accent-amber)',
              }}
            />
            <span
              style={{
                fontSize: '0.76rem',
                fontFamily: 'var(--font-mono)',
                color: 'var(--text-muted)',
              }}
            >
              {isSupabaseConfigured
                ? 'Supabase Registry Configured'
                : 'Registry Unconfigured'}
            </span>
          </div>
        </div>

        {/* Portal Services */}
        <div>
          <h4
            style={{
              color: 'var(--text-primary)',
              fontSize: '0.78rem',
              fontWeight: 700,
              marginBottom: '10px',
              letterSpacing: '0.06em',
              textTransform: 'uppercase',
              fontFamily: 'var(--font-mono)',
            }}
          >
            Portal Services
          </h4>
          <ul
            style={{
              listStyle: 'none',
              display: 'flex',
              flexDirection: 'column',
              gap: '2px',
            }}
          >
            {[
              { label: 'Emergency Health Pass (QR)', route: 'emergency', href: '/emergency' },
              { label: 'Lost Pet Community Radar', route: 'missing', href: '/missing' },
              { label: 'Adoption Directory', route: 'adopt', href: '/adopt' },
              { label: 'Vaccine & Rabies Registry', route: 'verify', href: '/verify' },
            ].map((item) => (
              <li key={item.route}>
                <a
                  href={item.href}
                  onClick={(e) => {
                    e.preventDefault();
                    navigate(item.route);
                  }}
                  style={linkStyle}
                  onMouseEnter={(e) => (e.currentTarget.style.color = 'var(--text-primary)')}
                  onMouseLeave={(e) => (e.currentTarget.style.color = 'var(--text-secondary)')}
                >
                  {item.label}
                </a>
              </li>
            ))}
          </ul>
        </div>

        {/* App & Source */}
        <div>
          <h4
            style={{
              color: 'var(--text-primary)',
              fontSize: '0.78rem',
              fontWeight: 700,
              marginBottom: '10px',
              letterSpacing: '0.06em',
              textTransform: 'uppercase',
              fontFamily: 'var(--font-mono)',
            }}
          >
            Mobile App &amp; Source
          </h4>
          <div style={{ display: 'flex', flexDirection: 'column', gap: '2px' }}>
            <a
              href={APP_APK_URL}
              target="_blank"
              rel="noopener noreferrer"
              style={linkStyle}
              onMouseEnter={(e) => (e.currentTarget.style.color = 'var(--text-primary)')}
              onMouseLeave={(e) => (e.currentTarget.style.color = 'var(--text-secondary)')}
            >
              <span>Download Android APK ({APP_VERSION})</span>
              <ArrowUpRight size={14} />
            </a>
            <a
              href={GITHUB_RELEASES_URL}
              target="_blank"
              rel="noopener noreferrer"
              style={linkStyle}
              onMouseEnter={(e) => (e.currentTarget.style.color = 'var(--text-primary)')}
              onMouseLeave={(e) => (e.currentTarget.style.color = 'var(--text-secondary)')}
            >
              <span>All Releases &amp; Changelog</span>
              <ArrowUpRight size={14} />
            </a>
            <a
              href={GITHUB_REPO_URL}
              target="_blank"
              rel="noopener noreferrer"
              style={linkStyle}
              onMouseEnter={(e) => (e.currentTarget.style.color = 'var(--text-primary)')}
              onMouseLeave={(e) => (e.currentTarget.style.color = 'var(--text-secondary)')}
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
          maxWidth: '1240px',
          margin: '0 auto',
          paddingTop: '18px',
          borderTop: '1px solid var(--border-subtle)',
          display: 'flex',
          flexWrap: 'wrap',
          alignItems: 'center',
          justifyContent: 'space-between',
          gap: '10px',
          fontSize: '0.8rem',
          color: 'var(--text-muted)',
        }}
      >
        <div style={{ display: 'flex', alignItems: 'center', gap: '6px' }}>
          <ShieldCheck size={14} aria-hidden="true" />
          <span>PetConnect AI · Scoped Emergency Verification Portal</span>
        </div>
        <span style={{ fontFamily: 'var(--font-mono)', fontSize: '0.74rem' }}>
          Public companion web · Android {APP_VERSION}
        </span>
      </div>
    </footer>
  );
};
