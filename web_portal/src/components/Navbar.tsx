import React, { useState, useEffect, useRef, useLayoutEffect } from 'react';
import { Sun, Moon, Menu, X, QrCode, Download } from 'lucide-react';
import { APP_APK_URL } from '../lib/constants';
import { BrandLogo } from './BrandLogo';

interface NavbarProps {
  currentRoute: string;
  navigate: (route: string) => void;
  onOpenQrSimulator: () => void;
}

const NAV_LINKS = [
  { label: 'Overview', route: 'home' },
  { label: 'Emergency', route: 'emergency' },
  { label: 'Lost Radar', route: 'missing' },
  { label: 'Adoptions', route: 'adopt' },
  { label: 'Registry', route: 'verify' },
];

export const Navbar: React.FC<NavbarProps> = ({
  currentRoute,
  navigate,
  onOpenQrSimulator,
}) => {
  const [theme, setTheme] = useState<'light' | 'dark'>('light');
  const [isMobileMenuOpen, setIsMobileMenuOpen] = useState(false);
  const [scrolled, setScrolled] = useState(false);

  const trackRef = useRef<HTMLDivElement>(null);
  const itemRefs = useRef<Record<string, HTMLButtonElement | null>>({});
  const [sliderStyle, setSliderStyle] = useState<{ left: number; width: number; ready: boolean }>({
    left: 0,
    width: 0,
    ready: false,
  });

  useEffect(() => {
    let initial: 'light' | 'dark' = 'light';
    try {
      const saved = localStorage.getItem('petconnect_theme');
      if (saved === 'dark' || saved === 'light') initial = saved;
    } catch {
      // Ignore storage errors in restricted browsing contexts.
    }
    setTheme(initial);
    document.documentElement.setAttribute('data-theme', initial);
  }, []);

  useEffect(() => {
    const onScroll = () => setScrolled(window.scrollY > 12);
    window.addEventListener('scroll', onScroll, { passive: true });
    onScroll();
    return () => window.removeEventListener('scroll', onScroll);
  }, []);

  useLayoutEffect(() => {
    const updateSlider = () => {
      const track = trackRef.current;
      const activeEl = itemRefs.current[currentRoute];
      if (!track || !activeEl) {
        setSliderStyle((prev) => ({ ...prev, ready: false }));
        return;
      }
      setSliderStyle({
        left: activeEl.offsetLeft,
        width: activeEl.offsetWidth,
        ready: true,
      });
    };

    updateSlider();
    window.addEventListener('resize', updateSlider);
    return () => window.removeEventListener('resize', updateSlider);
  }, [currentRoute]);

  const toggleTheme = () => {
    const next = theme === 'light' ? 'dark' : 'light';
    setTheme(next);
    try {
      localStorage.setItem('petconnect_theme', next);
    } catch {
      // Ignore storage errors in restricted browsing contexts.
    }
    document.documentElement.setAttribute('data-theme', next);
    const meta = document.querySelector('meta[name="theme-color"]');
    if (meta) meta.setAttribute('content', next === 'dark' ? '#0E1210' : '#F6F3EC');
  };

  const handleNav = (route: string) => {
    setIsMobileMenuOpen(false);
    navigate(route);
  };

  return (
    <header className={`site-header ${scrolled ? 'is-scrolled' : ''}`}>
      <div
        style={{
          maxWidth: '1240px',
          margin: '0 auto',
          padding: '0 24px',
          height: '68px',
          display: 'flex',
          alignItems: 'center',
          justifyContent: 'space-between',
          gap: '16px',
        }}
      >
        {/* Brand Mark + Fraunces Wordmark (matches mobile app icon) */}
        <button
          onClick={() => handleNav('home')}
          aria-label="PetConnect Home"
          style={{
            display: 'flex',
            alignItems: 'center',
            userSelect: 'none',
          }}
        >
          <BrandLogo size={32} wordmarkSize="1.25rem" />
        </button>

        {/* Desktop Sliding Pill Navigation */}
        <nav
          ref={trackRef}
          aria-label="Primary navigation"
          className="nav-pill-track desktop-nav-only"
        >
          {sliderStyle.ready && (
            <span
              className="nav-pill-slider"
              style={{
                width: `${sliderStyle.width}px`,
                transform: `translateX(${sliderStyle.left - 4}px)`,
              }}
            />
          )}
          {NAV_LINKS.map((link) => (
            <button
              key={link.route}
              ref={(el) => {
                itemRefs.current[link.route] = el;
              }}
              onClick={() => handleNav(link.route)}
              aria-current={currentRoute === link.route ? 'page' : undefined}
              className={`nav-pill-link ${currentRoute === link.route ? 'is-active' : ''}`}
            >
              {link.label}
            </button>
          ))}
        </nav>

        {/* Right Controls */}
        <div style={{ display: 'flex', alignItems: 'center', gap: '8px' }}>
          <button
            onClick={onOpenQrSimulator}
            className="btn-secondary desktop-nav-only"
            style={{ padding: '8px 14px', fontSize: '0.82rem' }}
          >
            <QrCode size={14} />
            <span>Tag Simulator</span>
          </button>

          <button
            onClick={toggleTheme}
            aria-label={`Switch to ${theme === 'light' ? 'dark' : 'light'} theme`}
            title={`Switch to ${theme === 'light' ? 'Obsidian Pine (Dark)' : 'Warm Bone (Light)'}`}
            style={{
              width: '36px',
              height: '36px',
              borderRadius: 'var(--radius-full)',
              border: '1px solid var(--border-subtle)',
              backgroundColor: 'var(--bg-surface)',
              display: 'inline-flex',
              alignItems: 'center',
              justifyContent: 'center',
              color: 'var(--text-secondary)',
              transition: 'border-color var(--transition-fast), transform var(--transition-spring)',
            }}
          >
            {theme === 'light' ? <Moon size={16} /> : <Sun size={16} />}
          </button>

          <button
            className="mobile-menu-only"
            onClick={() => setIsMobileMenuOpen((v) => !v)}
            aria-label="Toggle navigation menu"
            aria-expanded={isMobileMenuOpen}
            style={{
              width: '36px',
              height: '36px',
              borderRadius: 'var(--radius-full)',
              border: '1px solid var(--border-subtle)',
              backgroundColor: 'var(--bg-surface)',
              display: 'inline-flex',
              alignItems: 'center',
              justifyContent: 'center',
              color: 'var(--text-primary)',
            }}
          >
            {isMobileMenuOpen ? <X size={17} /> : <Menu size={17} />}
          </button>
        </div>
      </div>

      {/* Animated Mobile Drawer */}
      <div className={`mobile-drawer mobile-menu-only ${isMobileMenuOpen ? 'is-open' : ''}`}>
        <div
          style={{
            padding: '12px 24px 22px',
            borderTop: '1px solid var(--border-subtle)',
            backgroundColor: 'var(--bg-surface)',
            display: 'flex',
            flexDirection: 'column',
            gap: '6px',
          }}
        >
          {NAV_LINKS.map((link) => (
            <button
              key={link.route}
              onClick={() => handleNav(link.route)}
              style={{
                textAlign: 'left',
                padding: '11px 14px',
                borderRadius: 'var(--radius-md)',
                fontSize: '0.94rem',
                fontWeight: currentRoute === link.route ? 600 : 500,
                color: currentRoute === link.route ? 'var(--primary)' : 'var(--text-primary)',
                backgroundColor:
                  currentRoute === link.route ? 'var(--primary-subtle)' : 'transparent',
              }}
            >
              {link.label}
            </button>
          ))}
          <div style={{ display: 'flex', gap: '8px', marginTop: '10px' }}>
            <button
              onClick={() => {
                setIsMobileMenuOpen(false);
                onOpenQrSimulator();
              }}
              className="btn-secondary"
              style={{ flex: 1, fontSize: '0.84rem' }}
            >
              <QrCode size={14} />
              <span>Simulator</span>
            </button>
            <a
              href={APP_APK_URL}
              target="_blank"
              rel="noopener noreferrer"
              className="btn-primary"
              style={{ flex: 1, fontSize: '0.84rem' }}
            >
              <Download size={14} />
              <span>App APK</span>
            </a>
          </div>
        </div>
      </div>
    </header>
  );
};
