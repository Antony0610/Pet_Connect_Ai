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
import { AppDownloadBanner } from '../components/AppDownloadBanner';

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
      const { data: rpcData, error: rpcErr } = await supabase.rpc(
        'get_public_vaccine_certificate',
        { p_vaccine_id: cleanId },
      );

      if (rpcErr || !rpcData || !rpcData.vaccine_name) {
        setErrorMsg(
          'No matching vaccination certificate was found in the PetConnect registry. Please double-check the Certificate ID or scan the original QR code.',
        );
        return;
      }

      const administeredDate = rpcData.administered_date
        ? String(rpcData.administered_date).split('T')[0]
        : 'Not recorded';
      const validUntil = rpcData.next_due_date
        ? String(rpcData.next_due_date).split('T')[0]
        : 'Not specified';

      const digest =
        typeof rpcData.verification_hash === 'string' &&
        rpcData.verification_hash.length > 0
          ? rpcData.verification_hash
          : 'Not provided by registry';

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
        'Unable to reach the verification registry right now. Please check your connection and try again.',
      );
    } finally {
      setLoading(false);
    }
  }, []);

  const syncFromLocation = useCallback(() => {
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
      setErrorMsg(null);
      return;
    }

    if (recordId) {
      setQueryCode(recordId);
      fetchVaccineRecord(recordId);
    } else {
      setCert(null);
      setVerified(false);
      setErrorMsg(null);
      setHasSearched(false);
    }
  }, [fetchVaccineRecord]);

  useEffect(() => {
    syncFromLocation();
    window.addEventListener('popstate', syncFromLocation);
    return () => window.removeEventListener('popstate', syncFromLocation);
  }, [syncFromLocation]);

  const handleVerify = (e: React.FormEvent) => {
    e.preventDefault();
    const trimmed = queryCode.trim();
    if (trimmed.length < 4) {
      setErrorMsg('Please enter a valid Certificate or Vaccine record ID.');
      return;
    }
    const nextUrl = `/verify?id=${encodeURIComponent(trimmed)}`;
    if (window.location.pathname + window.location.search !== nextUrl) {
      window.history.pushState({}, '', nextUrl);
    }
    fetchVaccineRecord(trimmed);
  };

  return (
    <div className="page-shell-narrow">
      {/* Header */}
      <div style={{ textAlign: 'center', marginBottom: '32px' }}>
        <span className="pill-badge success" style={{ marginBottom: '14px' }}>
          <ShieldCheck size={14} aria-hidden="true" />
          <span>Immunization Registry Verification</span>
        </span>
        <h1
          style={{
            fontSize: 'clamp(1.9rem, 4vw, 2.75rem)',
            fontWeight: 500,
            letterSpacing: '-0.03em',
            marginBottom: '10px',
          }}
        >
          Official Immunization &amp; Rabies Certificate
        </h1>
        <p
          style={{
            color: 'var(--text-secondary)',
            fontSize: '0.98rem',
            maxWidth: '600px',
            margin: '0 auto',
          }}
        >
          Look up a vaccination record directly against the PetConnect database. URL parameters cannot alter verified record contents.
        </p>
      </div>

      {/* Search / Lookup Bar */}
      <form onSubmit={handleVerify} style={{ marginBottom: '28px' }}>
        <div className="search-bar-shell">
          <div
            style={{
              display: 'flex',
              alignItems: 'center',
              gap: '10px',
              flex: '1 1 220px',
              minWidth: 0,
              paddingLeft: '8px',
            }}
          >
            <Search size={18} color="var(--text-muted)" style={{ flexShrink: 0 }} aria-hidden="true" />
            <input
              type="text"
              placeholder="Enter Vaccination Record ID (UUID from certificate QR)"
              value={queryCode}
              onChange={(e) => {
                setQueryCode(e.target.value);
                if (errorMsg) setErrorMsg(null);
              }}
              aria-label="Vaccination Record ID"
              style={{
                flex: 1,
                minWidth: 0,
                backgroundColor: 'transparent',
                border: 'none',
                color: 'var(--text-primary)',
                fontSize: '0.94rem',
                padding: '10px 4px',
                outline: 'none',
              }}
            />
          </div>
          <button
            type="submit"
            disabled={loading}
            className="btn-primary"
            style={{ flexShrink: 0, padding: '10px 20px', fontSize: '0.9rem' }}
          >
            {loading ? (
              <>
                <Loader2 size={16} style={{ animation: 'spin 1s linear infinite' }} />
                <span>Checking...</span>
              </>
            ) : (
              <span>Verify Certificate</span>
            )}
          </button>
        </div>
      </form>

      {/* Loading Skeleton */}
      {loading && (
        <div className="flat-card" style={{ padding: '32px' }} aria-busy="true">
          <div style={{ display: 'flex', justifyContent: 'space-between', marginBottom: '24px', gap: '16px' }}>
            <div className="skeleton-shimmer" style={{ width: '50%', height: '42px' }} />
            <div className="skeleton-shimmer" style={{ width: '120px', height: '42px' }} />
          </div>
          <div className="skeleton-shimmer" style={{ height: '104px', borderRadius: '12px', marginBottom: '18px' }} />
          <div className="skeleton-shimmer" style={{ height: '24px', width: '75%' }} />
        </div>
      )}

      {/* Not found / Error */}
      {!loading && errorMsg && (
        <div
          role="alert"
          className="flat-card"
          style={{
            padding: '26px',
            borderColor: 'color-mix(in srgb, var(--danger) 40%, transparent)',
            backgroundColor: 'var(--danger-subtle)',
          }}
        >
          <div style={{ display: 'flex', alignItems: 'flex-start', gap: '12px' }}>
            <AlertCircle
              size={22}
              color="var(--danger)"
              style={{ flexShrink: 0, marginTop: '2px' }}
              aria-hidden="true"
            />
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
      {!loading && !hasSearched && !cert && !errorMsg && (
        <div className="flat-card" style={{ padding: '36px 24px', textAlign: 'center' }}>
          <ShieldCheck
            size={34}
            color="var(--text-muted)"
            style={{ margin: '0 auto 12px' }}
            aria-hidden="true"
          />
          <h2 style={{ fontSize: '1.2rem', fontWeight: 600, marginBottom: '6px' }}>
            Scan a Vaccination QR or Enter a Record ID
          </h2>
          <p style={{ color: 'var(--text-muted)', fontSize: '0.9rem', maxWidth: '460px', margin: '0 auto' }}>
            Only records confirmed by the authoritative PetConnect registry are marked authentic.
          </p>
        </div>
      )}

      {/* Certificate Card */}
      {!loading && cert && (
        <div
          className="flat-card animate-slide-up"
          style={{ padding: 'clamp(22px, 4vw, 34px)' }}
        >
          {cert.isDemo && (
            <div
              role="note"
              style={{
                padding: '10px 14px',
                marginBottom: '18px',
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

          <div
            style={{
              display: 'flex',
              alignItems: 'center',
              justifyContent: 'space-between',
              flexWrap: 'wrap',
              gap: '16px',
              paddingBottom: '20px',
              borderBottom: '1px solid var(--border-subtle)',
              marginBottom: '24px',
            }}
          >
            <div style={{ display: 'flex', alignItems: 'center', gap: '14px' }}>
              <div
                style={{
                  width: '48px',
                  height: '48px',
                  borderRadius: '12px',
                  backgroundColor: verified
                    ? 'var(--primary-subtle)'
                    : 'var(--accent-amber-subtle)',
                  display: 'flex',
                  alignItems: 'center',
                  justifyContent: 'center',
                  color: verified ? 'var(--primary)' : 'var(--accent-amber)',
                  flexShrink: 0,
                }}
              >
                <Award size={24} aria-hidden="true" />
              </div>
              <div>
                <div style={{ display: 'flex', alignItems: 'center', gap: '8px', flexWrap: 'wrap' }}>
                  <span
                    style={{
                      fontFamily: 'var(--font-mono)',
                      fontWeight: 700,
                      fontSize: '1rem',
                      color: 'var(--text-primary)',
                    }}
                  >
                    {cert.certificateId}
                  </span>
                  <span className={`pill-badge ${verified ? 'success' : 'amber'}`}>
                    {verified ? 'VERIFIED RECORD' : 'DEMO ONLY'}
                  </span>
                </div>
                <div style={{ fontSize: '0.8rem', color: 'var(--text-muted)', marginTop: '2px' }}>
                  {verified
                    ? 'Confirmed directly from the PetConnect registry'
                    : 'Preview mode — do not rely on this sample for compliance'}
                </div>
              </div>
            </div>

            <div>
              <div className="eyebrow-mono" style={{ fontSize: '0.68rem' }}>
                Valid Until
              </div>
              <div
                style={{
                  fontFamily: 'var(--font-mono)',
                  fontWeight: 700,
                  fontSize: '0.98rem',
                  color: verified ? 'var(--primary)' : 'var(--accent-amber)',
                  marginTop: '2px',
                }}
              >
                {cert.validUntil}
              </div>
            </div>
          </div>

          <div
            style={{
              display: 'grid',
              gridTemplateColumns: 'repeat(auto-fit, minmax(min(100%, 200px), 1fr))',
              gap: '18px',
              marginBottom: '22px',
            }}
          >
            <div>
              <div className="eyebrow-mono" style={{ fontSize: '0.68rem', marginBottom: '4px' }}>
                Patient / Companion
              </div>
              <div style={{ fontWeight: 700, fontSize: '1.08rem', color: 'var(--text-primary)' }}>
                {cert.petName}
              </div>
              <div style={{ fontSize: '0.84rem', color: 'var(--text-secondary)' }}>
                {cert.species} · {cert.breed}
              </div>
            </div>
            <div>
              <div className="eyebrow-mono" style={{ fontSize: '0.68rem', marginBottom: '4px' }}>
                Microchip Transponder
              </div>
              <div
                style={{
                  fontFamily: 'var(--font-mono)',
                  fontWeight: 700,
                  fontSize: '0.92rem',
                  color: 'var(--primary)',
                }}
              >
                {cert.microchipId}
              </div>
            </div>
            <div>
              <div className="eyebrow-mono" style={{ fontSize: '0.68rem', marginBottom: '4px' }}>
                Administered Date
              </div>
              <div style={{ fontWeight: 700, fontSize: '0.95rem', color: 'var(--text-primary)' }}>
                {cert.administeredDate}
              </div>
            </div>
          </div>

          <div
            style={{
              padding: '18px',
              borderRadius: '12px',
              backgroundColor: 'var(--bg-inset)',
              border: '1px solid var(--border-subtle)',
              marginBottom: '22px',
              display: 'flex',
              flexDirection: 'column',
              gap: '8px',
            }}
          >
            <div style={{ display: 'flex', justifyContent: 'space-between', gap: '12px', flexWrap: 'wrap' }}>
              <span style={{ fontSize: '0.85rem', color: 'var(--text-muted)' }}>Vaccine Formulation</span>
              <span style={{ fontWeight: 700, fontSize: '0.9rem' }}>{cert.vaccineName}</span>
            </div>
            <div style={{ display: 'flex', justifyContent: 'space-between', gap: '12px', flexWrap: 'wrap' }}>
              <span style={{ fontSize: '0.85rem', color: 'var(--text-muted)' }}>Manufacturer</span>
              <span style={{ fontWeight: 600, fontSize: '0.9rem' }}>{cert.manufacturer}</span>
            </div>
            <div style={{ display: 'flex', justifyContent: 'space-between', gap: '12px', flexWrap: 'wrap' }}>
              <span style={{ fontSize: '0.85rem', color: 'var(--text-muted)' }}>Batch / Lot Number</span>
              <span style={{ fontFamily: 'var(--font-mono)', fontWeight: 700, color: 'var(--primary)' }}>
                {cert.batchLot}
              </span>
            </div>
          </div>

          <div
            style={{
              display: 'flex',
              flexWrap: 'wrap',
              justifyContent: 'space-between',
              alignItems: 'center',
              gap: '14px',
              paddingBottom: '20px',
              borderBottom: '1px solid var(--border-subtle)',
              marginBottom: '18px',
            }}
          >
            <div>
              <div className="eyebrow-mono" style={{ fontSize: '0.68rem', marginBottom: '2px' }}>
                Veterinary Practitioner / Clinic
              </div>
              <div style={{ fontWeight: 700, fontSize: '0.96rem' }}>{cert.vetName}</div>
              <div style={{ fontSize: '0.82rem', color: 'var(--text-muted)' }}>
                License: {cert.vetLicense} · {cert.clinic}
              </div>
            </div>
            {verified && (
              <div
                style={{
                  display: 'flex',
                  alignItems: 'center',
                  gap: '6px',
                  color: 'var(--primary)',
                  fontWeight: 700,
                  fontSize: '0.82rem',
                  fontFamily: 'var(--font-mono)',
                }}
              >
                <CheckCircle2 size={16} aria-hidden="true" />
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
            <Lock
              size={14}
              color={verified ? 'var(--primary)' : 'var(--accent-amber)'}
              style={{ flexShrink: 0 }}
              aria-hidden="true"
            />
            <span>RECORD DIGEST (SHA-256): {cert.verificationDigest}</span>
          </div>
        </div>
      )}

      <AppDownloadBanner
        title="Keep vaccine records & reminders synced in-app"
        description="Log shots, share PDF health passports, and verify boosters directly from the PetConnect AI mobile app."
      />
    </div>
  );
};
