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

function RouteLoadingFallback() {
  return (
    <div
      style={{
        display: 'flex',
        alignItems: 'center',
        justifyContent: 'center',
        padding: '96px 24px',
        color: 'var(--text-secondary)',
        fontSize: '0.95rem',
      }}
    >
      Loading PetConnect AI...
    </div>
  );
}

function ConfigurationNotice() {
  return (
    <div
      style={{
        maxWidth: '640px',
        margin: '72px auto',
        padding: '32px',
        borderRadius: '16px',
        backgroundColor: 'var(--bg-surface)',
        border: '1px solid var(--border-medium)',
        boxShadow: 'var(--shadow-md)',
      }}
    >
      <h1 style={{ fontSize: '1.5rem', fontWeight: 600, marginBottom: '12px' }}>
        Environment configuration required
      </h1>
      <p style={{ color: 'var(--text-secondary)', lineHeight: 1.6, marginBottom: '16px' }}>
        This deployment is missing required Supabase environment variables, so live data cannot load yet.
      </p>
      <p style={{ color: 'var(--text-secondary)', lineHeight: 1.6, fontSize: '0.92rem' }}>
        Add <code>VITE_SUPABASE_URL</code> and <code>VITE_SUPABASE_ANON_KEY</code> in{' '}
        <strong>Vercel Project Settings &rarr; Environment Variables</strong> (or{' '}
        <code>web_portal/.env</code> locally), then redeploy.
      </p>
    </div>
  );
}

interface ErrorBoundaryState {
  hasError: boolean;
}

class PageErrorBoundary extends Component<{ children: ReactNode }, ErrorBoundaryState> {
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
        <div
          style={{
            maxWidth: '600px',
            margin: '72px auto',
            padding: '28px',
            borderRadius: '16px',
            backgroundColor: 'var(--bg-surface)',
            border: '1px solid var(--border-medium)',
            textAlign: 'center',
          }}
        >
          <h2 style={{ fontSize: '1.35rem', marginBottom: '10px' }}>Something went wrong</h2>
          <p style={{ color: 'var(--text-secondary)', marginBottom: '18px' }}>
            Please refresh the page or return to the home view.
          </p>
          <button
            type="button"
            className="btn-primary"
            onClick={() => window.location.reload()}
          >
            Reload page
          </button>
        </div>
      );
    }
    return this.props.children;
  }
}

export function App() {
  const [currentRoute, setCurrentRoute] = useState<string>('home');
  const [isQrModalOpen, setIsQrModalOpen] = useState(false);

  // Initialize route from URL pathname / hash / search
  useEffect(() => {
    const handleLocationChange = () => {
      const pathSegments = window.location.pathname
        .toLowerCase()
        .split('/')
        .filter(Boolean);
      const firstSegment = pathSegments[0] ?? '';
      const hash = window.location.hash.toLowerCase();
      const search = window.location.search.toLowerCase();

      if (firstSegment === 'emergency' || firstSegment === 'passport') {
        setCurrentRoute('emergency');
      } else if (firstSegment === 'missing') {
        setCurrentRoute('missing');
      } else if (firstSegment === 'adopt') {
        setCurrentRoute('adopt');
      } else if (firstSegment === 'verify') {
        setCurrentRoute('verify');
      } else if (
        firstSegment === 'reset-password' ||
        hash.includes('type=recovery') ||
        search.includes('type=recovery')
      ) {
        setCurrentRoute('reset-password');
      } else {
        setCurrentRoute('home');
      }
    };

    handleLocationChange();
    window.addEventListener('popstate', handleLocationChange);
    return () => window.removeEventListener('popstate', handleLocationChange);
  }, []);

  const navigate = (route: string) => {
    setCurrentRoute(route);
    let targetPath = '/';
    if (route === 'emergency') targetPath = '/emergency';
    else if (route === 'missing') targetPath = '/missing';
    else if (route === 'adopt') targetPath = '/adopt';
    else if (route === 'verify') targetPath = '/verify';
    else if (route === 'reset-password') targetPath = '/reset-password';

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
      <Navbar
        currentRoute={currentRoute}
        navigate={navigate}
        onOpenQrSimulator={() => setIsQrModalOpen(true)}
      />

      <main style={{ flex: 1 }}>
        {!isSupabaseConfigured ? (
          <ConfigurationNotice />
        ) : (
          <PageErrorBoundary>
            <Suspense fallback={<RouteLoadingFallback />}>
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
