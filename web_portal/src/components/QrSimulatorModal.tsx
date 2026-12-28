import React, { useEffect, useRef, useState } from 'react';
import { X, ExternalLink, Copy, Check, Cpu, Download } from 'lucide-react';
import { APP_APK_URL, APP_VERSION } from '../lib/constants';
import { EmergencyPetDossier } from '../types';
import { Modal } from './Modal';

interface QrSimulatorModalProps {
  isOpen: boolean;
  onClose: () => void;
  onNavigateEmergency: (petId: string) => void;
}

const DEMO_TAG_PET: EmergencyPetDossier = {
  id: 'DEMO-TAG-001',
  name: 'Buddy (Demo Sample)',
  species: 'dog',
  breed: 'Golden Retriever',
  gender: 'male',
  weight_kg: 28.5,
  microchip_id: 'DEMO-CHIP-0001',
  health_status: 'Sample Only',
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
  const [copyError, setCopyError] = useState(false);
  const copyTimerRef = useRef<ReturnType<typeof setTimeout> | null>(null);
  const selectedPet = DEMO_TAG_PET;

  useEffect(() => {
    return () => {
      if (copyTimerRef.current) clearTimeout(copyTimerRef.current);
    };
  }, []);

  const emergencyUrl = `${window.location.origin}/emergency?id=${encodeURIComponent(selectedPet.id)}&demo=true`;

  const handleCopyLink = async () => {
    setCopyError(false);
    try {
      if (!navigator.clipboard?.writeText) {
        throw new Error('Clipboard unavailable');
      }
      await navigator.clipboard.writeText(emergencyUrl);
      setCopied(true);
      if (copyTimerRef.current) clearTimeout(copyTimerRef.current);
      copyTimerRef.current = setTimeout(() => setCopied(false), 2000);
    } catch {
      setCopyError(true);
      if (copyTimerRef.current) clearTimeout(copyTimerRef.current);
      copyTimerRef.current = setTimeout(() => setCopyError(false), 2600);
    }
  };

  const handleSimulateScan = () => {
    onClose();
    onNavigateEmergency(selectedPet.id);
  };

  return (
    <Modal isOpen={isOpen} onClose={onClose} labelledBy="qr-sim-title" maxWidth="500px">
      {/* Header */}
      <div
        style={{
          padding: '16px 20px',
          borderBottom: '1px solid var(--border-subtle)',
          display: 'flex',
          alignItems: 'center',
          justifyContent: 'space-between',
          gap: '12px',
        }}
      >
        <div style={{ display: 'flex', alignItems: 'center', gap: '8px' }}>
          <Cpu size={16} color="var(--primary)" aria-hidden="true" />
          <h3 id="qr-sim-title" style={{ fontSize: '1.08rem', fontWeight: 600 }}>
            Physical Collar Tag Simulator
          </h3>
        </div>
        <button
          type="button"
          aria-label="Close simulator"
          onClick={onClose}
          className="icon-btn-circle"
          style={{ width: '36px', height: '36px', border: 'none' }}
        >
          <X size={18} />
        </button>
      </div>

      {/* Prototype Tag Status Header */}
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
          <span className="pill-badge amber">DEMO PREVIEW TAG</span>
          <span
            style={{
              fontSize: '0.78rem',
              fontFamily: 'var(--font-mono)',
              fontWeight: 700,
              color: 'var(--text-primary)',
            }}
          >
            {selectedPet.id}
          </span>
        </div>
        <span
          style={{
            fontSize: '0.72rem',
            color: 'var(--text-muted)',
            fontFamily: 'var(--font-mono)',
          }}
        >
          SYNTHETIC SAMPLE
        </span>
      </div>

      {/* Body */}
      <div
        style={{
          padding: '22px 20px',
          display: 'flex',
          flexDirection: 'column',
          alignItems: 'center',
        }}
      >
        <div
          className="animate-float"
          style={{
            width: '176px',
            height: '176px',
            borderRadius: '50%',
            backgroundColor: 'var(--bg-inset)',
            border: '3px solid var(--border-medium)',
            boxShadow: 'var(--shadow-md)',
            display: 'flex',
            flexDirection: 'column',
            alignItems: 'center',
            justifyContent: 'center',
            position: 'relative',
            marginBottom: '14px',
          }}
        >
          <div
            aria-hidden="true"
            style={{
              position: 'absolute',
              top: '-11px',
              width: '18px',
              height: '18px',
              borderRadius: '50%',
              border: '3px solid var(--border-medium)',
              backgroundColor: 'var(--bg-surface)',
            }}
          />

          <div
            style={{
              width: '86px',
              height: '86px',
              backgroundColor: '#FFFFFF',
              borderRadius: '8px',
              padding: '6px',
              display: 'flex',
              alignItems: 'center',
              justifyContent: 'center',
            }}
          >
            <svg
              width="100%"
              height="100%"
              viewBox="0 0 100 100"
              fill="none"
              aria-hidden="true"
            >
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

          <div style={{ marginTop: '8px', textAlign: 'center' }}>
            <div
              style={{
                fontSize: '0.68rem',
                fontWeight: 700,
                color: 'var(--text-primary)',
                letterSpacing: '0.06em',
              }}
            >
              PETCONNECT TAG
            </div>
            <div
              style={{
                fontSize: '0.6rem',
                fontFamily: 'var(--font-mono)',
                color: 'var(--text-muted)',
                marginTop: '2px',
              }}
            >
              {selectedPet.id}
            </div>
          </div>
        </div>

        <p
          style={{
            fontSize: '0.74rem',
            color: 'var(--text-muted)',
            marginBottom: '14px',
            textAlign: 'center',
          }}
        >
          Illustrative preview only — not scannable. Generate real collar QR passes inside the app.
        </p>

        {/* Details Summary */}
        <div
          style={{
            width: '100%',
            padding: '12px 14px',
            borderRadius: 'var(--radius-sm)',
            backgroundColor: 'var(--bg-inset)',
            border: '1px solid var(--border-subtle)',
            marginBottom: '16px',
            fontSize: '0.82rem',
            display: 'flex',
            flexDirection: 'column',
            gap: '6px',
          }}
        >
          <div style={{ display: 'flex', justifyContent: 'space-between', gap: '8px' }}>
            <span style={{ color: 'var(--text-muted)' }}>Tag Serial ID</span>
            <span
              style={{
                fontFamily: 'var(--font-mono)',
                fontWeight: 700,
                color: 'var(--text-primary)',
              }}
            >
              {selectedPet.id}
            </span>
          </div>
          <div style={{ display: 'flex', justifyContent: 'space-between', gap: '8px' }}>
            <span style={{ color: 'var(--text-muted)' }}>Category / Breed</span>
            <span style={{ fontWeight: 600 }}>
              {selectedPet.species.toUpperCase()} · {selectedPet.breed}
            </span>
          </div>
          <div style={{ display: 'flex', justifyContent: 'space-between', gap: '8px' }}>
            <span style={{ color: 'var(--text-muted)' }}>Guardian Contact</span>
            <span style={{ fontFamily: 'var(--font-mono)', color: 'var(--text-primary)' }}>
              {selectedPet.emergency_contact_phone}
            </span>
          </div>
        </div>

        {copyError && (
          <div
            role="alert"
            style={{
              width: '100%',
              marginBottom: '10px',
              padding: '8px 12px',
              borderRadius: '8px',
              backgroundColor: 'var(--danger-subtle)',
              color: 'var(--danger)',
              fontSize: '0.8rem',
              fontWeight: 600,
            }}
          >
            Could not copy link automatically. Please simulate the scan directly.
          </div>
        )}

        {/* Actions */}
        <div
          style={{
            width: '100%',
            display: 'flex',
            flexWrap: 'wrap',
            gap: '8px',
          }}
        >
          <button
            type="button"
            onClick={handleSimulateScan}
            className="btn-primary"
            style={{ flex: '1 1 210px', fontSize: '0.86rem' }}
          >
            <ExternalLink size={15} />
            <span>Simulate Scan</span>
          </button>

          <button
            type="button"
            onClick={handleCopyLink}
            className="btn-secondary"
            style={{ flex: '0 0 auto', fontSize: '0.86rem' }}
          >
            {copied ? <Check size={14} color="var(--primary)" /> : <Copy size={14} />}
            <span>{copied ? 'Copied' : 'Copy'}</span>
          </button>
        </div>

        <a
          href={APP_APK_URL}
          target="_blank"
          rel="noopener noreferrer"
          style={{
            marginTop: '14px',
            display: 'inline-flex',
            alignItems: 'center',
            gap: '6px',
            fontSize: '0.8rem',
            fontWeight: 600,
            color: 'var(--primary)',
          }}
        >
          <Download size={13} />
          <span>Generate your pet&apos;s real QR pass in PetConnect AI ({APP_VERSION})</span>
        </a>
      </div>
    </Modal>
  );
};
