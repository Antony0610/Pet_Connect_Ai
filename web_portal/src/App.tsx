import { Component, useState, useEffect, Suspense, lazy, type ReactNode } from 'react';
import { Navbar } from './components/Navbar';
import { Footer } from './components/Footer';
import { QrSimulatorModal } from './components/QrSimulatorModal';
import { isSupabaseConfigured } from './lib/supabase';

const HomePage = lazy(() =>
  import('./pages/HomePage').then((m) => ({ default: m.HomePage })),
);
const EmergencyPage = lazy(() =>
  import('./pages/EmergencyPage').then((m) => ({ default: m.EmergencyPage })),
);
const MissingPetsPage = lazy(() =>
  import('./pages/MissingPetsPage').then((m) => ({ default: m.MissingPetsPage })),
);
const AdoptionPage = lazy(() =>
  import('./pages/AdoptionPage').then((m) => ({ default: m.AdoptionPage })),
);
const VerifyPage = lazy(() =>
  import('./pages/VerifyPage').then((m) => ({ default: m.VerifyPage })),
);
const ResetPasswordPage = lazy(() =>
  import('./pages/ResetPasswordPage').then((m) => ({ default: m.ResetPasswordPage })),
);

type AppRoute =
  | 'home'
  | 'emergency'
  | 'missing'
  | 'adopt'
  | 'verify'
  | 'reset-password'
  | 'not-found';

function resolveRouteFromLocation(): AppRoute {
  if (typeof window === 'undefined') return 'home';
  const pathSegments = window.location.pathname
    .toLowerCase()
    .split('/')
    .filter(Boolean);
  const firstSegment = pathSegments[0] ?? '';
  const hash = window.location.hash.toLowerCase();
  const search = window.location.search.toLowerCase();

  if (
    hash.includes('type=recovery') ||
    search.includes('type=recovery') ||
    hash.includes('error_code=otp_expired') ||
    search.includes('error_code=otp_expired') ||
    (firstSegment === 'reset-password' && search.includes('code='))
  ) {
    return 'reset-password';
  }
  if (firstSegment === '') return 'home';
  if (firstSegment === 'emergency' || firstSegment === 'passport') return 'emergency';
  if (firstSegment === 'missing') return 'missing';
  if (firstSegment === 'adopt') return 'adopt';
  if (firstSegment === 'verify' || firstSegment === 'verify.html') return 'verify';
  if (firstSegment === 'reset-password') return 'reset-password';
  return 'not-found';
}

const ROUTE_TITLES: Record<AppRoute, string> = {
  home: 'PetConnect AI — Clinical Health & Recovery',
  emergency: 'Emergency Health Pass — PetConnect AI',
  missing: 'Lost Pet Radar — PetConnect AI',
  adopt: 'Adoption Directory — PetConnect AI',
  verify: 'Vaccine Registry Verification — PetConnect AI',
  'reset-password': 'Reset Password — PetConnect AI',
  'not-found': 'Page Not Found — PetConnect AI',
};

function RouteLoadingFallback() {
  return (
    <div className="page-shell" aria-busy="true" aria-label="Loading page">
      <div className="skeleton-shimmer" style={{ width: '160px', height: '18px', marginBottom: '18px' }} />
      <div className="skeleton-shimmer" style={{ width: '62%', height: '44px', marginBottom: '16px' }} />
      <div className="skeleton-shimmer" style={{ width: '48%', height: '18px', marginBottom: '32px' }} />
      <div className="card-grid-responsive">
        <div className="skeleton-shimmer" style={{ height: '180px', borderRadius: '16px' }} />
        <div className="skeleton-shimmer" style={{ height: '180px', borderRadius: '16px' }} />
      </div>
    </div>
  );
}

function ConfigurationNotice() {
  return (
    <div className="page-shell-narrow">
      <div className="glass-panel" style={{ padding: '32px' }}>
        <h1 style={{ fontSize: '1.5rem', fontWeight: 600, marginBottom: '12px' }}>
          Environment configuration required
        </h1>
        <p style={{ color: 'var(--text-secondary)', lineHeight: 1.6, marginBottom: '14px' }}>
          This deployment is missing required Supabase environment variables, so live data cannot load yet.
        </p>
        <p style={{ color: 'var(--text-secondary)', lineHeight: 1.6, fontSize: '0.92rem' }}>
          Add <code>VITE_SUPABASE_URL</code> and <code>VITE_SUPABASE_ANON_KEY</code> in{' '}
          <strong>Vercel Project Settings &rarr; Environment Variables</strong> (or{' '}
          <code>web_portal/.env</code> locally), then redeploy.
        </p>
      </div>
    </div>
  );
}

function NotFoundView({ navigate }: { navigate: (route: string) => void }) {
  return (
    <div className="page-shell-narrow" style={{ textAlign: 'center', paddingTop: '72px' }}>
      <span className="pill-badge amber" style={{ marginBottom: '16px' }}>
        404 · PAGE NOT FOUND
      </span>
      <h1 style={{ fontSize: 'clamp(1.9rem, 4vw, 2.6rem)', fontWeight: 500, marginBottom: '12px' }}>
        We couldn&apos;t find that page.
      </h1>
      <p style={{ color: 'var(--text-secondary)', maxWidth: '460px', margin: '0 auto 24px', lineHeight: 1.6 }}>
        Check the QR pass or URL you opened, or jump back to the PetConnect overview.
      </p>
      <div style={{ display: 'flex', gap: '10px', justifyContent: 'center', flexWrap: 'wrap' }}>
        <button type="button" className="btn-primary" onClick={() => navigate('home')}>
          Back to Overview
        </button>
        <button type="button" className="btn-secondary" onClick={() => navigate('emergency')}>
          Open Emergency Pass
        </button>
      </div>
    </div>
  );
}

interface ErrorBoundaryState {
  hasError: boolean;
}

class PageErrorBoundary extends Component<
  { children: ReactNode; onGoHome: () => void },
  ErrorBoundaryState
> {
  state: ErrorBoundaryState = { hasError: false };

  static getDerivedStateFromError(): ErrorBoundaryState {
    return { hasError: true };
  }

  componentDidCatch(error: Error) {
    console.error('PetConnect page render error:', error);
  }

  render() {
    if (this.state.hasError) {
      return (
        <div className="page-shell-narrow">
          <div className="glass-panel" style={{ padding: '32px', textAlign: 'center' }}>
            <h2 style={{ fontSize: '1.35rem', fontWeight: 600, marginBottom: '10px' }}>
              Something went wrong
            </h2>
            <p style={{ color: 'var(--text-secondary)', marginBottom: '18px' }}>
              Please refresh the page or return to the overview.
            </p>
            <div style={{ display: 'flex', gap: '10px', justifyContent: 'center', flexWrap: 'wrap' }}>
              <button
                type="button"
                className="btn-primary"
                onClick={() => window.location.reload()}
              >
                Reload page
              </button>
              <button
                type="button"
                className="btn-secondary"
                onClick={() => {
                  this.setState({ hasError: false });
                  this.props.onGoHome();
                }}
              >
                Return to Overview
              </button>
            </div>
          </div>
        </div>
      );
    }
    return this.props.children;
  }
}

export function App() {
  const [currentRoute, setCurrentRoute] = useState<AppRoute>(resolveRouteFromLocation);
  const [isQrModalOpen, setIsQrModalOpen] = useState(false);

  useEffect(() => {
    const handleLocationChange = () => {
      setCurrentRoute(resolveRouteFromLocation());
    };
    window.addEventListener('popstate', handleLocationChange);
    return () => window.removeEventListener('popstate', handleLocationChange);
  }, []);

  useEffect(() => {
    document.title = ROUTE_TITLES[currentRoute] ?? ROUTE_TITLES.home;
  }, [currentRoute]);

  const navigate = (route: string) => {
    let targetPath = '/';
    let nextRoute: AppRoute = 'home';

    if (route === 'emergency') {
      targetPath = '/emergency';
      nextRoute = 'emergency';
    } else if (route === 'missing') {
      targetPath = '/missing';
      nextRoute = 'missing';
    } else if (route === 'adopt') {
      targetPath = '/adopt';
      nextRoute = 'adopt';
    } else if (route === 'verify') {
      targetPath = '/verify';
      nextRoute = 'verify';
    } else if (route === 'reset-password') {
      targetPath = '/reset-password';
      nextRoute = 'reset-password';
    } else if (route.startsWith('/')) {
      window.history.pushState({}, '', route);
      setCurrentRoute(resolveRouteFromLocation());
      window.scrollTo({ top: 0, behavior: 'smooth' });
      return;
    }

    if (window.location.pathname === targetPath && !window.location.search && nextRoute === currentRoute) {
      window.scrollTo({ top: 0, behavior: 'smooth' });
      return;
    }

    setCurrentRoute(nextRoute);
    window.history.pushState({}, '', targetPath);
    window.scrollTo({ top: 0, behavior: 'smooth' });
  };

  const handleNavigateEmergency = (petId: string) => {
    setCurrentRoute('emergency');
    const isDemo = /^demo/i.test(petId);
    const query = isDemo
      ? `?id=${encodeURIComponent(petId)}&demo=true`
      : `?id=${encodeURIComponent(petId)}`;
    window.history.pushState({}, '', `/emergency${query}`);
    window.scrollTo({ top: 0, behavior: 'smooth' });
  };

  return (
    <div style={{ minHeight: '100vh', display: 'flex', flexDirection: 'column' }}>
      <a href="#main-content" className="skip-link">
        Skip to main content
      </a>

      <Navbar
        currentRoute={currentRoute}
        navigate={navigate}
        onOpenQrSimulator={() => setIsQrModalOpen(true)}
      />

      <main id="main-content" style={{ flex: 1 }}>
        {!isSupabaseConfigured ? (
          <ConfigurationNotice />
        ) : (
          <PageErrorBoundary onGoHome={() => navigate('home')}>
            <Suspense fallback={<RouteLoadingFallback />}>
              <div key={currentRoute} className="route-stage">
                {currentRoute === 'home' && (
                  <HomePage
                    navigate={navigate}
                    onOpenQrSimulator={() => setIsQrModalOpen(true)}
                  />
                )}
                {currentRoute === 'emergency' && (
                  <EmergencyPage navigate={navigate} />
                )}
                {currentRoute === 'missing' && (
                  <MissingPetsPage navigate={navigate} />
                )}
                {currentRoute === 'adopt' && (
                  <AdoptionPage navigate={navigate} />
                )}
                {currentRoute === 'verify' && (
                  <VerifyPage navigate={navigate} />
                )}
                {currentRoute === 'reset-password' && (
                  <ResetPasswordPage navigate={navigate} />
                )}
                {currentRoute === 'not-found' && (
                  <NotFoundView navigate={navigate} />
                )}
              </div>
            </Suspense>
          </PageErrorBoundary>
        )}
      </main>

      <Footer navigate={navigate} />

      <QrSimulatorModal
        isOpen={isQrModalOpen}
        onClose={() => setIsQrModalOpen(false)}
        onNavigateEmergency={handleNavigateEmergency}
      />
    </div>
  );
}
