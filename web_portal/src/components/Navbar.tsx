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

function readInitialTheme(): 'light' | 'dark' {
  if (typeof document === 'undefined') return 'light';
  return document.documentElement.getAttribute('data-theme') === 'dark'
    ? 'dark'
    : 'light';
}

export const Navbar: React.FC<NavbarProps> = ({
  currentRoute,
  navigate,
  onOpenQrSimulator,
}) => {
  const [theme, setTheme] = useState<'light' | 'dark'>(readInitialTheme);
  const [isMobileMenuOpen, setIsMobileMenuOpen] = useState(false);
  const [scrolled, setScrolled] = useState(false);

  const trackRef = useRef<HTMLDivElement>(null);
  const itemRefs = useRef<Record<string, HTMLButtonElement | null>>({});
  const [sliderStyle, setSliderStyle] = useState<{
    left: number;
    width: number;
    ready: boolean;
  }>({
    left: 0,
    width: 0,
    ready: false,
  });

  useEffect(() => {
    const syncTheme = () => {
      const current = readInitialTheme();
      setTheme(current);
      document.documentElement.style.colorScheme = current;
    };
    syncTheme();
  }, []);

  useEffect(() => {
    const onScroll = () => setScrolled(window.scrollY > 12);
    const onPopState = () => setIsMobileMenuOpen(false);
    window.addEventListener('scroll', onScroll, { passive: true });
    window.addEventListener('popstate', onPopState);
    onScroll();
    return () => {
      window.removeEventListener('scroll', onScroll);
      window.removeEventListener('popstate', onPopState);
    };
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

    let resizeObserver: ResizeObserver | null = null;
    if (typeof ResizeObserver !== 'undefined' && trackRef.current) {
      resizeObserver = new ResizeObserver(updateSlider);
      resizeObserver.observe(trackRef.current);
    }

    let cancelled = false;
    if (document.fonts?.ready) {
      document.fonts.ready.then(() => {
        if (!cancelled) updateSlider();
      });
    }

    return () => {
      cancelled = true;
      window.removeEventListener('resize', updateSlider);
      resizeObserver?.disconnect();
    };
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
    document.documentElement.style.colorScheme = next;
    document.querySelectorAll('meta[name="theme-color"]').forEach((meta) => {
      meta.setAttribute('content', next === 'dark' ? '#0E1210' : '#F6F3EC');
    });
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
          height: '66px',
          display: 'flex',
          alignItems: 'center',
          justifyContent: 'space-between',
          gap: '14px',
        }}
      >
        <button
          type="button"
          onClick={() => handleNav('home')}
          aria-label="PetConnect Home"
          style={{ display: 'flex', alignItems: 'center', flexShrink: 0 }}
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
              aria-hidden="true"
              className="nav-pill-slider"
              style={{
                width: `${sliderStyle.width}px`,
                transform: `translateX(${sliderStyle.left}px)`,
              }}
            />
          )}
          {NAV_LINKS.map((link) => (
            <button
              type="button"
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
        <div style={{ display: 'flex', alignItems: 'center', gap: '8px', flexShrink: 0 }}>
          <button
            type="button"
            onClick={onOpenQrSimulator}
            aria-label="Open Tag Simulator"
            title="Test Interactive Collar Tag Simulator"
            className="icon-btn-circle desktop-nav-only"
          >
            <QrCode size={16} />
          </button>

          <a
            href={APP_APK_URL}
            target="_blank"
            rel="noopener noreferrer"
            className="btn-primary desktop-nav-only"
            style={{
              minHeight: '38px',
              padding: '7px 14px',
              fontSize: '0.82rem',
              whiteSpace: 'nowrap',
            }}
          >
            <Download size={14} />
            <span>Get App</span>
          </a>

          <button
            type="button"
            onClick={toggleTheme}
            aria-label={`Switch to ${theme === 'light' ? 'dark' : 'light'} theme`}
            title={`Switch to ${theme === 'light' ? 'Obsidian Pine (Dark)' : 'Warm Bone (Light)'}`}
            className="icon-btn-circle"
          >
            <span key={theme} className="theme-icon-swap">
              {theme === 'light' ? <Moon size={16} /> : <Sun size={16} />}
            </span>
          </button>

          <button
            type="button"
            className="icon-btn-circle mobile-menu-only"
            onClick={() => setIsMobileMenuOpen((v) => !v)}
            aria-label="Toggle navigation menu"
            aria-expanded={isMobileMenuOpen}
            aria-controls="mobile-nav-drawer"
          >
            {isMobileMenuOpen ? <X size={18} /> : <Menu size={18} />}
          </button>
        </div>
      </div>

      {/* Animated Mobile Drawer (hidden & non-focusable when closed) */}
      <div
        id="mobile-nav-drawer"
        aria-hidden={!isMobileMenuOpen}
        inert={!isMobileMenuOpen}
        className={`mobile-drawer mobile-menu-only ${isMobileMenuOpen ? 'is-open' : ''}`}
      >
        <div
          style={{
            padding: '12px 20px 20px',
            borderTop: '1px solid var(--border-subtle)',
            backgroundColor: 'var(--bg-surface)',
            display: 'flex',
            flexDirection: 'column',
            gap: '6px',
          }}
        >
          {NAV_LINKS.map((link) => (
            <button
              type="button"
              key={link.route}
              onClick={() => handleNav(link.route)}
              aria-current={currentRoute === link.route ? 'page' : undefined}
              style={{
                textAlign: 'left',
                padding: '12px 14px',
                minHeight: '44px',
                borderRadius: 'var(--radius-md)',
                fontSize: '0.94rem',
                fontWeight: currentRoute === link.route ? 600 : 500,
                color:
                  currentRoute === link.route
                    ? 'var(--primary)'
                    : 'var(--text-primary)',
                backgroundColor:
                  currentRoute === link.route
                    ? 'var(--primary-subtle)'
                    : 'transparent',
              }}
            >
              {link.label}
            </button>
          ))}
          <div style={{ display: 'flex', gap: '8px', marginTop: '10px', flexWrap: 'wrap' }}>
            <button
              type="button"
              onClick={() => {
                setIsMobileMenuOpen(false);
                onOpenQrSimulator();
              }}
              className="btn-secondary"
              style={{ flex: '1 1 130px', fontSize: '0.84rem' }}
            >
              <QrCode size={14} />
              <span>Simulator</span>
            </button>
            <a
              href={APP_APK_URL}
              target="_blank"
              rel="noopener noreferrer"
              className="btn-primary"
              style={{ flex: '1 1 130px', fontSize: '0.84rem' }}
            >
              <Download size={14} />
              <span>Get App</span>
            </a>
          </div>
        </div>
      </div>
    </header>
  );
};
