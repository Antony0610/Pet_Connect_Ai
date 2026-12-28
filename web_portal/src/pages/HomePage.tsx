import React, { useState, useEffect } from 'react';
import {
  Download,
  ArrowRight,
  QrCode,
  MapPin,
  ArrowUpRight,
} from 'lucide-react';
import { supabase } from '../lib/supabase';
import { APP_APK_URL, APP_VERSION } from '../lib/constants';
import { AdoptionListing } from '../types';
import { CompanionTagPreview } from '../components/CompanionTagPreview';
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

export const HomePage: React.FC<HomePageProps> = ({
  navigate,
  onOpenQrSimulator,
}) => {
  const [featuredAdoptions, setFeaturedAdoptions] = useState<AdoptionListing[]>([]);
  const [dbStats, setDbStats] = useState<{
    adoptions: number | null;
    registeredPets: number | null;
    vaccines: number | null;
  }>({ adoptions: null, registeredPets: null, vaccines: null });

  const [spotlightRef, spotlightVisible] = useInViewReveal<HTMLElement>();
  const [indexRef, indexVisible] = useInViewReveal<HTMLElement>();
  const [roadmapRef, roadmapVisible] = useInViewReveal<HTMLElement>();
  const handleSheen = usePointerSheen();

  const animatedAdoptions = useRollingCount(dbStats.adoptions);
  const animatedPets = useRollingCount(dbStats.registeredPets);
  const animatedVaccines = useRollingCount(dbStats.vaccines);

  useEffect(() => {
    let active = true;
    async function loadHomeData() {
      try {
        const [adoptRes, adoptCountRes, petCountRes, vacCountRes] =
          await Promise.all([
            supabase
              .from('adoption_listings')
              .select('*')
              .eq('status', 'active')
              .limit(3),
            supabase
              .from('adoption_listings')
              .select('*', { count: 'exact', head: true })
              .eq('status', 'active'),
            supabase.from('pets').select('*', { count: 'exact', head: true }),
            supabase
              .from('vaccinations')
              .select('*', { count: 'exact', head: true }),
          ]);

        if (!active) return;

        if (adoptRes.data && adoptRes.data.length > 0) {
          setFeaturedAdoptions(adoptRes.data);
        }

        setDbStats({
          adoptions: adoptCountRes.error ? null : (adoptCountRes.count ?? 0),
          registeredPets: petCountRes.error ? null : (petCountRes.count ?? 0),
          vaccines: vacCountRes.error ? null : (vacCountRes.count ?? 0),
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
          style={{ width: '56px', height: '30px', marginBottom: '6px' }}
        />
      ) : (
        <div
          className="tabular"
          style={{
            fontFamily: 'var(--font-mono)',
            fontSize: '1.65rem',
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
          marginTop: '4px',
        }}
      >
        {label}
      </div>
    </div>
  );

  return (
    <div style={{ maxWidth: '1240px', margin: '0 auto', padding: '56px 24px 96px' }}>
      {/* Asymmetric Editorial Split Hero */}
      <section className="hero-split" style={{ marginBottom: '88px' }}>
        <div>
          <div
            className="animate-slide-up"
            style={{
              display: 'inline-flex',
              alignItems: 'center',
              gap: '10px',
              marginBottom: '22px',
            }}
          >
            <span className="eyebrow-mono">
              FIELD RELEASE · {APP_VERSION.toUpperCase()}
            </span>
            <span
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
              fontSize: 'clamp(2.55rem, 5.1vw, 4.3rem)',
              fontWeight: 500,
              letterSpacing: '-0.036em',
              lineHeight: 1.04,
              marginBottom: '24px',
              animationDelay: '60ms',
            }}
          >
            Quiet precision for every companion’s care &amp; recovery.
          </h1>

          <p
            className="animate-slide-up"
            style={{
              fontSize: 'clamp(1rem, 1.4vw, 1.14rem)',
              lineHeight: 1.65,
              color: 'var(--text-secondary)',
              maxWidth: '560px',
              marginBottom: '34px',
              animationDelay: '120ms',
            }}
          >
            Medical emergency passes, verifiable vaccination certificates, live shelter adoptions, and lost-pet recovery — unified in one calm companion workspace.
          </p>

          <div
            className="animate-slide-up"
            style={{
              display: 'flex',
              flexWrap: 'wrap',
              gap: '12px',
              alignItems: 'center',
              animationDelay: '180ms',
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

            <button onClick={onOpenQrSimulator} className="btn-secondary">
              <QrCode size={16} />
              <span>Simulate Collar Tag</span>
            </button>
          </div>

          {/* Live Supabase Metric Counters (no hardcoded fake initial values) */}
          <div
            className="animate-fade-in"
            style={{
              display: 'grid',
              gridTemplateColumns: 'repeat(3, minmax(0, 1fr))',
              gap: '24px',
              marginTop: '48px',
              paddingTop: '28px',
              borderTop: '1px solid var(--border-subtle)',
              maxWidth: '520px',
              animationDelay: '260ms',
            }}
          >
            {renderMetric(animatedAdoptions, 'Adoption listings')}
            {renderMetric(animatedPets, 'Registered pets')}
            {renderMetric(animatedVaccines, 'Logged vaccines')}
          </div>
        </div>

        {/* Interactive Companion Tag & Lost Radar Preview Card */}
        <CompanionTagPreview onOpenQrSimulator={onOpenQrSimulator} />
      </section>

      {/* Featured Real Adoptions Spotlight */}
      {featuredAdoptions.length > 0 && (
        <section
          ref={spotlightRef}
          className={`reveal ${spotlightVisible ? 'is-visible' : ''}`}
          style={{ marginBottom: '88px' }}
        >
          <div
            style={{
              display: 'flex',
              justifyContent: 'space-between',
              alignItems: 'flex-end',
              flexWrap: 'wrap',
              gap: '16px',
              marginBottom: '28px',
            }}
          >
            <div>
              <span className="eyebrow-mono" style={{ marginBottom: '8px' }}>
                <span className="live-beacon" />
                <span>DATABASE SPOTLIGHT</span>
              </span>
              <h2 style={{ fontSize: 'clamp(1.7rem, 3vw, 2.3rem)', fontWeight: 500 }}>
                Companions awaiting homes
              </h2>
            </div>

            <button
              onClick={() => navigate('adopt')}
              className="btn-secondary"
              style={{ padding: '8px 16px', fontSize: '0.84rem' }}
            >
              <span>View all listings</span>
              <ArrowRight size={14} />
            </button>
          </div>

          <div
            style={{
              display: 'grid',
              gridTemplateColumns: 'repeat(auto-fit, minmax(300px, 1fr))',
              gap: '20px',
            }}
          >
            {featuredAdoptions.map((pet, idx) => (
              <div
                key={pet.id}
                className="dossier-card"
                onMouseMove={handleSheen}
                onClick={() => navigate('adopt')}
                style={{
                  padding: '16px',
                  display: 'flex',
                  gap: '16px',
                  alignItems: 'center',
                  cursor: 'pointer',
                  transitionDelay: `${idx * 45}ms`,
                }}
              >
                <div
                  style={{
                    width: '82px',
                    height: '82px',
                    borderRadius: 'var(--radius-md)',
                    overflow: 'hidden',
                    flexShrink: 0,
                    backgroundColor: 'var(--bg-inset)',
                  }}
                >
                  {pet.image_url || (pet.images && pet.images[0]) ? (
                    <img
                      src={pet.image_url || pet.images![0]}
                      alt={pet.name}
                      style={{
                        width: '100%',
                        height: '100%',
                        objectFit: 'cover',
                        transition: 'transform 0.55s var(--ease-editorial)',
                      }}
                      onMouseEnter={(e) => {
                        e.currentTarget.style.transform = 'scale(1.07)';
                      }}
                      onMouseLeave={(e) => {
                        e.currentTarget.style.transform = 'scale(1)';
                      }}
                      onError={(e) => {
                        e.currentTarget.style.display = 'none';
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
                        fontSize: '1.6rem',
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
                    <h3 style={{ fontSize: '1.2rem', fontWeight: 500 }}>
                      {pet.name}
                    </h3>
                    <span className="eyebrow-mono" style={{ fontSize: '0.68rem' }}>
                      {pet.age || 'Adult'}
                    </span>
                  </div>
                  <div
                    style={{
                      fontSize: '0.84rem',
                      color: 'var(--text-secondary)',
                      marginTop: '2px',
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
                    <MapPin size={12} color="var(--primary)" />
                    <span style={{ overflow: 'hidden', textOverflow: 'ellipsis', whiteSpace: 'nowrap' }}>
                      {pet.location || 'Kerala'}
                    </span>
                  </div>
                </div>
              </div>
            ))}
          </div>
        </section>
      )}

      {/* Editorial Numbered Index (replaces generic 3-box SaaS icon grid) */}
      <section
        ref={indexRef}
        className={`reveal ${indexVisible ? 'is-visible' : ''}`}
        style={{ marginBottom: '80px' }}
      >
        <div style={{ marginBottom: '26px' }}>
          <span className="eyebrow-mono" style={{ marginBottom: '8px' }}>
            SYSTEM INDEX
          </span>
          <h2 style={{ fontSize: 'clamp(1.7rem, 3vw, 2.3rem)', fontWeight: 500 }}>
            Four pillars of companion safety
          </h2>
        </div>

        <div>
          {CAPABILITIES.map((item) => (
            <div
              key={item.index}
              className="section-index-row"
              onClick={() => navigate(item.route)}
              style={{ cursor: 'pointer' }}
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
                    marginBottom: '6px',
                  }}
                >
                  <h3 style={{ fontSize: '1.35rem', fontWeight: 500 }}>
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
                    lineHeight: 1.62,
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
                <ArrowUpRight size={15} />
              </span>
            </div>
          ))}
        </div>
      </section>

      {/* Honest R&D Hardware Spec Strip */}
      <section
        ref={roadmapRef}
        className={`reveal ${roadmapVisible ? 'is-visible' : ''}`}
      >
        <div
          className="dossier-card"
          onMouseMove={handleSheen}
          style={{ padding: '28px' }}
        >
          <div
            style={{
              display: 'flex',
              alignItems: 'center',
              justifyContent: 'space-between',
              flexWrap: 'wrap',
              gap: '12px',
              marginBottom: '18px',
            }}
          >
            <div>
              <h3 style={{ fontSize: '1.3rem', fontWeight: 500, marginBottom: '4px' }}>
                Wearable Collar Prototype Specification
              </h3>
              <p style={{ color: 'var(--text-muted)', fontSize: '0.86rem' }}>
                Transparent engineering status for the companion hardware track.
              </p>
            </div>
            <span className="pill-badge amber">ACTIVE R&amp;D</span>
          </div>

          <div
            style={{
              display: 'grid',
              gridTemplateColumns: 'repeat(auto-fit, minmax(210px, 1fr))',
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
                  padding: '14px 16px',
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
                    marginTop: '5px',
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
