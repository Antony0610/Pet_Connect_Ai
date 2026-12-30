import React, { useState, useEffect } from 'react';
import {
  Phone,
  MessageSquare,
  MapPin,
  AlertTriangle,
  CheckCircle,
  ArrowLeft,
  Navigation,
  Loader2,
} from 'lucide-react';
import { supabase } from '../lib/supabase';
import { EmergencyPetDossier } from '../types';
import { AppDownloadBanner } from '../components/AppDownloadBanner';

interface EmergencyPageProps {
  navigate: (route: string) => void;
}

export const EmergencyPage: React.FC<EmergencyPageProps> = ({ navigate }) => {
  const [dossier, setDossier] = useState<EmergencyPetDossier | null>(null);
  const [isDemo, setIsDemo] = useState(false);
  const [errorMsg, setErrorMsg] = useState<string | null>(null);
  const [loading, setLoading] = useState(true);
  const [locating, setLocating] = useState(false);
  const [locationOpened, setLocationOpened] = useState(false);
  const [statusNotice, setStatusNotice] = useState<string | null>(null);
  const [imgFailed, setImgFailed] = useState(false);

  useEffect(() => {
    let active = true;

    const loadFromLocation = () => {
      const urlParams = new URLSearchParams(window.location.search);
      const demoRequested = urlParams.get('demo') === 'true';
      let petId = urlParams.get('id');

      if (!petId) {
        const pathSegments = window.location.pathname.split('/').filter(Boolean);
        const eIdx = pathSegments.findIndex((s) => s === 'emergency' || s === 'passport');
        if (eIdx !== -1 && pathSegments[eIdx + 1]) {
          petId = pathSegments[eIdx + 1];
        }
      }

      setErrorMsg(null);
      setStatusNotice(null);
      setLocationOpened(false);
      setImgFailed(false);
      setLoading(true);

      if (demoRequested || (petId && /^demo/i.test(petId))) {
        if (!active) return;
        setIsDemo(true);
        setDossier({
          id: 'DEMO-TAG-001',
          name: 'Buddy (Demo Sample)',
          species: 'Dog',
          breed: 'Golden Retriever',
          gender: 'Male',
          weight_kg: 28.5,
          microchip_id: 'DEMO-CHIP-0001',
          health_status: 'Sample Only',
          allergies: ['Sample Allergy — Demo Mode Only'],
          chronic_conditions: ['Sample Condition — Demo Mode Only'],
          image_url: '',
          emergency_contact_name: 'Demo Guardian',
          emergency_contact_phone: 'Demo Only — No Real Contact',
          owner_city: 'Demo Mode',
        });
        setLoading(false);
        return;
      }

      setIsDemo(false);
      if (!petId) {
        if (!active) return;
        setDossier(null);
        setErrorMsg(
          'No pet ID was provided in this emergency pass link. Please scan the pet’s collar QR tag directly.',
        );
        setLoading(false);
        return;
      }

      (async () => {
        try {
          const { data, error } = await supabase.rpc('get_emergency_pet_dossier', {
            p_pet_id: petId,
          });

          if (!active) return;
          if (error || !data || !data.id) {
            setDossier(null);
            setErrorMsg(
              'This emergency pass could not be verified or found. Please contact a local veterinarian or animal rescue service if the pet needs urgent help.',
            );
            return;
          }

          const phoneShared = Boolean(data.phone_shared && data.owner_phone);
          setDossier({
            id: data.id,
            name: data.name || 'Companion',
            species: data.species || 'Pet',
            breed: data.breed || 'Not specified',
            gender: data.gender || 'Not specified',
            weight_kg: data.weight_kg,
            microchip_id: data.microchip_id || 'Not recorded',
            health_status: data.health_status || 'Not recorded',
            allergies: Array.isArray(data.allergies) ? data.allergies : [],
            chronic_conditions: Array.isArray(data.chronic_conditions)
              ? data.chronic_conditions
              : [],
            image_url:
              typeof data.image_url === 'string' && /^https?:\/\//i.test(data.image_url)
                ? data.image_url
                : '',
            emergency_contact_name:
              data.owner_name || data.emergency_contact_name || 'Guardian',
            emergency_contact_phone: phoneShared
              ? data.owner_phone
              : 'Hidden for guardian privacy',
            owner_city: data.owner_city || 'Not specified',
            is_lost: Boolean(data.is_lost),
            phone_shared: phoneShared,
          });
        } catch {
          if (!active) return;
          setErrorMsg(
            'Unable to reach PetConnect right now. Please retry in a moment or take the pet to the nearest veterinary clinic.',
          );
        } finally {
          if (active) setLoading(false);
        }
      })();
    };

    loadFromLocation();
    window.addEventListener('popstate', loadFromLocation);
    return () => {
      active = false;
      window.removeEventListener('popstate', loadFromLocation);
    };
  }, []);

  const normalizePhoneForDial = (raw: string): string => {
    const trimmed = raw.trim();
    const hasPlus = trimmed.startsWith('+');
    const digits = trimmed.replace(/[^0-9]/g, '');
    if (digits.length < 7) return '';
    return hasPlus ? `+${digits}` : digits;
  };

  const normalizePhoneForWhatsApp = (raw: string): string => {
    const digits = raw.replace(/[^0-9]/g, '');
    if (digits.length < 7) return '';
    return digits;
  };

  const handleShareLocation = () => {
    if (!dossier || locating) return;
    setStatusNotice(null);
    const waDigits = normalizePhoneForWhatsApp(dossier.emergency_contact_phone);
    if (!waDigits) {
      setStatusNotice('Guardian phone number is not publicly available for WhatsApp relay.');
      return;
    }
    if (!navigator.geolocation) {
      setStatusNotice(
        'Geolocation is unavailable on this device. Please call or message the guardian directly.',
      );
      return;
    }
    setLocating(true);
    navigator.geolocation.getCurrentPosition(
      (pos) => {
        setLocating(false);
        const lat = pos.coords.latitude;
        const lon = pos.coords.longitude;
        const mapLink = `https://maps.google.com/?q=${lat},${lon}`;
        const message = encodeURIComponent(
          `FOUND YOUR PET: I just scanned ${dossier.name}'s collar pass! Here is my current GPS location: ${mapLink}`,
        );
        const popup = window.open(
          `https://wa.me/${waDigits}?text=${message}`,
          '_blank',
          'noopener,noreferrer',
        );
        if (popup) {
          setLocationOpened(true);
          setStatusNotice('WhatsApp opened with your location link. Press Send to notify the guardian.');
        } else {
          setStatusNotice(
            'Your browser blocked the WhatsApp window. Please allow popups or tap WhatsApp Message above.',
          );
        }
      },
      () => {
        setLocating(false);
        setStatusNotice(
          'Location access was not granted or timed out. Please call or message the guardian directly.',
        );
      },
      { timeout: 10000, maximumAge: 60000 },
    );
  };

  const backButton = (
    <button
      type="button"
      onClick={() => navigate('home')}
      className="btn-secondary"
      style={{
        padding: '8px 14px',
        minHeight: '40px',
        fontSize: '0.86rem',
        marginBottom: '20px',
      }}
    >
      <ArrowLeft size={16} />
      <span>Return to Overview</span>
    </button>
  );

  if (loading) {
    return (
      <div className="page-shell-narrow" style={{ maxWidth: '780px' }} aria-busy="true">
        <div className="skeleton-shimmer" style={{ width: '160px', height: '38px', borderRadius: '10px', marginBottom: '20px' }} />
        <div className="skeleton-shimmer" style={{ width: '100%', height: '72px', borderRadius: '12px', marginBottom: '20px' }} />
        <div className="glass-panel" style={{ padding: '28px' }}>
          <div style={{ display: 'flex', gap: '20px', alignItems: 'center', marginBottom: '24px' }}>
            <div className="skeleton-shimmer" style={{ width: '96px', height: '96px', borderRadius: '50%', flexShrink: 0 }} />
            <div style={{ flex: 1 }}>
              <div className="skeleton-shimmer" style={{ width: '55%', height: '30px', marginBottom: '10px' }} />
              <div className="skeleton-shimmer" style={{ width: '40%', height: '16px' }} />
            </div>
          </div>
          <div className="skeleton-shimmer" style={{ height: '84px', borderRadius: '12px', marginBottom: '16px' }} />
          <div className="skeleton-shimmer" style={{ height: '64px', borderRadius: '12px' }} />
        </div>
      </div>
    );
  }

  if (errorMsg || !dossier) {
    return (
      <div className="page-shell-narrow" style={{ maxWidth: '640px' }}>
        {backButton}
        <div
          className="flat-card"
          style={{
            padding: '28px',
            borderColor: 'color-mix(in srgb, var(--danger) 42%, transparent)',
          }}
        >
          <h1 style={{ color: 'var(--danger)', marginBottom: '10px', fontSize: '1.35rem', fontWeight: 600 }}>
            Emergency Pass Unavailable
          </h1>
          <p style={{ color: 'var(--text-secondary)', lineHeight: 1.6 }}>
            {errorMsg || 'Record not found.'}
          </p>
        </div>

        <AppDownloadBanner
          title="Protect your companion with a scannable Health Pass"
          description="Create emergency QR collar tags with allergies, vaccine status, and guardian contact inside PetConnect AI."
        />
      </div>
    );
  }

  const dialPhone = normalizePhoneForDial(dossier.emergency_contact_phone);
  const waDigits = normalizePhoneForWhatsApp(dossier.emergency_contact_phone);
  const hasRecordedMicrochip =
    !isDemo && dossier.microchip_id && dossier.microchip_id !== 'Not recorded';
  const formattedHealthStatus = dossier.health_status
    ? dossier.health_status.charAt(0).toUpperCase() + dossier.health_status.slice(1)
    : 'Not recorded';

  return (
    <div className="page-shell-narrow" style={{ maxWidth: '780px' }}>
      {isDemo && (
        <div
          role="note"
          style={{
            padding: '10px 14px',
            marginBottom: '16px',
            borderRadius: '10px',
            backgroundColor: 'var(--accent-amber-subtle)',
            border: '1px solid var(--accent-amber)',
            color: 'var(--accent-amber)',
            fontSize: '0.82rem',
            fontWeight: 700,
          }}
        >
          DEMO PREVIEW — Sample emergency dossier. Do not rely on these allergies for real medical care.
        </div>
      )}

      {backButton}

      {/* SOS Alert Banner */}
      <div
        style={{
          padding: '14px 18px',
          borderRadius: 'var(--radius-md)',
          backgroundColor: 'var(--danger-subtle)',
          border: '1px solid color-mix(in srgb, var(--danger) 40%, transparent)',
          display: 'flex',
          alignItems: 'center',
          gap: '14px',
          marginBottom: '20px',
        }}
      >
        <span className="live-beacon danger" aria-hidden="true" />
        <div>
          <div
            style={{
              color: 'var(--danger)',
              fontWeight: 700,
              fontSize: '0.9rem',
              letterSpacing: '0.03em',
              fontFamily: 'var(--font-mono)',
            }}
          >
            {isDemo
              ? 'SIMULATED EMERGENCY PASS'
              : dossier.is_lost
                ? 'LOST MODE ACTIVE — URGENT RETURN REQUESTED'
                : 'EMERGENCY CLINICAL PASS'}
          </div>
          <div style={{ color: 'var(--text-secondary)', fontSize: '0.84rem', marginTop: '2px' }}>
            {isDemo
              ? 'Previewing how a rescuer views allergies and guardian actions after scanning a collar QR.'
              : dossier.is_lost
                ? 'This pet has an active lost-pet alert. Please contact the guardian immediately.'
                : 'Scan-verified medical summary. Phone number is shared only when Lost Mode is active or the guardian opts in.'}
          </div>
        </div>
      </div>

      {/* Main Dossier Card */}
      <div className="glass-panel" style={{ padding: 'clamp(20px, 4vw, 30px)', marginBottom: '20px' }}>
        {/* Header Profile */}
        <div
          style={{
            display: 'flex',
            flexWrap: 'wrap',
            gap: '20px',
            alignItems: 'center',
            marginBottom: '24px',
          }}
        >
          <div style={{ position: 'relative', flexShrink: 0 }}>
            {dossier.image_url && !imgFailed ? (
              <img
                src={dossier.image_url}
                alt={dossier.name}
                style={{
                  width: '104px',
                  height: '104px',
                  borderRadius: '50%',
                  objectFit: 'cover',
                  border: '3px solid var(--primary)',
                  boxShadow: 'var(--shadow-md)',
                }}
                onError={() => setImgFailed(true)}
              />
            ) : (
              <div
                aria-label={`${dossier.name} avatar placeholder`}
                style={{
                  width: '104px',
                  height: '104px',
                  borderRadius: '50%',
                  backgroundColor: 'var(--bg-inset)',
                  border: '3px solid var(--primary)',
                  display: 'flex',
                  alignItems: 'center',
                  justifyContent: 'center',
                  color: 'var(--primary)',
                  fontSize: '2.1rem',
                  fontFamily: 'var(--font-display)',
                  fontWeight: 600,
                }}
              >
                {dossier.name.charAt(0).toUpperCase()}
              </div>
            )}
            {hasRecordedMicrochip && (
              <div
                style={{
                  position: 'absolute',
                  bottom: '2px',
                  right: '2px',
                  width: '26px',
                  height: '26px',
                  borderRadius: '50%',
                  backgroundColor: 'var(--primary)',
                  border: '2px solid var(--bg-surface)',
                  display: 'flex',
                  alignItems: 'center',
                  justifyContent: 'center',
                }}
                title="Microchip recorded"
              >
                <CheckCircle size={14} color="var(--on-primary)" />
              </div>
            )}
          </div>

          <div style={{ flex: 1, minWidth: 0 }}>
            <div
              style={{
                display: 'flex',
                alignItems: 'center',
                gap: '10px',
                flexWrap: 'wrap',
                marginBottom: '6px',
              }}
            >
              <h1 style={{ fontSize: 'clamp(1.6rem, 3.5vw, 2.15rem)', fontWeight: 600 }}>
                {dossier.name}
              </h1>
              <span className="pill-badge success">{dossier.species.toUpperCase()}</span>
            </div>
            <p style={{ color: 'var(--text-secondary)', fontSize: '0.94rem', marginBottom: '6px' }}>
              {dossier.breed} · {dossier.gender}
              {dossier.weight_kg ? ` · ${dossier.weight_kg} kg` : ''}
            </p>
            <div
              style={{
                display: 'flex',
                alignItems: 'center',
                gap: '6px',
                fontSize: '0.82rem',
                color: 'var(--text-muted)',
              }}
            >
              <MapPin size={14} color="var(--primary)" aria-hidden="true" />
              <span>Registered Territory: {dossier.owner_city}</span>
            </div>
          </div>
        </div>

        {/* Critical Allergies */}
        <div
          style={{
            padding: '16px 18px',
            borderRadius: '12px',
            backgroundColor: 'var(--danger-subtle)',
            border: '1px solid color-mix(in srgb, var(--danger) 38%, transparent)',
            marginBottom: '18px',
          }}
        >
          <div
            style={{
              display: 'flex',
              alignItems: 'center',
              gap: '8px',
              color: 'var(--danger)',
              fontWeight: 700,
              fontSize: '0.84rem',
              fontFamily: 'var(--font-mono)',
              marginBottom: '8px',
            }}
          >
            <AlertTriangle size={16} aria-hidden="true" />
            <span>CRITICAL MEDICAL &amp; DRUG ALLERGIES</span>
          </div>
          <div style={{ color: 'var(--text-primary)', fontSize: '0.9rem', lineHeight: 1.55 }}>
            {dossier.allergies && dossier.allergies.length > 0 ? (
              <ul style={{ paddingLeft: '20px' }}>
                {dossier.allergies.map((alg, i) => (
                  <li key={i} style={{ marginBottom: '4px' }}>
                    {alg}
                  </li>
                ))}
              </ul>
            ) : (
              <span>
                No allergies recorded — verify with guardian or veterinarian before administering medication.
              </span>
            )}
          </div>
        </div>

        {/* Chronic Conditions */}
        {dossier.chronic_conditions && dossier.chronic_conditions.length > 0 && (
          <div
            style={{
              padding: '16px 18px',
              borderRadius: '12px',
              backgroundColor: 'var(--accent-amber-subtle)',
              border: '1px solid color-mix(in srgb, var(--accent-amber) 38%, transparent)',
              marginBottom: '18px',
            }}
          >
            <div
              style={{
                display: 'flex',
                alignItems: 'center',
                gap: '8px',
                color: 'var(--accent-amber)',
                fontWeight: 700,
                fontSize: '0.82rem',
                fontFamily: 'var(--font-mono)',
                marginBottom: '8px',
              }}
            >
              <AlertTriangle size={15} aria-hidden="true" />
              <span>CHRONIC CONDITIONS &amp; ONGOING CARE</span>
            </div>
            <ul style={{ paddingLeft: '20px', color: 'var(--text-primary)', fontSize: '0.9rem', lineHeight: 1.55 }}>
              {dossier.chronic_conditions.map((cond, i) => (
                <li key={i} style={{ marginBottom: '4px' }}>
                  {cond}
                </li>
              ))}
            </ul>
          </div>
        )}

        {/* Identification & Health Summary Grid */}
        <div
          style={{
            display: 'grid',
            gridTemplateColumns: 'repeat(auto-fit, minmax(min(100%, 190px), 1fr))',
            gap: '12px',
            marginBottom: '22px',
          }}
        >
          <div
            style={{
              padding: '14px',
              borderRadius: '10px',
              background: 'var(--bg-inset)',
              border: '1px solid var(--border-subtle)',
            }}
          >
            <div className="eyebrow-mono" style={{ fontSize: '0.68rem', marginBottom: '4px' }}>
              Microchip Identifier
            </div>
            <div
              style={{
                fontFamily: 'var(--font-mono)',
                fontWeight: 700,
                fontSize: '0.9rem',
                color: 'var(--primary)',
                wordBreak: 'break-word',
              }}
            >
              {dossier.microchip_id}
            </div>
          </div>

          <div
            style={{
              padding: '14px',
              borderRadius: '10px',
              background: 'var(--bg-inset)',
              border: '1px solid var(--border-subtle)',
            }}
          >
            <div className="eyebrow-mono" style={{ fontSize: '0.68rem', marginBottom: '4px' }}>
              Recorded Health Status
            </div>
            <div style={{ fontWeight: 700, fontSize: '0.9rem', color: 'var(--text-primary)' }}>
              {formattedHealthStatus}
            </div>
          </div>

          <div
            style={{
              padding: '14px',
              borderRadius: '10px',
              background: 'var(--bg-inset)',
              border: '1px solid var(--border-subtle)',
            }}
          >
            <div className="eyebrow-mono" style={{ fontSize: '0.68rem', marginBottom: '4px' }}>
              Pass Dossier ID
            </div>
            <div
              style={{
                fontFamily: 'var(--font-mono)',
                fontWeight: 700,
                fontSize: '0.88rem',
                color: 'var(--text-secondary)',
                wordBreak: 'break-word',
              }}
            >
              {dossier.id.substring(0, 16)}
            </div>
          </div>
        </div>

        {/* Guardian Contact Box */}
        <div
          style={{
            padding: '18px 20px',
            borderRadius: '14px',
            backgroundColor: 'var(--primary-subtle)',
            border: '1px solid color-mix(in srgb, var(--primary) 34%, transparent)',
            marginBottom: '20px',
          }}
        >
          <div
            className="eyebrow-mono"
            style={{ color: 'var(--primary)', marginBottom: '6px' }}
          >
            {isDemo ? 'Demo Guardian Contact' : 'Guardian / Emergency Contact'}
          </div>
          <div style={{ fontSize: '1.2rem', fontWeight: 700, color: 'var(--text-primary)', marginBottom: '2px' }}>
            {dossier.emergency_contact_name}
          </div>
          <div
            style={{
              fontFamily: 'var(--font-mono)',
              color: 'var(--text-secondary)',
              fontSize: '0.92rem',
            }}
          >
            {dossier.emergency_contact_phone}
          </div>
        </div>

        {/* Primary Contact Action Buttons */}
        {dialPhone || waDigits ? (
          <div
            style={{
              display: 'grid',
              gridTemplateColumns: 'repeat(auto-fit, minmax(min(100%, 220px), 1fr))',
              gap: '12px',
            }}
          >
            {dialPhone && (
              <a
                href={`tel:${dialPhone}`}
                style={{
                  padding: '14px 16px',
                  minHeight: '48px',
                  borderRadius: '12px',
                  backgroundColor: 'var(--primary)',
                  color: 'var(--on-primary)',
                  fontWeight: 700,
                  fontSize: '0.94rem',
                  display: 'flex',
                  alignItems: 'center',
                  justifyContent: 'center',
                  gap: '10px',
                  boxShadow: 'var(--shadow-sm)',
                }}
              >
                <Phone size={18} aria-hidden="true" />
                <span>Call Guardian</span>
              </a>
            )}

            {waDigits && (
              <a
                href={`https://wa.me/${waDigits}?text=${encodeURIComponent(`Hello, I scanned ${dossier.name}'s PetConnect AI Emergency Collar Tag. I have your companion with me.`)}`}
                target="_blank"
                rel="noopener noreferrer"
                style={{
                  padding: '14px 16px',
                  minHeight: '48px',
                  borderRadius: '12px',
                  backgroundColor: 'var(--whatsapp-bg)',
                  color: 'var(--whatsapp-fg)',
                  fontWeight: 700,
                  fontSize: '0.94rem',
                  display: 'flex',
                  alignItems: 'center',
                  justifyContent: 'center',
                  gap: '10px',
                  boxShadow: 'var(--shadow-sm)',
                }}
              >
                <MessageSquare size={18} aria-hidden="true" />
                <span>WhatsApp Message</span>
              </a>
            )}
          </div>
        ) : (
          <div
            style={{
              padding: '14px 16px',
              borderRadius: '10px',
              backgroundColor: 'var(--bg-inset)',
              border: '1px solid var(--border-subtle)',
              fontSize: '0.88rem',
              color: 'var(--text-secondary)',
            }}
          >
            Direct phone contact is hidden for guardian privacy unless Lost Mode is active or the owner opts in from the PetConnect AI app. If this pet needs urgent help, please visit the nearest veterinary clinic or animal rescue center.
          </div>
        )}

        {statusNotice && (
          <div
            role="status"
            aria-live="polite"
            style={{
              marginTop: '12px',
              padding: '10px 14px',
              borderRadius: '8px',
              backgroundColor: locationOpened ? 'var(--primary-subtle)' : 'var(--accent-amber-subtle)',
              color: locationOpened ? 'var(--primary)' : 'var(--accent-amber)',
              fontSize: '0.84rem',
              fontWeight: 600,
            }}
          >
            {statusNotice}
          </div>
        )}

        {/* Secondary Actions */}
        <div
          style={{
            display: 'grid',
            gridTemplateColumns: 'repeat(auto-fit, minmax(min(100%, 240px), 1fr))',
            gap: '12px',
            marginTop: '14px',
          }}
        >
          <button
            type="button"
            disabled={locating}
            onClick={handleShareLocation}
            className="btn-secondary"
            style={{ width: '100%', fontSize: '0.88rem' }}
          >
            {locating ? (
              <Loader2 size={16} style={{ animation: 'spin 1s linear infinite' }} />
            ) : (
              <Navigation size={16} color="var(--primary)" aria-hidden="true" />
            )}
            <span>
              {locating
                ? 'Getting GPS...'
                : locationOpened
                  ? 'Open Location Link Again'
                  : 'Send My GPS via WhatsApp'}
            </span>
          </button>

          <a
            href="https://www.google.com/maps/search/emergency+veterinary+hospital+near+me"
            target="_blank"
            rel="noopener noreferrer"
            className="btn-secondary"
            style={{ width: '100%', fontSize: '0.88rem' }}
          >
            <MapPin size={16} color="var(--secondary)" aria-hidden="true" />
            <span>Nearest 24/7 Vet Clinic</span>
          </a>
        </div>
      </div>

      <AppDownloadBanner
        title="Create a Health Pass for your own pet"
        description="Manage vaccines, allergies, emergency QR tags, and lost-mode alerts in the PetConnect AI Android app."
      />
    </div>
  );
};
