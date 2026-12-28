import React, { useState, useEffect } from 'react';
import {
  Phone,
  MessageSquare,
  MapPin,
  AlertTriangle,
  CheckCircle,
  ArrowLeft,
  Navigation
} from 'lucide-react';
import { supabase } from '../lib/supabase';
import { EmergencyPetDossier } from '../types';

interface EmergencyPageProps {
  navigate: (route: string) => void;
}

export const EmergencyPage: React.FC<EmergencyPageProps> = ({ navigate }) => {
  const [dossier, setDossier] = useState<EmergencyPetDossier | null>(null);
  const [isDemo, setIsDemo] = useState(false);
  const [errorMsg, setErrorMsg] = useState<string | null>(null);
  const [loading, setLoading] = useState(true);
  const [locationSent, setLocationSent] = useState(false);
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
      setImgFailed(false);
      setLoading(true);

      if (demoRequested || (petId && /^demo/i.test(petId))) {
        if (!active) return;
        setIsDemo(true);
        setDossier({
          id: 'DEMO-BUDDY-8291',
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
        setErrorMsg('No pet ID was provided in this emergency pass link. Please scan the pet’s collar QR tag directly.');
        setLoading(false);
        return;
      }

      // Strictly use the scoped SECURITY DEFINER RPC (no direct anon table join,
      // no dummy fallback that could display wrong medical allergies to rescuers).
      (async () => {
        try {
          const { data, error } = await supabase.rpc('get_emergency_pet_dossier', {
            p_pet_id: petId,
          });

          if (!active) return;
          if (error || !data || !data.id) {
            setDossier(null);
            setErrorMsg('This emergency pass could not be verified or found. Please contact a local veterinarian or animal rescue service if the pet needs urgent help.');
            return;
          }

          setDossier({
            id: data.id,
            name: data.name || 'Companion',
            species: data.species || 'Pet',
            breed: data.breed || 'Standard Breed',
            gender: data.gender || 'Not specified',
            weight_kg: data.weight_kg,
            microchip_id: data.microchip_id || 'Not recorded',
            health_status: data.health_status || 'Not recorded',
            allergies: Array.isArray(data.allergies) ? data.allergies : [],
            chronic_conditions: Array.isArray(data.chronic_conditions) ? data.chronic_conditions : [],
            image_url: typeof data.image_url === 'string' && /^https?:\/\//i.test(data.image_url) ? data.image_url : '',
            emergency_contact_name: data.owner_name || data.emergency_contact_name || 'Verified Guardian',
            emergency_contact_phone: data.owner_phone || data.emergency_contact_phone || 'Not shared publicly',
            owner_city: data.owner_city || 'Not specified',
          });
        } catch {
          if (!active) return;
          setErrorMsg('Unable to reach PetConnect right now. Please retry in a moment or take the pet to the nearest veterinary clinic.');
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
    if (!dossier) return;
    setStatusNotice(null);
    const waDigits = normalizePhoneForWhatsApp(dossier.emergency_contact_phone);
    if (!waDigits) {
      setStatusNotice('Guardian phone number is not publicly available for WhatsApp relay.');
      return;
    }
    if (!navigator.geolocation) {
      setStatusNotice('Geolocation is unavailable on this device. Please call or message the guardian directly.');
      return;
    }
    navigator.geolocation.getCurrentPosition(
      (pos) => {
        const lat = pos.coords.latitude;
        const lon = pos.coords.longitude;
        const mapLink = `https://maps.google.com/?q=${lat},${lon}`;
        const message = encodeURIComponent(`FOUND YOUR PET: I just scanned ${dossier.name}'s collar pass! Here is my current GPS location: ${mapLink}`);
        window.open(`https://wa.me/${waDigits}?text=${message}`, '_blank', 'noopener,noreferrer');
        setLocationSent(true);
      },
      () => {
        setStatusNotice('Location access was not granted. Please call or message the guardian directly.');
      }
    );
  };

  if (loading) {
    return (
      <div style={{ maxWidth: '780px', margin: '0 auto', padding: '80px 20px', textAlign: 'center', color: 'var(--text-secondary)' }}>
        Loading verified emergency pass...
      </div>
    );
  }

  if (errorMsg || !dossier) {
    return (
      <div style={{ maxWidth: '640px', margin: '0 auto', padding: '60px 20px' }}>
        <button
          onClick={() => navigate('home')}
          style={{
            display: 'inline-flex',
            alignItems: 'center',
            gap: '8px',
            color: 'var(--text-secondary)',
            fontSize: '0.88rem',
            fontWeight: 600,
            marginBottom: '20px',
          }}
        >
          <ArrowLeft size={16} />
          <span>Return to Platform</span>
        </button>
        <div className="flat-card" style={{ padding: '32px', borderColor: 'rgba(239, 68, 68, 0.4)' }}>
          <h2 style={{ color: 'var(--danger)', marginBottom: '10px', fontSize: '1.25rem' }}>
            Emergency Pass Unavailable
          </h2>
          <p style={{ color: 'var(--text-secondary)', lineHeight: 1.6 }}>
            {errorMsg || 'Record not found.'}
          </p>
        </div>
      </div>
    );
  }

  const dialPhone = normalizePhoneForDial(dossier.emergency_contact_phone);
  const waDigits = normalizePhoneForWhatsApp(dossier.emergency_contact_phone);
  const formattedHealthStatus = dossier.health_status
    ? dossier.health_status.charAt(0).toUpperCase() + dossier.health_status.slice(1)
    : 'Not recorded';

  return (
    <div style={{ maxWidth: '780px', margin: '0 auto', padding: '32px 20px 80px' }}>
      {isDemo && (
        <div style={{ padding: '10px 14px', marginBottom: '16px', borderRadius: '8px', backgroundColor: 'var(--accent-amber-subtle)', border: '1px solid var(--accent-amber)', color: 'var(--accent-amber)', fontSize: '0.82rem', fontWeight: 700 }}>
          DEMO PREVIEW — Sample emergency dossier. Do not rely on these allergies for real medical care.
        </div>
      )}
      {/* Back Button */}
      <button
        onClick={() => navigate('home')}
        style={{
          display: 'inline-flex',
          alignItems: 'center',
          gap: '8px',
          color: 'var(--text-secondary)',
          fontSize: '0.88rem',
          fontWeight: 600,
          marginBottom: '20px',
        }}
      >
        <ArrowLeft size={16} />
        <span>Return to Platform</span>
      </button>

      {/* SOS Alert Banner */}
      <div
        style={{
          padding: '16px 20px',
          borderRadius: 'var(--radius-md)',
          backgroundColor: 'rgba(239, 68, 68, 0.15)',
          border: '1px solid rgba(239, 68, 68, 0.45)',
          display: 'flex',
          alignItems: 'center',
          gap: '16px',
          marginBottom: '24px',
        }}
      >
        <div
          style={{
            width: '12px',
            height: '12px',
            borderRadius: '50%',
            backgroundColor: '#EF4444',
            boxShadow: '0 0 12px #EF4444',
            animation: 'pulseGlow 1.5s infinite',
            flexShrink: 0,
          }}
        />
        <div>
          <div style={{ color: 'var(--danger)', fontWeight: 700, fontSize: '0.96rem', letterSpacing: '0.02em' }}>
            VERIFIED EMERGENCY CLINICAL PASS ACTIVE
          </div>
          <div style={{ color: 'var(--text-secondary)', fontSize: '0.84rem' }}>
            If you have found this pet, please immediately call or send your location to the verified guardian below.
          </div>
        </div>
      </div>

      {/* Main Dossier Bento Card */}
      <div
        className="glass-panel"
        style={{
          padding: '32px',
          position: 'relative',
          overflow: 'hidden',
          marginBottom: '24px',
        }}
      >
        {/* Header Profile */}
        <div style={{ display: 'flex', flexWrap: 'wrap', gap: '24px', alignItems: 'center', marginBottom: '28px' }}>
          <div style={{ position: 'relative' }}>
            {dossier.image_url && !imgFailed ? (
              <img
                src={dossier.image_url}
                alt={dossier.name}
                style={{
                  width: '110px',
                  height: '110px',
                  borderRadius: '50%',
                  objectFit: 'cover',
                  border: '4px solid var(--primary)',
                  boxShadow: '0 8px 24px rgba(0, 0, 0, 0.2)',
                }}
                onError={() => setImgFailed(true)}
              />
            ) : (
              <div
                aria-label={`${dossier.name} placeholder`}
                style={{
                  width: '110px',
                  height: '110px',
                  borderRadius: '50%',
                  backgroundColor: 'var(--bg-inset)',
                  border: '4px solid var(--primary)',
                  display: 'flex',
                  alignItems: 'center',
                  justifyContent: 'center',
                  color: 'var(--primary)',
                  fontSize: '2.2rem',
                  fontFamily: 'var(--font-display)',
                  fontWeight: 600,
                }}
              >
                {dossier.name.charAt(0).toUpperCase()}
              </div>
            )}
            <div
              style={{
                position: 'absolute',
                bottom: '4px',
                right: '4px',
                width: '24px',
                height: '24px',
                borderRadius: '50%',
                backgroundColor: 'var(--primary)',
                border: '2px solid #080A10',
                display: 'flex',
                alignItems: 'center',
                justifyContent: 'center',
              }}
              title="Registered & Microchipped"
            >
              <CheckCircle size={14} color="#FFFFFF" />
            </div>
          </div>

          <div style={{ flex: 1 }}>
            <div style={{ display: 'flex', alignItems: 'center', gap: '10px', marginBottom: '4px' }}>
              <h1 style={{ fontSize: '2rem', fontWeight: 900 }}>{dossier.name}</h1>
              <span style={{
                fontSize: '0.72rem',
                fontFamily: 'var(--font-mono)',
                padding: '3px 8px',
                borderRadius: '6px',
                background: 'rgba(16, 185, 129, 0.18)',
                color: 'var(--primary)',
                fontWeight: 700,
                border: '1px solid rgba(16, 185, 129, 0.4)',
              }}>
                {dossier.species.toUpperCase()}
              </span>
            </div>
            <p style={{ color: 'var(--text-secondary)', fontSize: '0.96rem', marginBottom: '8px' }}>
              {dossier.breed} • {dossier.gender} {dossier.weight_kg ? `• ${dossier.weight_kg} kg` : ''}
            </p>
            <div style={{ display: 'flex', alignItems: 'center', gap: '6px', fontSize: '0.8rem', color: 'var(--text-muted)' }}>
              <MapPin size={14} color="var(--primary)" />
              <span>Registered Territory: {dossier.owner_city}</span>
            </div>
          </div>
        </div>

        {/* Critical Allergies & Medical Warnings */}
        <div
          style={{
            padding: '18px 20px',
            borderRadius: '12px',
            backgroundColor: 'rgba(239, 68, 68, 0.08)',
            border: '1px solid rgba(239, 68, 68, 0.35)',
            marginBottom: '24px',
          }}
        >
          <div style={{ display: 'flex', alignItems: 'center', gap: '8px', color: '#F87171', fontWeight: 800, fontSize: '0.86rem', marginBottom: '8px' }}>
            <AlertTriangle size={16} />
            <span>CRITICAL MEDICAL & DRUG ALLERGIES</span>
          </div>
          <div style={{ color: 'var(--text-primary)', fontSize: '0.9rem', lineHeight: '1.5' }}>
            {dossier.allergies && dossier.allergies.length > 0 ? (
              <ul style={{ paddingLeft: '20px' }}>
                {dossier.allergies.map((alg, i) => (
                  <li key={i} style={{ marginBottom: '4px' }}>{alg}</li>
                ))}
              </ul>
            ) : (
              <span>No allergies recorded — verify with guardian or veterinarian before administering medication.</span>
            )}
          </div>
        </div>

        {/* Chronic Conditions (always surfaced when present) */}
        {dossier.chronic_conditions && dossier.chronic_conditions.length > 0 && (
          <div
            style={{
              padding: '16px 20px',
              borderRadius: '12px',
              backgroundColor: 'var(--accent-amber-subtle)',
              border: '1px solid rgba(154, 111, 34, 0.35)',
              marginBottom: '24px',
            }}
          >
            <div style={{ display: 'flex', alignItems: 'center', gap: '8px', color: 'var(--accent-amber)', fontWeight: 800, fontSize: '0.84rem', marginBottom: '8px' }}>
              <AlertTriangle size={15} />
              <span>CHRONIC CONDITIONS &amp; ONGOING CARE</span>
            </div>
            <ul style={{ paddingLeft: '20px', color: 'var(--text-primary)', fontSize: '0.9rem', lineHeight: '1.5' }}>
              {dossier.chronic_conditions.map((cond, i) => (
                <li key={i} style={{ marginBottom: '4px' }}>{cond}</li>
              ))}
            </ul>
          </div>
        )}

        {/* Identification & Health Summary Grid */}
        <div
          style={{
            display: 'grid',
            gridTemplateColumns: 'repeat(auto-fit, minmax(200px, 1fr))',
            gap: '14px',
            marginBottom: '28px',
          }}
        >
          <div style={{ padding: '14px', borderRadius: '10px', background: 'var(--bg-inset)', border: '1px solid var(--border-subtle)' }}>
            <div style={{ fontSize: '0.75rem', color: 'var(--text-muted)', marginBottom: '4px' }}>MICROCHIP IDENTIFIER</div>
            <div style={{ fontFamily: 'var(--font-mono)', fontWeight: 700, fontSize: '0.9rem', color: 'var(--primary)' }}>
              {dossier.microchip_id}
            </div>
          </div>

          <div style={{ padding: '14px', borderRadius: '10px', background: 'var(--bg-inset)', border: '1px solid var(--border-subtle)' }}>
            <div style={{ fontSize: '0.75rem', color: 'var(--text-muted)', marginBottom: '4px' }}>RECORDED HEALTH STATUS</div>
            <div style={{ fontWeight: 700, fontSize: '0.9rem', color: 'var(--text-primary)' }}>
              {formattedHealthStatus}
            </div>
          </div>

          <div style={{ padding: '14px', borderRadius: '10px', background: 'var(--bg-inset)', border: '1px solid var(--border-subtle)' }}>
            <div style={{ fontSize: '0.75rem', color: 'var(--text-muted)', marginBottom: '4px' }}>PASS DOSSIER ID</div>
            <div style={{ fontFamily: 'var(--font-mono)', fontWeight: 700, fontSize: '0.9rem', color: 'var(--text-secondary)' }}>
              {dossier.id.substring(0, 16)}
            </div>
          </div>
        </div>

        {/* Guardian Contact Box */}
        <div
          style={{
            padding: '20px',
            borderRadius: '14px',
            backgroundColor: 'rgba(16, 185, 129, 0.08)',
            border: '1px solid rgba(16, 185, 129, 0.3)',
            marginBottom: '24px',
          }}
        >
          <div style={{ fontSize: '0.8rem', color: 'var(--primary)', fontWeight: 700, marginBottom: '6px', letterSpacing: '0.04em' }}>
            VERIFIED GUARDIAN / EMERGENCY CONTACT
          </div>
          <div style={{ fontSize: '1.25rem', fontWeight: 800, color: 'var(--text-primary)', marginBottom: '4px' }}>
            {dossier.emergency_contact_name}
          </div>
          <div style={{ fontFamily: 'var(--font-mono)', color: 'var(--text-secondary)', fontSize: '0.95rem' }}>
            {dossier.emergency_contact_phone}
          </div>
        </div>

        {/* Primary Contact Action Buttons (guarded against non-phone placeholders) */}
        {dialPhone || waDigits ? (
          <div style={{ display: 'grid', gridTemplateColumns: 'repeat(auto-fit, minmax(220px, 1fr))', gap: '12px' }}>
            {dialPhone && (
              <a
                href={`tel:${dialPhone}`}
                style={{
                  padding: '16px',
                  borderRadius: '12px',
                  backgroundColor: 'var(--primary)',
                  color: '#FFFFFF',
                  fontWeight: 800,
                  fontSize: '0.96rem',
                  display: 'flex',
                  alignItems: 'center',
                  justifyContent: 'center',
                  gap: '10px',
                  boxShadow: '0 4px 16px rgba(15, 76, 58, 0.25)',
                  transition: 'all var(--transition-fast)',
                }}
              >
                <Phone size={18} />
                <span>Call Guardian Immediately</span>
              </a>
            )}

            {waDigits && (
              <a
                href={`https://wa.me/${waDigits}?text=${encodeURIComponent(`Hello, I scanned ${dossier.name}'s PetConnect AI Emergency Collar Tag. I have your companion with me.`)}`}
                target="_blank"
                rel="noopener noreferrer"
                style={{
                  padding: '16px',
                  borderRadius: '12px',
                  backgroundColor: '#25D366',
                  color: '#FFFFFF',
                  fontWeight: 800,
                  fontSize: '0.96rem',
                  display: 'flex',
                  alignItems: 'center',
                  justifyContent: 'center',
                  gap: '10px',
                  boxShadow: '0 4px 16px rgba(37, 211, 102, 0.3)',
                }}
              >
                <MessageSquare size={18} />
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
            Direct phone contact is not publicly available for this pass. Please visit the nearest veterinary clinic or local animal rescue center.
          </div>
        )}

        {statusNotice && (
          <div
            role="status"
            style={{
              marginTop: '12px',
              padding: '10px 14px',
              borderRadius: '8px',
              backgroundColor: 'var(--accent-amber-subtle)',
              color: 'var(--accent-amber)',
              fontSize: '0.84rem',
              fontWeight: 600,
            }}
          >
            {statusNotice}
          </div>
        )}

        {/* Location Share & Veterinary Hospital Directions */}
        <div style={{ display: 'flex', flexWrap: 'wrap', gap: '12px', marginTop: '14px' }}>
          <button
            onClick={handleShareLocation}
            style={{
              flex: 1,
              padding: '12px',
              borderRadius: '10px',
              backgroundColor: 'var(--bg-inset)',
              border: '1px solid var(--border-medium)',
              color: 'var(--text-primary)',
              fontSize: '0.88rem',
              fontWeight: 600,
              display: 'flex',
              alignItems: 'center',
              justifyContent: 'center',
              gap: '8px',
            }}
          >
            <Navigation size={16} color="var(--primary)" />
            <span>{locationSent ? 'Location Link Dispatched!' : 'Send My GPS Location to Owner'}</span>
          </button>

          <a
            href="https://www.google.com/maps/search/emergency+veterinary+hospital+near+me"
            target="_blank"
            rel="noopener noreferrer"
            style={{
              flex: 1,
              padding: '12px',
              borderRadius: '10px',
              backgroundColor: 'var(--bg-inset)',
              border: '1px solid var(--border-medium)',
              color: 'var(--text-primary)',
              fontSize: '0.88rem',
              fontWeight: 600,
              display: 'flex',
              alignItems: 'center',
              justifyContent: 'center',
              gap: '8px',
            }}
          >
            <MapPin size={16} color="#06B6D4" />
            <span>Locate Nearest 24/7 Vet Clinic</span>
          </a>
        </div>
      </div>
    </div>
  );
};
