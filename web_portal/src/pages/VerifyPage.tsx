import React, { useState, useEffect, useCallback } from 'react';
import {
  ShieldCheck,
  CheckCircle2,
  AlertCircle,
  Search,
  Award,
  Lock,
  Loader2,
} from 'lucide-react';
import { supabase } from '../lib/supabase';

interface VerifyPageProps {
  navigate: (route: string) => void;
}

interface CertificateData {
  certificateId: string;
  petName: string;
  species: string;
  breed: string;
  microchipId: string;
  vaccineName: string;
  manufacturer: string;
  batchLot: string;
  administeredDate: string;
  validUntil: string;
  vetName: string;
  vetLicense: string;
  clinic: string;
  verificationDigest: string;
  isDemo?: boolean;
}

const DEMO_CERTIFICATE: CertificateData = {
  certificateId: 'DEMO-PC-VAC-2026',
  petName: 'Buddy (Sample)',
  species: 'Dog',
  breed: 'Golden Retriever',
  microchipId: 'DEMO-CHIP-0001',
  vaccineName: 'Rabies Virus Vaccine (Inactivated) + DHPP 5-in-1 Core',
  manufacturer: 'Sample Demonstration Record',
  batchLot: 'DEMO-BATCH',
  administeredDate: 'Sample Date',
  validUntil: 'Sample Expiry',
  vetName: 'Sample Veterinarian',
  vetLicense: 'DEMO-LICENSE',
  clinic: 'PetConnect Demo Clinic',
  verificationDigest: 'DEMO-NOT-A-VALID-CERTIFICATE',
  isDemo: true,
};

async function computeSha256Hex(payload: string): Promise<string> {
  try {
    const encoded = new TextEncoder().encode(payload);
    const buffer = await crypto.subtle.digest('SHA-256', encoded);
    return Array.from(new Uint8Array(buffer))
      .map((b) => b.toString(16).padStart(2, '0'))
      .join('');
  } catch {
    return 'unavailable';
  }
}

export const VerifyPage: React.FC<VerifyPageProps> = () => {
  const [queryCode, setQueryCode] = useState('');
  const [cert, setCert] = useState<CertificateData | null>(null);
  const [loading, setLoading] = useState(false);
  const [verified, setVerified] = useState(false);
  const [errorMsg, setErrorMsg] = useState<string | null>(null);
  const [hasSearched, setHasSearched] = useState(false);

  const fetchVaccineRecord = useCallback(async (lookupId: string) => {
    const cleanId = lookupId.trim();
    if (!cleanId) return;

    setLoading(true);
    setVerified(false);
    setCert(null);
    setErrorMsg(null);
    setHasSearched(true);

    try {
      // Strictly query authoritative server RPC — never merge URL query overrides.
      const { data: rpcData, error: rpcErr } = await supabase.rpc(
        'get_public_vaccine_certificate',
        { p_vaccine_id: cleanId }
      );

      if (rpcErr || !rpcData || !rpcData.vaccine_name) {
        setErrorMsg(
          'No matching vaccination certificate was found in the PetConnect registry. Please double-check the Certificate ID or scan the original QR code.'
        );
        return;
      }

      const administeredDate = rpcData.administered_date
        ? String(rpcData.administered_date).split('T')[0]
        : 'Not recorded';
      const validUntil = rpcData.next_due_date
        ? String(rpcData.next_due_date).split('T')[0]
        : 'Not specified';

      const canonical = JSON.stringify({
        id: cleanId,
        pet_name: rpcData.pet_name ?? '',
        vaccine_name: rpcData.vaccine_name ?? '',
        batch_number: rpcData.batch_number ?? '',
        administered_date: administeredDate,
        next_due_date: validUntil,
        administered_by: rpcData.administered_by ?? '',
      });
      const digest =
        typeof rpcData.verification_hash === 'string' && rpcData.verification_hash.length > 0
          ? rpcData.verification_hash
          : await computeSha256Hex(canonical);

      setCert({
        certificateId: `PC-VAC-${cleanId.slice(0, 8).toUpperCase()}`,
        petName: rpcData.pet_name || 'Registered Companion',
        species: rpcData.pet_species
          ? rpcData.pet_species.charAt(0).toUpperCase() + rpcData.pet_species.slice(1)
          : 'Companion',
        breed: rpcData.pet_breed || 'Not specified',
        microchipId: rpcData.microchip_id || 'Not recorded',
        vaccineName: rpcData.vaccine_name,
        manufacturer: rpcData.manufacturer || 'Not recorded',
        batchLot: rpcData.batch_number || 'Not recorded',
        administeredDate,
        validUntil,
        vetName: rpcData.administered_by || 'Clinic Recorded',
        vetLicense: rpcData.vet_license || 'See Clinic',
        clinic: rpcData.clinic_name || 'PetConnect Partner Clinic',
        verificationDigest: digest,
      });
      setVerified(true);
    } catch {
      setErrorMsg(
        'Unable to reach the verification registry right now. Please check your connection and try again.'
      );
    } finally {
      setLoading(false);
    }
  }, []);

  useEffect(() => {
    const params = new URLSearchParams(window.location.search);
    const isDemo = params.get('demo') === 'true';

    let recordId = params.get('id') || params.get('vax_id');
    if (!recordId) {
      const pathSegments = window.location.pathname.split('/').filter(Boolean);
      const vIdx = pathSegments.findIndex((s) => s === 'verify');
      if (vIdx !== -1) {
        if (pathSegments[vIdx + 1] === 'vaccine' && pathSegments[vIdx + 2]) {
          recordId = pathSegments[vIdx + 2];
        } else if (pathSegments[vIdx + 1] && pathSegments[vIdx + 1] !== 'vaccine') {
          recordId = pathSegments[vIdx + 1];
        }
      }
    }

    if (isDemo) {
      setCert(DEMO_CERTIFICATE);
      setVerified(false);
      setHasSearched(true);
      return;
    }

    if (recordId) {
      setQueryCode(recordId);
      fetchVaccineRecord(recordId);
    }
  }, [fetchVaccineRecord]);

  const handleVerify = (e: React.FormEvent) => {
    e.preventDefault();
    const trimmed = queryCode.trim();
    if (trimmed.length < 4) {
      setErrorMsg('Please enter a valid Certificate or Vaccine record ID.');
      return;
    }
    fetchVaccineRecord(trimmed);
  };

  return (
    <div style={{ maxWidth: '880px', margin: '0 auto', padding: '40px 24px 80px' }}>
      {/* Header */}
      <div style={{ textAlign: 'center', marginBottom: '40px' }}>
        <div
          style={{
            display: 'inline-flex',
            alignItems: 'center',
            gap: '8px',
            padding: '6px 14px',
            borderRadius: 'var(--radius-full)',
            background: 'rgba(16, 185, 129, 0.12)',
            border: '1px solid rgba(16, 185, 129, 0.3)',
            color: 'var(--primary)',
            fontSize: '0.82rem',
            fontFamily: 'var(--font-mono)',
            fontWeight: 700,
            marginBottom: '16px',
          }}
        >
          <ShieldCheck size={16} />
          <span>IMMUNIZATION REGISTRY VERIFICATION</span>
        </div>
        <h1
          style={{
            fontSize: 'clamp(2rem, 4vw, 3rem)',
            fontWeight: 900,
            letterSpacing: '-0.03em',
            marginBottom: '12px',
          }}
        >
          Official Immunization & Rabies Certificate
        </h1>
        <p style={{ color: 'var(--text-secondary)', fontSize: '1rem', maxWidth: '620px', margin: '0 auto' }}>
          Look up a vaccination record directly against the PetConnect database. URL parameters cannot alter verified record contents.
        </p>
      </div>

      {/* Search / Lookup Bar */}
      <form onSubmit={handleVerify} style={{ marginBottom: '36px' }}>
        <div
          style={{
            display: 'flex',
            gap: '10px',
            backgroundColor: 'var(--bg-surface)',
            padding: '8px',
            borderRadius: '14px',
            border: '1px solid var(--border-medium)',
            boxShadow: 'var(--shadow-md)',
          }}
        >
          <div style={{ display: 'flex', alignItems: 'center', paddingLeft: '12px', color: 'var(--text-muted)' }}>
            <Search size={20} />
          </div>
          <input
            type="text"
            placeholder="Enter Vaccination Record ID (UUID from certificate QR)"
            value={queryCode}
            onChange={(e) => setQueryCode(e.target.value)}
            aria-label="Vaccination Record ID"
            style={{
              flex: 1,
              backgroundColor: 'transparent',
              border: 'none',
              color: 'var(--text-primary)',
              fontSize: '0.95rem',
              outline: 'none',
            }}
          />
          <button
            type="submit"
            disabled={loading}
            style={{
              padding: '12px 24px',
              borderRadius: '10px',
              backgroundColor: 'var(--primary)',
              color: '#FFFFFF',
              fontWeight: 700,
              fontSize: '0.92rem',
              opacity: loading ? 0.7 : 1,
            }}
          >
            {loading ? 'Checking...' : 'Verify Certificate'}
          </button>
        </div>
      </form>

      {/* Loading */}
      {loading && (
        <div className="flat-card" style={{ padding: '48px 24px', textAlign: 'center' }}>
          <Loader2 size={32} color="var(--primary)" style={{ margin: '0 auto 12px', animation: 'spin 1s linear infinite' }} />
          <p style={{ color: 'var(--text-secondary)' }}>Verifying record directly against Supabase registry...</p>
        </div>
      )}

      {/* Not found / Error */}
      {!loading && errorMsg && (
        <div
          className="flat-card"
          style={{
            padding: '32px',
            borderColor: 'rgba(194, 81, 45, 0.35)',
            backgroundColor: 'var(--danger-subtle)',
          }}
        >
          <div style={{ display: 'flex', alignItems: 'flex-start', gap: '14px' }}>
            <AlertCircle size={24} color="var(--danger)" style={{ flexShrink: 0, marginTop: '2px' }} />
            <div>
              <h2 style={{ fontSize: '1.1rem', fontWeight: 600, color: 'var(--danger)', marginBottom: '6px' }}>
                Certificate Not Verified
              </h2>
              <p style={{ fontSize: '0.92rem', color: 'var(--text-secondary)', lineHeight: 1.6 }}>
                {errorMsg}
              </p>
            </div>
          </div>
        </div>
      )}

      {/* Empty prompt state */}
      {!loading && !hasSearched && !cert && (
        <div className="flat-card" style={{ padding: '40px 24px', textAlign: 'center' }}>
          <ShieldCheck size={36} color="var(--text-muted)" style={{ margin: '0 auto 12px' }} />
          <h2 style={{ fontSize: '1.15rem', fontWeight: 700, marginBottom: '6px' }}>
            Scan a Vaccination QR or Enter a Record ID
          </h2>
          <p style={{ color: 'var(--text-muted)', fontSize: '0.9rem' }}>
            Only records confirmed by the authoritative PetConnect registry are marked authentic.
          </p>
        </div>
      )}

      {/* Certificate Card */}
      {!loading && cert && (
        <div
          className="flat-card"
          style={{
            padding: '36px',
            position: 'relative',
            overflow: 'hidden',
            borderRadius: 'var(--radius-lg)',
          }}
        >
          {cert.isDemo && (
            <div
              style={{
                padding: '10px 14px',
                marginBottom: '20px',
                borderRadius: '8px',
                backgroundColor: 'var(--accent-amber-subtle)',
                border: '1px solid var(--accent-amber)',
                color: 'var(--accent-amber)',
                fontSize: '0.82rem',
                fontWeight: 700,
              }}
            >
              DEMO PREVIEW — Sample data only. Not a valid clinical or travel certificate.
            </div>
          )}

          {/* Header */}
          <div
            style={{
              display: 'flex',
              alignItems: 'center',
              justifyContent: 'space-between',
              flexWrap: 'wrap',
              gap: '16px',
              paddingBottom: '24px',
              borderBottom: '1px solid var(--border-subtle)',
              marginBottom: '28px',
            }}
          >
            <div style={{ display: 'flex', alignItems: 'center', gap: '14px' }}>
              <div
                style={{
                  width: '48px',
                  height: '48px',
                  borderRadius: '12px',
                  backgroundColor: verified ? 'rgba(16, 185, 129, 0.15)' : 'var(--accent-amber-subtle)',
                  display: 'flex',
                  alignItems: 'center',
                  justifyContent: 'center',
                  color: verified ? 'var(--primary)' : 'var(--accent-amber)',
                }}
              >
                <Award size={26} />
              </div>
              <div>
                <div style={{ display: 'flex', alignItems: 'center', gap: '8px', flexWrap: 'wrap' }}>
                  <span style={{ fontFamily: 'var(--font-mono)', fontWeight: 800, fontSize: '1.05rem', color: 'var(--text-primary)' }}>
                    {cert.certificateId}
                  </span>
                  <span
                    className={`pill-badge ${verified ? 'success' : 'amber'}`}
                  >
                    {verified ? 'VERIFIED RECORD' : 'DEMO ONLY'}
                  </span>
                </div>
                <div style={{ fontSize: '0.8rem', color: 'var(--text-muted)' }}>
                  {verified
                    ? 'Confirmed directly from the PetConnect registry'
                    : 'Preview mode — do not rely on this sample for compliance'}
                </div>
              </div>
            </div>

            <div style={{ textAlign: 'right' }}>
              <div style={{ fontSize: '0.72rem', color: 'var(--text-muted)' }}>VALID UNTIL</div>
              <div style={{ fontFamily: 'var(--font-mono)', fontWeight: 800, fontSize: '1rem', color: verified ? 'var(--primary)' : 'var(--accent-amber)' }}>
                {cert.validUntil}
              </div>
            </div>
          </div>

          {/* Details */}
          <div
            style={{
              display: 'grid',
              gridTemplateColumns: 'repeat(auto-fit, minmax(220px, 1fr))',
              gap: '20px',
              marginBottom: '28px',
            }}
          >
            <div>
              <div style={{ fontSize: '0.75rem', color: 'var(--text-muted)', marginBottom: '4px' }}>PATIENT / COMPANION</div>
              <div style={{ fontWeight: 800, fontSize: '1.1rem', color: 'var(--text-primary)' }}>{cert.petName}</div>
              <div style={{ fontSize: '0.82rem', color: 'var(--text-secondary)' }}>{cert.species} • {cert.breed}</div>
            </div>
            <div>
              <div style={{ fontSize: '0.75rem', color: 'var(--text-muted)', marginBottom: '4px' }}>MICROCHIP TRANSPONDER</div>
              <div style={{ fontFamily: 'var(--font-mono)', fontWeight: 700, fontSize: '0.92rem', color: 'var(--primary)' }}>
                {cert.microchipId}
              </div>
            </div>
            <div>
              <div style={{ fontSize: '0.75rem', color: 'var(--text-muted)', marginBottom: '4px' }}>ADMINISTERED DATE</div>
              <div style={{ fontWeight: 700, fontSize: '0.95rem', color: 'var(--text-primary)' }}>{cert.administeredDate}</div>
            </div>
          </div>

          <div
            style={{
              padding: '20px',
              borderRadius: '12px',
              backgroundColor: 'var(--bg-inset)',
              border: '1px solid var(--border-subtle)',
              marginBottom: '28px',
            }}
          >
            <div style={{ display: 'flex', justifyContent: 'space-between', marginBottom: '8px', gap: '12px' }}>
              <span style={{ fontSize: '0.85rem', color: 'var(--text-muted)' }}>Vaccine Formulation:</span>
              <span style={{ fontWeight: 700, fontSize: '0.9rem', textAlign: 'right' }}>{cert.vaccineName}</span>
            </div>
            <div style={{ display: 'flex', justifyContent: 'space-between', marginBottom: '8px', gap: '12px' }}>
              <span style={{ fontSize: '0.85rem', color: 'var(--text-muted)' }}>Manufacturer:</span>
              <span style={{ fontWeight: 600, fontSize: '0.9rem', textAlign: 'right' }}>{cert.manufacturer}</span>
            </div>
            <div style={{ display: 'flex', justifyContent: 'space-between', gap: '12px' }}>
              <span style={{ fontSize: '0.85rem', color: 'var(--text-muted)' }}>Batch / Lot Number:</span>
              <span style={{ fontFamily: 'var(--font-mono)', fontWeight: 700, color: 'var(--primary)' }}>{cert.batchLot}</span>
            </div>
          </div>

          <div
            style={{
              display: 'flex',
              flexWrap: 'wrap',
              justifyContent: 'space-between',
              alignItems: 'center',
              gap: '16px',
              paddingBottom: '24px',
              borderBottom: '1px solid var(--border-subtle)',
              marginBottom: '24px',
            }}
          >
            <div>
              <div style={{ fontSize: '0.75rem', color: 'var(--text-muted)' }}>VETERINARY PRACTITIONER / CLINIC</div>
              <div style={{ fontWeight: 800, fontSize: '0.98rem' }}>{cert.vetName}</div>
              <div style={{ fontSize: '0.8rem', color: 'var(--text-muted)' }}>
                License: {cert.vetLicense} • {cert.clinic}
              </div>
            </div>
            {verified && (
              <div style={{ display: 'flex', alignItems: 'center', gap: '6px', color: 'var(--primary)', fontWeight: 700, fontSize: '0.85rem' }}>
                <CheckCircle2 size={18} />
                <span>REGISTRY CONFIRMED</span>
              </div>
            )}
          </div>

          <div
            style={{
              display: 'flex',
              alignItems: 'center',
              gap: '8px',
              fontSize: '0.75rem',
              fontFamily: 'var(--font-mono)',
              color: 'var(--text-muted)',
              wordBreak: 'break-all',
            }}
          >
            <Lock size={14} color={verified ? 'var(--primary)' : 'var(--accent-amber)'} style={{ flexShrink: 0 }} />
            <span>RECORD DIGEST (SHA-256): {cert.verificationDigest}</span>
          </div>
        </div>
      )}
    </div>
  );
};
