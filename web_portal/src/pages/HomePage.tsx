import React, { useState, useEffect } from 'react';
import {
  Download,
  ArrowRight,
  QrCode,
  MapPin,
  ArrowUpRight,
} from 'lucide-react';
import { supabase } from '../lib/supabase';
import {
  APP_APK_SIZE_LABEL,
  APP_APK_URL,
  APP_MIN_ANDROID,
  APP_VERSION,
} from '../lib/constants';
import { AdoptionListing } from '../types';
import { CompanionTagPreview } from '../components/CompanionTagPreview';
import { AppDownloadSection } from '../components/AppDownloadSection';
import {
  useInViewReveal,
  usePointerSheen,
  useRollingCount,
} from '../hooks/useMotion';

interface HomePageProps {
  navigate: (route: string) => void;
  onOpenQrSimulator: () => void;
}

const CAPABILITIES = [
  {
    index: '01',
    title: 'Emergency Health Pass',
    summary:
      'Scan any collar QR to surface critical drug allergies, chronic conditions, and guardian dispatch actions — backed by scoped RPC lookups without bulk PII exposure.',
    route: 'emergency',
    cta: 'Open Pass',
    tag: 'LIVE',
  },
  {
    index: '02',
    title: 'Immunization Registry',
    summary:
      'Verify rabies boosters, batch numbers, and administering clinics against the PetConnect database with server-computed SHA-256 record digests.',
    route: 'verify',
    cta: 'Verify Record',
    tag: 'VERIFIED',
  },
  {
    index: '03',
    title: 'Shelter Adoptions',
    summary:
      'Browse real adoptable companions synced straight from Supabase. Applications notify shelters inside the mobile app in real time.',
    route: 'adopt',
    cta: 'Browse Pets',
    tag: 'REALTIME',
  },
  {
    index: '04',
    title: 'Smart Collar & Lost Radar',
    summary:
      'Planned wearable pipeline targeting motion, rest, and geofence recovery via Seeed XIAO ESP32-C6 & LTE fallback. Currently in active R&D.',
    route: 'missing',
    cta: 'Lost Radar',
    tag: 'R&D',
  },
];

interface PortalStats {
  adoptions: number | null;
  lostAlerts: number | null;
  registeredPets: number | null;
  vaccines: number | null;
  hasAggregateRpc: boolean;
}

export const HomePage: React.FC<HomePageProps> = ({
  navigate,
  onOpenQrSimulator,
}) => {
  const [featuredAdoptions, setFeaturedAdoptions] = useState<AdoptionListing[]>([]);
  const [failedImages, setFailedImages] = useState<Record<string, boolean>>({});
  const [stats, setStats] = useState<PortalStats>({
    adoptions: null,
    lostAlerts: null,
    registeredPets: null,
    vaccines: null,
    hasAggregateRpc: false,
  });

  const [spotlightRef, spotlightVisible] = useInViewReveal<HTMLElement>();
  const [downloadRef, downloadVisible] = useInViewReveal<HTMLElement>();
  const [indexRef, indexVisible] = useInViewReveal<HTMLElement>();
  const [roadmapRef, roadmapVisible] = useInViewReveal<HTMLElement>();
  const handleSheen = usePointerSheen();

  const animatedAdoptions = useRollingCount(stats.adoptions, 700, 'home-adoptions');
  const animatedLostAlerts = useRollingCount(stats.lostAlerts, 700, 'home-lost');
  const animatedPets = useRollingCount(stats.registeredPets, 700, 'home-pets');
  const animatedVaccines = useRollingCount(stats.vaccines, 700, 'home-vaccines');

  useEffect(() => {
    let active = true;
    async function loadHomeData() {
      try {
        const [adoptRes, rpcStatsRes] = await Promise.all([
          supabase
            .from('adoption_listings')
            .select('*')
            .eq('status', 'active')
            .order('created_at', { ascending: false })
            .limit(3),
          supabase.rpc('get_public_portal_stats'),
        ]);

        if (!active) return;

        if (adoptRes.data && adoptRes.data.length > 0) {
          setFeaturedAdoptions(adoptRes.data);
        }

        if (!rpcStatsRes.error && rpcStatsRes.data && typeof rpcStatsRes.data === 'object') {
          const d = rpcStatsRes.data as Record<string, unknown>;
          setStats({
            adoptions: Number(d.active_adoptions ?? 0),
            lostAlerts: Number(d.active_lost_alerts ?? 0),
            registeredPets: Number(d.registered_pets ?? 0),
            vaccines: Number(d.logged_vaccinations ?? 0),
            hasAggregateRpc: true,
          });
          return;
        }

        // Graceful fallback before the aggregate RPC migration is applied:
        // only show genuinely public counts (never falsely display RLS-masked 0s).
        const [adoptCountRes, lostCountRes] = await Promise.all([
          supabase
            .from('adoption_listings')
            .select('*', { count: 'exact', head: true })
            .eq('status', 'active'),
          supabase
            .from('lost_pet_alerts')
            .select('*', { count: 'exact', head: true })
            .in('alert_status', ['ACTIVE', 'active']),
        ]);

        if (!active) return;
        setStats({
          adoptions: adoptCountRes.error ? null : (adoptCountRes.count ?? 0),
          lostAlerts: lostCountRes.error ? null : (lostCountRes.count ?? 0),
          registeredPets: null,
          vaccines: null,
          hasAggregateRpc: false,
        });
      } catch (err) {
        console.warn('Unable to fetch live portal summary metrics:', err);
      }
    }

    loadHomeData();
    return () => {
      active = false;
    };
  }, []);

  const renderMetric = (value: number | null, label: string) => (
    <div>
      {value === null ? (
        <div
          className="skeleton-shimmer"
          style={{ width: '52px', height: '28px', marginBottom: '6px' }}
        />
      ) : (
        <div
          className="tabular"
          style={{
            fontFamily: 'var(--font-mono)',
            fontSize: 'clamp(1.35rem, 2.5vw, 1.6rem)',
            fontWeight: 600,
            color: 'var(--text-primary)',
            lineHeight: 1.15,
          }}
        >
          {value}
        </div>
      )}
      <div
        style={{
          fontSize: '0.78rem',
          color: 'var(--text-muted)',
          marginTop: '3px',
        }}
      >
        {label}
      </div>
    </div>
  );

  return (
    <div className="page-shell">
      {/* Asymmetric Editorial Split Hero */}
      <section
        className="hero-split"
        style={{ marginBottom: 'clamp(42px, 5vw, 60px)' }}
      >
        <div>
          <div
            className="animate-slide-up"
            style={{
              display: 'inline-flex',
              alignItems: 'center',
              flexWrap: 'wrap',
              gap: '10px',
              marginBottom: '18px',
            }}
          >
            <span className="eyebrow-mono">
              FIELD RELEASE · {APP_VERSION.toUpperCase()}
            </span>
            <span
              aria-hidden="true"
              style={{
                width: '18px',
                height: '1px',
                backgroundColor: 'var(--border-medium)',
              }}
            />
            <span className="eyebrow-mono" style={{ color: 'var(--primary)' }}>
              CLINICAL SUITE
            </span>
          </div>

          <h1
            className="animate-slide-up"
            style={{
              fontSize: 'clamp(2.35rem, 5vw, 4rem)',
              fontWeight: 500,
              letterSpacing: '-0.036em',
              lineHeight: 1.05,
              marginBottom: '18px',
              animationDelay: '50ms',
            }}
          >
            Quiet precision for every companion&apos;s care &amp; recovery.
          </h1>

          <p
            className="animate-slide-up"
            style={{
              fontSize: 'clamp(0.98rem, 1.35vw, 1.1rem)',
              lineHeight: 1.6,
              color: 'var(--text-secondary)',
              maxWidth: '550px',
              marginBottom: '26px',
              animationDelay: '100ms',
            }}
          >
            Medical emergency passes, verifiable vaccination certificates, live shelter adoptions, and lost-pet recovery — paired with the full PetConnect AI Android app.
          </p>

          <div
            className="animate-slide-up"
            style={{
              display: 'flex',
              flexWrap: 'wrap',
              gap: '10px',
              alignItems: 'center',
              animationDelay: '150ms',
            }}
          >
            <a
              href={APP_APK_URL}
              target="_blank"
              rel="noopener noreferrer"
              className="btn-primary"
            >
              <Download size={16} />
              <span>Download Android APK</span>
            </a>

            <button
              type="button"
              onClick={() => {
                document.getElementById('download')?.scrollIntoView({ behavior: 'smooth' });
              }}
              className="btn-secondary"
            >
              <span>Explore App Features</span>
              <ArrowRight size={15} />
            </button>

            <button
              type="button"
              onClick={onOpenQrSimulator}
              className="btn-secondary"
            >
              <QrCode size={15} />
              <span>Simulate Tag</span>
            </button>
          </div>

          <div
            className="animate-fade-in"
            style={{
              marginTop: '12px',
              fontSize: '0.76rem',
              fontFamily: 'var(--font-mono)',
              color: 'var(--text-muted)',
              animationDelay: '200ms',
            }}
          >
            {APP_VERSION} · {APP_APK_SIZE_LABEL} · {APP_MIN_ANDROID} · Google Play coming soon
          </div>

          {/* Live Metrics (honest public counts; aggregate RPC unlocks pets & vaccines) */}
          <div
            className="metrics-strip animate-fade-in"
            style={{
              marginTop: '30px',
              paddingTop: '22px',
              borderTop: '1px solid var(--border-subtle)',
              maxWidth: '520px',
              animationDelay: '240ms',
            }}
          >
            {renderMetric(animatedAdoptions, 'Adoption listings')}
            {stats.hasAggregateRpc
              ? renderMetric(animatedPets, 'Registered pets')
              : renderMetric(animatedLostAlerts, 'Active lost alerts')}
            {stats.hasAggregateRpc
              ? renderMetric(animatedVaccines, 'Logged vaccines')
              : (
                <div>
                  <div
                    className="tabular"
                    style={{
                      fontFamily: 'var(--font-mono)',
                      fontSize: 'clamp(1.35rem, 2.5vw, 1.6rem)',
                      fontWeight: 600,
                      color: 'var(--text-primary)',
                      lineHeight: 1.15,
                    }}
                  >
                    4
                  </div>
                  <div
                    style={{
                      fontSize: '0.78rem',
                      color: 'var(--text-muted)',
                      marginTop: '3px',
                    }}
                  >
                    App portals
                  </div>
                </div>
              )}
          </div>
        </div>

        <CompanionTagPreview onOpenQrSimulator={onOpenQrSimulator} />
      </section>

      {/* Featured Real Adoptions Spotlight (fixed callback-ref observer!) */}
      {featuredAdoptions.length > 0 && (
        <section
          ref={spotlightRef}
          className={`reveal ${spotlightVisible ? 'is-visible' : ''}`}
          style={{ marginBottom: 'clamp(42px, 5vw, 60px)' }}
        >
          <div
            style={{
              display: 'flex',
              justifyContent: 'space-between',
              alignItems: 'flex-end',
              flexWrap: 'wrap',
              gap: '14px',
              marginBottom: '20px',
            }}
          >
            <div>
              <span className="eyebrow-mono" style={{ marginBottom: '6px' }}>
                <span className="live-beacon" aria-hidden="true" />
                <span>DATABASE SPOTLIGHT</span>
              </span>
              <h2 style={{ fontSize: 'clamp(1.55rem, 3vw, 2.15rem)', fontWeight: 500 }}>
                Companions awaiting homes
              </h2>
            </div>

            <button
              type="button"
              onClick={() => navigate('adopt')}
              className="btn-secondary"
              style={{ minHeight: '38px', padding: '7px 14px', fontSize: '0.84rem' }}
            >
              <span>View all listings</span>
              <ArrowRight size={14} />
            </button>
          </div>

          <div
            style={{
              display: 'grid',
              gridTemplateColumns: 'repeat(auto-fit, minmax(min(100%, 270px), 1fr))',
              gap: '16px',
            }}
          >
            {featuredAdoptions.map((pet) => {
              const photo = pet.image_url || (pet.images && pet.images[0]) || '';
              const showPhoto =
                typeof photo === 'string' &&
                /^https?:\/\//i.test(photo) &&
                !failedImages[pet.id];

              return (
                <button
                  key={pet.id}
                  type="button"
                  className="dossier-card"
                  onMouseMove={handleSheen}
                  onClick={() => navigate(`/adopt/${pet.id}`)}
                  style={{
                    padding: '14px',
                    display: 'flex',
                    gap: '14px',
                    alignItems: 'center',
                    textAlign: 'left',
                    width: '100%',
                  }}
                >
                  <div
                    style={{
                      width: '76px',
                      height: '76px',
                      borderRadius: 'var(--radius-md)',
                      overflow: 'hidden',
                      flexShrink: 0,
                      backgroundColor: 'var(--bg-inset)',
                    }}
                  >
                    {showPhoto ? (
                      <img
                        src={photo}
                        alt={pet.name}
                        onError={() =>
                          setFailedImages((prev) => ({ ...prev, [pet.id]: true }))
                        }
                        style={{
                          width: '100%',
                          height: '100%',
                          objectFit: 'cover',
                        }}
                      />
                    ) : (
                      <div
                        aria-hidden="true"
                        style={{
                          width: '100%',
                          height: '100%',
                          display: 'flex',
                          alignItems: 'center',
                          justifyContent: 'center',
                          fontSize: '1.5rem',
                          fontWeight: 600,
                          color: 'var(--text-muted)',
                        }}
                      >
                        {(pet.name || '?').slice(0, 1).toUpperCase()}
                      </div>
                    )}
                  </div>
                  <div style={{ flex: 1, minWidth: 0 }}>
                    <div
                      style={{
                        display: 'flex',
                        justifyContent: 'space-between',
                        alignItems: 'baseline',
                        gap: '8px',
                      }}
                    >
                      <h3 style={{ fontSize: '1.15rem', fontWeight: 500 }}>
                        {pet.name}
                      </h3>
                      <span className="eyebrow-mono" style={{ fontSize: '0.66rem', flexShrink: 0 }}>
                        {pet.age || 'Adult'}
                      </span>
                    </div>
                    <div
                      style={{
                        fontSize: '0.84rem',
                        color: 'var(--text-secondary)',
                        marginTop: '2px',
                        overflow: 'hidden',
                        textOverflow: 'ellipsis',
                        whiteSpace: 'nowrap',
                      }}
                    >
                      {pet.breed}
                    </div>
                    <div
                      style={{
                        display: 'flex',
                        alignItems: 'center',
                        gap: '5px',
                        fontSize: '0.78rem',
                        color: 'var(--text-muted)',
                        marginTop: '6px',
                      }}
                    >
                      <MapPin size={12} color="var(--primary)" aria-hidden="true" />
                      <span
                        style={{
                          overflow: 'hidden',
                          textOverflow: 'ellipsis',
                          whiteSpace: 'nowrap',
                        }}
                      >
                        {pet.location || 'Kerala'}
                      </span>
                    </div>
                  </div>
                </button>
              );
            })}
          </div>
        </section>
      )}

      {/* Editorial Numbered Index */}
      <section
        ref={indexRef}
        className={`reveal ${indexVisible ? 'is-visible' : ''}`}
        style={{ marginBottom: 'clamp(42px, 5vw, 60px)' }}
      >
        <div style={{ marginBottom: '18px' }}>
          <span className="eyebrow-mono" style={{ marginBottom: '6px' }}>
            SYSTEM INDEX
          </span>
          <h2 style={{ fontSize: 'clamp(1.55rem, 3vw, 2.15rem)', fontWeight: 500 }}>
            Four pillars of companion safety
          </h2>
        </div>

        <div>
          {CAPABILITIES.map((item) => (
            <button
              key={item.index}
              type="button"
              className="section-index-row"
              onClick={() => navigate(item.route)}
            >
              <span
                className="tabular"
                style={{
                  fontFamily: 'var(--font-mono)',
                  fontSize: '0.82rem',
                  color: 'var(--text-muted)',
                  fontWeight: 600,
                }}
              >
                {item.index}
              </span>

              <div>
                <div
                  style={{
                    display: 'flex',
                    alignItems: 'center',
                    gap: '10px',
                    flexWrap: 'wrap',
                    marginBottom: '5px',
                  }}
                >
                  <h3 style={{ fontSize: '1.28rem', fontWeight: 500 }}>
                    {item.title}
                  </h3>
                  <span
                    className={`pill-badge ${item.tag === 'R&D' ? 'amber' : 'success'}`}
                  >
                    {item.tag}
                  </span>
                </div>
                <p
                  style={{
                    color: 'var(--text-secondary)',
                    fontSize: '0.92rem',
                    lineHeight: 1.58,
                    maxWidth: '640px',
                  }}
                >
                  {item.summary}
                </p>
              </div>

              <span
                className="section-index-cta"
                style={{
                  display: 'inline-flex',
                  alignItems: 'center',
                  gap: '6px',
                  fontSize: '0.84rem',
                  fontWeight: 600,
                  color: 'var(--primary)',
                  whiteSpace: 'nowrap',
                }}
              >
                <span>{item.cta}</span>
                <ArrowUpRight size={15} aria-hidden="true" />
              </span>
            </button>
          ))}
        </div>
      </section>

      {/* Mobile App Showcase & Download Section */}
      <section
        id="download"
        ref={downloadRef}
        className={`reveal ${downloadVisible ? 'is-visible' : ''}`}
        style={{ marginBottom: 'clamp(40px, 5vw, 56px)' }}
      >
        <AppDownloadSection />
      </section>

      {/* Honest R&D Hardware Spec Strip */}
      <section
        ref={roadmapRef}
        className={`reveal ${roadmapVisible ? 'is-visible' : ''}`}
      >
        <div
          className="dossier-card"
          onMouseMove={handleSheen}
          style={{ padding: 'clamp(20px, 3vw, 26px)' }}
        >
          <div
            style={{
              display: 'flex',
              alignItems: 'center',
              justifyContent: 'space-between',
              flexWrap: 'wrap',
              gap: '10px',
              marginBottom: '16px',
            }}
          >
            <div>
              <h3 style={{ fontSize: '1.25rem', fontWeight: 500, marginBottom: '3px' }}>
                Wearable Collar Prototype Specification
              </h3>
              <p style={{ color: 'var(--text-muted)', fontSize: '0.85rem' }}>
                Transparent engineering status for the companion hardware track.
              </p>
            </div>
            <span className="pill-badge amber">ACTIVE R&amp;D</span>
          </div>

          <div
            style={{
              display: 'grid',
              gridTemplateColumns: 'repeat(auto-fit, minmax(min(100%, 200px), 1fr))',
              gap: '12px',
            }}
          >
            {[
              { label: 'MCU / BLE NODE', value: 'Seeed XIAO ESP32-C6' },
              { label: 'CELLULAR / GNSS', value: 'ADIY EC200U-CN LTE' },
              { label: 'SENSING TARGET', value: 'Motion, Rest & Geofence' },
              { label: 'APP SYNC', value: 'Supabase Realtime + BLE' },
            ].map((spec) => (
              <div
                key={spec.label}
                style={{
                  padding: '13px 15px',
                  borderRadius: 'var(--radius-md)',
                  backgroundColor: 'var(--bg-inset)',
                  border: '1px solid var(--border-subtle)',
                }}
              >
                <div className="eyebrow-mono" style={{ fontSize: '0.66rem' }}>
                  {spec.label}
                </div>
                <div
                  style={{
                    fontWeight: 600,
                    fontSize: '0.9rem',
                    marginTop: '4px',
                    color: 'var(--text-primary)',
                  }}
                >
                  {spec.value}
                </div>
              </div>
            ))}
          </div>
        </div>
      </section>
    </div>
  );
};
