import React, { useState, useEffect, Suspense, lazy } from 'react';
import { Navbar } from './components/Navbar';
import { Footer } from './components/Footer';
import { QrSimulatorModal } from './components/QrSimulatorModal';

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

export function App() {
  const [currentRoute, setCurrentRoute] = useState<string>('home');
  const [isQrModalOpen, setIsQrModalOpen] = useState(false);

  // Initialize route from URL pathname / hash / search
  useEffect(() => {
    const handleLocationChange = () => {
      const path = window.location.pathname.toLowerCase();
      const hash = window.location.hash.toLowerCase();
      const search = window.location.search.toLowerCase();

      if (path.includes('/emergency') || path.includes('/passport') || hash.includes('emergency')) {
        setCurrentRoute('emergency');
      } else if (path.includes('/missing') || hash.includes('missing')) {
        setCurrentRoute('missing');
      } else if (path.includes('/adopt') || hash.includes('adopt')) {
        setCurrentRoute('adopt');
      } else if (path.includes('/verify') || hash.includes('verify')) {
        setCurrentRoute('verify');
      } else if (
        path.includes('/reset-password') ||
        hash.includes('recovery') ||
        hash.includes('type=recovery') ||
        search.includes('type=recovery') ||
        hash.includes('access_token')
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
