import React, { useEffect, useRef, useState } from 'react';
import { X, ExternalLink, Copy, Check, Cpu } from 'lucide-react';
import { EmergencyPetDossier } from '../types';

interface QrSimulatorModalProps {
  isOpen: boolean;
  onClose: () => void;
  onNavigateEmergency: (petId: string) => void;
}

// Strictly synthetic sample tag — contains zero real user PII or UUIDs.
const DEMO_TAG_PET: EmergencyPetDossier = {
  id: 'DEMO-TAG-001',
  name: 'Buddy (Demo Sample)',
  species: 'dog',
  breed: 'Golden Retriever',
  gender: 'male',
  weight_kg: 28.5,
  microchip_id: 'DEMO-CHIP-0001',
  health_status: 'optimal',
  allergies: ['Sample Allergy — Demo Mode Only'],
  chronic_conditions: [],
  emergency_contact_name: 'Demo Guardian',
  emergency_contact_phone: 'Demo Only — No Real Contact',
  owner_city: 'Demo Mode',
};

export const QrSimulatorModal: React.FC<QrSimulatorModalProps> = ({
  isOpen,
  onClose,
  onNavigateEmergency,
}) => {
  const [copied, setCopied] = useState(false);
  const copyTimerRef = useRef<ReturnType<typeof setTimeout> | null>(null);
  const selectedPet = DEMO_TAG_PET;

  useEffect(() => {
    if (!isOpen) return;
    const handleKeyDown = (event: KeyboardEvent) => {
      if (event.key === 'Escape') onClose();
    };
    window.addEventListener('keydown', handleKeyDown);
    return () => window.removeEventListener('keydown', handleKeyDown);
  }, [isOpen, onClose]);

  useEffect(() => {
    return () => {
      if (copyTimerRef.current) clearTimeout(copyTimerRef.current);
    };
  }, []);

  if (!isOpen) return null;

  const emergencyUrl = `${window.location.origin}/emergency?id=${encodeURIComponent(selectedPet.id)}&demo=true`;

  const handleCopyLink = async () => {
    try {
      await navigator.clipboard?.writeText(emergencyUrl);
      setCopied(true);
      if (copyTimerRef.current) clearTimeout(copyTimerRef.current);
      copyTimerRef.current = setTimeout(() => setCopied(false), 2000);
    } catch {
      // Clipboard denied or unavailable in non-HTTPS contexts
    }
  };

  const handleSimulateScan = () => {
    onClose();
    onNavigateEmergency(selectedPet.id);
  };

  return (
    <div
      style={{
        position: 'fixed',
        inset: 0,
        zIndex: 200,
        backgroundColor: 'rgba(0, 0, 0, 0.75)',
        backdropFilter: 'blur(8px)',
        WebkitBackdropFilter: 'blur(8px)',
        display: 'flex',
        alignItems: 'center',
        justifyContent: 'center',
        padding: '20px',
      }}
      onClick={onClose}
    >
      <div
        role="dialog"
        aria-modal="true"
        aria-labelledby="qr-sim-title"
        className="animate-slide-up"
        style={{
          width: '100%',
          maxWidth: '500px',
          backgroundColor: 'var(--bg-surface)',
          border: '1px solid var(--border-medium)',
          borderRadius: 'var(--radius-md)',
          boxShadow: 'var(--shadow-lg)',
          overflow: 'hidden',
          display: 'flex',
          flexDirection: 'column',
        }}
        onClick={(e) => e.stopPropagation()}
      >
        {/* Header - Flat Minimalist */}
        <div
          style={{
            padding: '16px 20px',
            borderBottom: '1px solid var(--border-subtle)',
            display: 'flex',
            alignItems: 'center',
            justifyContent: 'space-between',
          }}
        >
          <div style={{ display: 'flex', alignItems: 'center', gap: '8px' }}>
            <Cpu size={16} color="var(--primary)" />
            <h3 id="qr-sim-title" style={{ fontSize: '1.05rem', fontWeight: 800 }}>
              Physical Collar Tag Simulator
            </h3>
          </div>
          <button
            type="button"
            aria-label="Close simulator"
            onClick={onClose}
            style={{
              padding: '4px',
              borderRadius: '4px',
              color: 'var(--text-secondary)',
            }}
          >
            <X size={18} />
          </button>
        </div>

        {/* Prototype Tag Status Header (Single Prototype Tag Only) */}
        <div
          style={{
            padding: '12px 20px',
            backgroundColor: 'var(--bg-inset)',
            borderBottom: '1px solid var(--border-subtle)',
            display: 'flex',
            alignItems: 'center',
            justifyContent: 'space-between',
            flexWrap: 'wrap',
            gap: '8px',
          }}
        >
          <div style={{ display: 'flex', alignItems: 'center', gap: '8px' }}>
            <span className="pill-badge success" style={{ fontSize: '0.7rem' }}>DEMO PREVIEW TAG</span>
            <span style={{ fontSize: '0.78rem', fontFamily: 'var(--font-mono)', fontWeight: 700, color: 'var(--text-primary)' }}>
              #TAG-DEMO-01
            </span>
          </div>
          <span style={{ fontSize: '0.72rem', color: 'var(--text-muted)', fontFamily: 'var(--font-mono)' }}>
            SYNTHETIC SAMPLE
          </span>
        </div>

        {/* Body: Physical Tag Minimalist Graphic */}
        <div style={{ padding: '24px 20px', display: 'flex', flexDirection: 'column', alignItems: 'center' }}>
          {/* Simulated Solid Physical Tag */}
          <div
            className="animate-float"
            style={{
              width: '180px',
              height: '180px',
              borderRadius: '50%',
              backgroundColor: 'var(--bg-inset)',
              border: '3px solid var(--border-medium)',
              boxShadow: 'var(--shadow-md)',
              display: 'flex',
              flexDirection: 'column',
              alignItems: 'center',
              justifyContent: 'center',
              position: 'relative',
              marginBottom: '20px',
            }}
          >
            {/* Top Ring Mount */}
            <div
              style={{
                position: 'absolute',
                top: '-12px',
                width: '18px',
                height: '18px',
                borderRadius: '50%',
                border: '3px solid var(--border-medium)',
              }}
            />

            {/* QR Centerpiece */}
            <div
              style={{
                width: '90px',
                height: '90px',
                backgroundColor: '#FFFFFF',
                borderRadius: '8px',
                padding: '6px',
                display: 'flex',
                alignItems: 'center',
                justifyContent: 'center',
              }}
            >
              {/* QR Code SVG */}
              <svg width="100%" height="100%" viewBox="0 0 100 100" fill="none">
                <rect width="100" height="100" fill="#FFFFFF" />
                <rect x="8" y="8" width="28" height="28" fill="#121316" rx="2" />
                <rect x="14" y="14" width="16" height="16" fill="#FFFFFF" rx="1" />
                <rect x="18" y="18" width="8" height="8" fill="#121316" />

                <rect x="64" y="8" width="28" height="28" fill="#121316" rx="2" />
                <rect x="70" y="14" width="16" height="16" fill="#FFFFFF" rx="1" />
                <rect x="74" y="18" width="8" height="8" fill="#121316" />

                <rect x="8" y="64" width="28" height="28" fill="#121316" rx="2" />
                <rect x="14" y="70" width="16" height="16" fill="#FFFFFF" rx="1" />
                <rect x="18" y="74" width="8" height="8" fill="#121316" />

                <rect x="42" y="10" width="6" height="6" fill="#121316" />
                <rect x="52" y="10" width="6" height="6" fill="#121316" />
                <rect x="42" y="24" width="6" height="6" fill="#121316" />
                <rect x="52" y="24" width="6" height="6" fill="#121316" />
                <rect x="44" y="44" width="12" height="12" fill="#121316" />
                <rect x="64" y="44" width="6" height="6" fill="#121316" />
                <rect x="76" y="44" width="6" height="6" fill="#121316" />
                <rect x="44" y="64" width="6" height="6" fill="#121316" />
                <rect x="54" y="64" width="6" height="6" fill="#121316" />
                <rect x="44" y="76" width="6" height="6" fill="#121316" />
                <rect x="64" y="76" width="10" height="6" fill="#121316" />
              </svg>
            </div>

            <div style={{ marginTop: '10px', textAlign: 'center' }}>
              <div style={{ fontSize: '0.74rem', fontWeight: 800, color: 'var(--text-primary)', letterSpacing: '0.06em' }}>
                PETCONNECT SECURE TAG
              </div>
              <div style={{ fontSize: '0.62rem', fontFamily: 'var(--font-mono)', color: 'var(--text-muted)', marginTop: '2px' }}>
                TAG #{selectedPet.id.slice(0, 8).toUpperCase()} • {selectedPet.species.toUpperCase()}
              </div>
            </div>
          </div>

          {/* Details Summary */}
          <div
            style={{
              width: '100%',
              padding: '12px 14px',
              borderRadius: 'var(--radius-sm)',
              backgroundColor: 'var(--bg-inset)',
              border: '1px solid var(--border-subtle)',
              marginBottom: '18px',
              fontSize: '0.82rem',
            }}
          >
            <div style={{ display: 'flex', justifyContent: 'space-between', marginBottom: '6px' }}>
              <span style={{ color: 'var(--text-muted)' }}>Tag Serial ID:</span>
              <span style={{ fontFamily: 'var(--font-mono)', fontWeight: 700, color: 'var(--text-primary)' }}>
                #TAG-{selectedPet.id.slice(0, 8).toUpperCase()}
              </span>
            </div>
            <div style={{ display: 'flex', justifyContent: 'space-between', marginBottom: '6px' }}>
              <span style={{ color: 'var(--text-muted)' }}>Category / Breed:</span>
              <span style={{ fontWeight: 600 }}>
                {selectedPet.species.toUpperCase()} • {selectedPet.breed || 'Registered Breed'}
              </span>
            </div>
            <div style={{ display: 'flex', justifyContent: 'space-between' }}>
              <span style={{ color: 'var(--text-muted)' }}>Guardian Contact:</span>
              <span style={{ fontFamily: 'var(--font-mono)', color: 'var(--text-primary)' }}>
                {selectedPet.emergency_contact_phone || 'Not listed in demo'}
              </span>
            </div>
          </div>

          {/* Actions */}
          <div style={{ width: '100%', display: 'flex', gap: '8px' }}>
            <button
              onClick={handleSimulateScan}
              className="btn-primary"
              style={{ flex: 1, padding: '10px', fontSize: '0.86rem' }}
            >
              <ExternalLink size={15} />
              <span>Simulate Good Samaritan Scan</span>
            </button>

            <button
              onClick={handleCopyLink}
              className="btn-secondary"
              style={{ padding: '10px 14px', fontSize: '0.86rem' }}
            >
              {copied ? <Check size={14} color="var(--primary)" /> : <Copy size={14} />}
              <span>{copied ? 'Copied' : 'Copy'}</span>
            </button>
          </div>
        </div>
      </div>
    </div>
  );
};
