import React, { useState, useEffect, useCallback, useRef } from 'react';
import {
  Radio,
  MapPin,
  Clock,
  Phone,
  Eye,
  CheckCircle2,
  X,
  RefreshCw,
  AlertCircle,
  Info,
  Loader2,
} from 'lucide-react';
import { supabase } from '../lib/supabase';
import { MissingPetReport } from '../types';
import { usePointerSheen } from '../hooks/useMotion';
import { Modal } from '../components/Modal';
import { AppDownloadBanner } from '../components/AppDownloadBanner';

interface MissingPetsPageProps {
  navigate: (route: string) => void;
}

interface MissingPetReportWithOwner extends MissingPetReport {
  owner_id?: string | null;
}

function formatAlertDate(raw?: string | null): string {
  if (!raw) return 'Date not recorded';
  const parsed = new Date(raw);
  if (Number.isNaN(parsed.getTime())) return 'Date not recorded';
  return parsed.toLocaleDateString('en-IN', {
    day: 'numeric',
    month: 'short',
    year: 'numeric',
  });
}

function formatReward(raw?: unknown): string | undefined {
  if (raw === null || raw === undefined) return undefined;
  const text = String(raw).trim();
  if (!text) return undefined;
  return text.startsWith('₹') ? text : `₹${text}`;
}

function safeImageUrl(raw?: unknown): string {
  return typeof raw === 'string' && /^https?:\/\//i.test(raw) ? raw : '';
}

function normalizeSpecies(raw?: string | null): 'Dog' | 'Cat' | 'Other' {
  if (!raw) return 'Other';
  const lower = raw.toLowerCase();
  if (lower.includes('cat')) return 'Cat';
  if (lower.includes('dog')) return 'Dog';
  return 'Other';
}

export const MissingPetsPage: React.FC<MissingPetsPageProps> = () => {
  const [reports, setReports] = useState<MissingPetReportWithOwner[]>([]);
  const [loading, setLoading] = useState(true);
  const [fetchError, setFetchError] = useState<string | null>(null);
  const [filterSpecies, setFilterSpecies] = useState<'All' | 'Dog' | 'Cat' | 'Other'>('All');
  const [failedImages, setFailedImages] = useState<Record<string, boolean>>({});

  const [sightingModalPet, setSightingModalPet] = useState<MissingPetReportWithOwner | null>(null);
  const [sightingLocation, setSightingLocation] = useState('');
  const [sightingNotes, setSightingNotes] = useState('');
  const [submittingSighting, setSubmittingSighting] = useState(false);
  const [sightingSuccess, setSightingSuccess] = useState(false);
  const [sightingError, setSightingError] = useState<string | null>(null);
  const closeTimerRef = useRef<ReturnType<typeof setTimeout> | null>(null);
  const handleSheen = usePointerSheen();

  useEffect(() => {
    return () => {
      if (closeTimerRef.current) clearTimeout(closeTimerRef.current);
    };
  }, []);

  const resetAndCloseModal = useCallback(() => {
    if (closeTimerRef.current) clearTimeout(closeTimerRef.current);
    setSightingModalPet(null);
    setSightingLocation('');
    setSightingNotes('');
    setSightingSuccess(false);
    setSightingError(null);
    setSubmittingSighting(false);
  }, []);

  const loadAlerts = useCallback(async () => {
    setLoading(true);
    setFetchError(null);
    const params = new URLSearchParams(window.location.search);
    let alertId = params.get('id') || params.get('alert_id');

    if (!alertId) {
      const pathSegments = window.location.pathname.split('/').filter(Boolean);
      const mIdx = pathSegments.findIndex((s) => s === 'missing');
      if (mIdx !== -1 && pathSegments[mIdx + 1]) {
        alertId = pathSegments[mIdx + 1];
      }
    }

    const collected: MissingPetReportWithOwner[] = [];

    try {
      if (alertId && !alertId.startsWith('demo')) {
        let fetchedSingle = false;
        try {
          const { data: rpcData, error: rpcErr } = await supabase.rpc('get_public_lost_pet_alert', {
            p_id: alertId,
          });

          if (rpcData && !rpcErr && rpcData.pet_name) {
            collected.push({
              id: rpcData.alert_id || alertId,
              pet_name: rpcData.pet_name,
              species: normalizeSpecies(rpcData.pet_species),
              breed: rpcData.pet_breed || 'Not specified',
              last_seen_location: rpcData.last_seen_location || 'Location not recorded',
              last_seen_time: formatAlertDate(rpcData.last_seen_time || rpcData.created_at),
              reward_amount: formatReward(rpcData.reward_amount),
              contact_phone: rpcData.contact_phone || '',
              distinctive_marks: rpcData.description || 'No additional description provided.',
              image_url: safeImageUrl(rpcData.pet_image_url),
              status: 'ACTIVE',
              owner_id: null,
            });
            fetchedSingle = true;
          }
        } catch {
          // Fall through to table lookup
        }

        if (!fetchedSingle) {
          const { data: aRow } = await supabase
            .from('lost_pet_alerts')
            .select('*, pets(*, profiles:owner_id(full_name, phone, city))')
            .eq('id', alertId)
            .maybeSingle();

          if (aRow) {
            const pet = aRow.pets || {};
            const ownerProf = pet.profiles || {};
            collected.push({
              id: aRow.id,
              pet_name: pet.name || 'Unnamed Pet',
              species: normalizeSpecies(pet.species),
              breed: pet.breed || 'Not specified',
              last_seen_location: aRow.last_seen_location || ownerProf.city || 'Location not recorded',
              last_seen_time: formatAlertDate(aRow.last_seen_time || aRow.created_at),
              reward_amount: formatReward(aRow.reward_amount),
              contact_phone: aRow.contact_phone || ownerProf.phone || '',
              distinctive_marks: aRow.description || 'No additional description provided.',
              image_url: safeImageUrl(pet.image_url),
              status: 'ACTIVE',
              owner_id: aRow.owner_id || pet.owner_id || null,
            });
          }
        }
      }

      const { data: dbAlerts, error: listErr } = await supabase
        .from('lost_pet_alerts')
        .select('*, pets(name, species, breed, image_url)')
        .in('alert_status', ['ACTIVE', 'active'])
        .order('created_at', { ascending: false })
        .limit(20);

      if (listErr) {
        throw new Error(listErr.message);
      }

      if (Array.isArray(dbAlerts)) {
        const existingIds = new Set(collected.map((p) => p.id));
        for (const a of dbAlerts) {
          if (existingIds.has(a.id)) continue;
          const pet = a.pets || {};
          collected.push({
            id: a.id,
            pet_name: pet.name || a.pet_name || 'Unnamed Pet',
            species: normalizeSpecies(pet.species || a.species),
            breed: pet.breed || 'Not specified',
            last_seen_location: a.last_seen_location || 'Location not recorded',
            last_seen_time: formatAlertDate(a.last_seen_time || a.created_at),
            reward_amount: formatReward(a.reward_amount),
            contact_phone: a.contact_phone || '',
            distinctive_marks: a.description || 'No additional description provided.',
            image_url: safeImageUrl(pet.image_url),
            status: 'ACTIVE',
            owner_id: a.owner_id || null,
          });
        }
      }

      setReports(collected);
    } catch (err: any) {
      console.error('Error loading lost pet alerts:', err);
      setReports(collected);
      setFetchError(err?.message || 'Unable to load active alerts from Supabase.');
    } finally {
      setLoading(false);
    }
  }, []);

  useEffect(() => {
    loadAlerts();
    const onPop = () => loadAlerts();
    window.addEventListener('popstate', onPop);
    return () => window.removeEventListener('popstate', onPop);
  }, [loadAlerts]);

  const handleSubmitSighting = async (e: React.FormEvent) => {
    e.preventDefault();
    if (!sightingLocation.trim() || !sightingModalPet || submittingSighting) return;
    setSightingError(null);
    setSubmittingSighting(true);

    try {
      let sent = false;
      try {
        const { data: rpcRes, error: rpcErr } = await supabase.rpc('submit_public_lost_sighting', {
          p_id: sightingModalPet.id,
          p_location: sightingLocation.trim(),
          p_reporter_name: 'Community Helper',
          p_reporter_phone: null,
          p_notes: sightingNotes.trim() || 'Sighting reported via public web portal',
        });
        if (rpcRes && !rpcErr && rpcRes.success) {
          sent = true;
        }
      } catch {
        // Fall back to direct insert
      }

      if (!sent && sightingModalPet.id.length === 36) {
        const { error: insertErr } = await supabase.from('lost_pet_sightings').insert([
          {
            alert_id: sightingModalPet.id,
            sighting_location: sightingLocation.trim(),
            reporter_name: 'Community Helper',
            notes: sightingNotes.trim() || 'Sighting reported via public web portal',
            status: 'pending',
          },
        ]);
        if (insertErr) {
          throw new Error(insertErr.message);
        }
        sent = true;
      }

      if (!sent) {
        throw new Error(
          'Unable to record sighting for this alert ID. Please retry or contact the guardian directly.',
        );
      }

      // Scoped strictly to THIS alert's owner_id (never a shared component-level state!)
      if (sightingModalPet.owner_id) {
        try {
          await supabase.from('user_notifications').insert([
            {
              user_id: sightingModalPet.owner_id,
              title: `Sighting Reported: ${sightingModalPet.pet_name}`,
              body: `Spotted at: ${sightingLocation.trim()}. Tap to view details.`,
              notification_type: 'LOST_PET',
              is_read: false,
              payload: {
                alert_id: sightingModalPet.id,
                location: sightingLocation.trim(),
                notes: sightingNotes.trim(),
              },
            },
          ]);
        } catch {
          // Non-fatal notification failure
        }
      }

      setReports((prev) =>
        prev.map((p) =>
          p.id === sightingModalPet.id ? { ...p, status: 'SIGHTING_REPORTED' } : p,
        ),
      );

      setSightingSuccess(true);
      closeTimerRef.current = setTimeout(resetAndCloseModal, 2000);
    } catch (err: any) {
      setSightingError(err?.message || 'Unable to submit sighting. Please try again.');
    } finally {
      setSubmittingSighting(false);
    }
  };

  const filteredReports = reports.filter((r) =>
    filterSpecies === 'All' ? true : r.species === filterSpecies,
  );

  // Keep radar blips strictly within safe inner padding (22%..78%) so labels never clip.
  const radarBlips = filteredReports.slice(0, 6).map((pet, idx) => {
    const angle = (idx * 137.5 * Math.PI) / 180;
    const rx = 20 + (idx % 3) * 8;
    const ry = 18 + (idx % 2) * 10;
    const x = Math.min(78, Math.max(22, 50 + Math.cos(angle) * rx));
    const y = Math.min(74, Math.max(20, 48 + Math.sin(angle) * ry));
    return { pet, top: `${y}%`, left: `${x}%` };
  });

  return (
    <div className="page-shell">
      {/* Header */}
      <div
        style={{
          marginBottom: '28px',
          display: 'flex',
          flexWrap: 'wrap',
          justifyContent: 'space-between',
          alignItems: 'flex-end',
          gap: '18px',
        }}
      >
        <div>
          <span className="pill-badge" style={{ marginBottom: '12px', color: 'var(--secondary)' }}>
            <Radio size={14} aria-hidden="true" />
            <span>Community Lost Pet Radar</span>
          </span>
          <h1
            style={{
              fontSize: 'clamp(1.9rem, 4vw, 2.75rem)',
              fontWeight: 500,
              letterSpacing: '-0.03em',
            }}
          >
            Active Search &amp; Rescue Grid
          </h1>
          <p
            style={{
              color: 'var(--text-secondary)',
              maxWidth: '580px',
              fontSize: '0.98rem',
              marginTop: '8px',
            }}
          >
            Live missing pet alerts published from the PetConnect AI app. Only active database alerts appear here.
          </p>
        </div>

        <div style={{ display: 'flex', gap: '8px', alignItems: 'center', flexWrap: 'wrap' }}>
          {(['All', 'Dog', 'Cat', 'Other'] as const).map((sp) => {
            const active = filterSpecies === sp;
            return (
              <button
                key={sp}
                type="button"
                aria-pressed={active}
                onClick={() => setFilterSpecies(sp)}
                style={{
                  padding: '9px 15px',
                  minHeight: '40px',
                  borderRadius: '8px',
                  fontSize: '0.84rem',
                  fontWeight: 600,
                  backgroundColor: active ? 'var(--primary-subtle)' : 'var(--bg-inset)',
                  color: active ? 'var(--primary)' : 'var(--text-secondary)',
                  border: active
                    ? '1px solid var(--primary)'
                    : '1px solid var(--border-subtle)',
                  transition: 'all var(--transition-fast)',
                }}
              >
                {sp === 'All' ? 'All Pets' : sp === 'Other' ? 'Other' : `${sp}s`}
              </button>
            );
          })}

          <button
            type="button"
            onClick={loadAlerts}
            disabled={loading}
            className="btn-secondary"
            style={{ minHeight: '40px', padding: '8px 14px', fontSize: '0.84rem' }}
          >
            <RefreshCw
              size={14}
              style={{ animation: loading ? 'spin 1s linear infinite' : 'none' }}
              aria-hidden="true"
            />
            <span>{loading ? 'Syncing...' : 'Refresh'}</span>
          </button>
        </div>
      </div>

      {/* Interactive Radar Visualizer */}
      <div
        className="dossier-card"
        onMouseMove={handleSheen}
        style={{
          padding: '20px',
          marginBottom: '28px',
          display: 'flex',
          flexDirection: 'column',
          alignItems: 'center',
        }}
      >
        <div
          style={{
            width: '100%',
            maxWidth: '860px',
            height: '220px',
            borderRadius: '14px',
            backgroundColor: 'var(--bg-inset)',
            border: '1px solid var(--border-medium)',
            position: 'relative',
            overflow: 'hidden',
            display: 'flex',
            alignItems: 'center',
            justifyContent: 'center',
          }}
        >
          <div style={{ position: 'absolute', width: '80px', height: '80px', borderRadius: '50%', border: '1px dashed var(--border-medium)' }} />
          <div style={{ position: 'absolute', width: '160px', height: '160px', borderRadius: '50%', border: '1px dashed var(--border-medium)' }} />
          <div style={{ position: 'absolute', width: '240px', height: '240px', borderRadius: '50%', border: '1px dashed var(--border-subtle)' }} />

          <div
            aria-hidden="true"
            style={{
              position: 'absolute',
              width: '140px',
              height: '140px',
              borderRadius: '50%',
              background: 'radial-gradient(circle, var(--primary-glow) 0%, transparent 70%)',
              animation: 'radarWave 3.5s cubic-bezier(0, 0.2, 0.8, 1) infinite',
            }}
          />

          {radarBlips.map(({ pet, top, left }) => (
            <button
              key={pet.id}
              type="button"
              onClick={() => {
                setSightingError(null);
                setSightingSuccess(false);
                setSightingModalPet(pet);
              }}
              title={`Report sighting for ${pet.pet_name}`}
              style={{
                position: 'absolute',
                top,
                left,
                transform: 'translate(-50%, -50%)',
                display: 'inline-flex',
                alignItems: 'center',
                gap: '5px',
                padding: '4px 8px',
                borderRadius: '999px',
                backgroundColor: 'var(--bg-surface)',
                border: '1px solid var(--border-subtle)',
                boxShadow: 'var(--shadow-sm)',
                maxWidth: '140px',
              }}
            >
              <span
                style={{
                  width: '8px',
                  height: '8px',
                  borderRadius: '50%',
                  backgroundColor:
                    pet.status === 'ACTIVE' ? 'var(--danger)' : 'var(--accent-amber)',
                  flexShrink: 0,
                }}
              />
              <span
                style={{
                  fontSize: '0.7rem',
                  fontFamily: 'var(--font-mono)',
                  color: pet.status === 'ACTIVE' ? 'var(--danger)' : 'var(--accent-amber)',
                  fontWeight: 700,
                  overflow: 'hidden',
                  textOverflow: 'ellipsis',
                  whiteSpace: 'nowrap',
                }}
              >
                {pet.pet_name}
              </span>
            </button>
          ))}

          <div
            aria-hidden="true"
            style={{
              width: '26px',
              height: '26px',
              borderRadius: '50%',
              backgroundColor: 'var(--primary)',
              display: 'flex',
              alignItems: 'center',
              justifyContent: 'center',
              color: 'var(--on-primary)',
            }}
          >
            <Radio size={13} />
          </div>

          <div
            style={{
              position: 'absolute',
              bottom: '10px',
              left: '14px',
              right: '14px',
              fontSize: '0.7rem',
              fontFamily: 'var(--font-mono)',
              color: 'var(--text-muted)',
              display: 'flex',
              justifyContent: 'space-between',
              gap: '8px',
              flexWrap: 'wrap',
            }}
          >
            <span>LIVE FEED · ACTIVE ALERTS: {reports.length}</span>
            <span>Illustrative positions — tap a pin to report</span>
          </div>
        </div>
      </div>

      {/* States */}
      {loading ? (
        <div className="card-grid-responsive">
          {[0, 1, 2].map((i) => (
            <div key={i} className="dossier-card" style={{ padding: '22px' }}>
              <div className="skeleton-shimmer" style={{ height: '20px', width: '45%', marginBottom: '16px' }} />
              <div className="skeleton-shimmer" style={{ height: '84px', marginBottom: '16px' }} />
              <div className="skeleton-shimmer" style={{ height: '42px', borderRadius: '8px' }} />
            </div>
          ))}
        </div>
      ) : fetchError ? (
        <div
          className="dossier-card"
          role="alert"
          style={{
            textAlign: 'center',
            padding: '48px 24px',
            borderColor: 'color-mix(in srgb, var(--danger) 38%, transparent)',
          }}
        >
          <AlertCircle size={32} color="var(--danger)" style={{ margin: '0 auto 12px' }} />
          <h2 style={{ fontSize: '1.2rem', fontWeight: 600, marginBottom: '6px' }}>
            Unable to Load Lost Pet Alerts
          </h2>
          <p style={{ fontSize: '0.9rem', color: 'var(--text-secondary)', marginBottom: '18px' }}>
            {fetchError}
          </p>
          <button type="button" onClick={loadAlerts} className="btn-primary">
            <RefreshCw size={15} />
            <span>Retry</span>
          </button>
        </div>
      ) : filteredReports.length === 0 ? (
        <div className="dossier-card" style={{ textAlign: 'center', padding: '56px 24px' }}>
          <Info size={34} color="var(--text-muted)" style={{ margin: '0 auto 12px' }} />
          <h2 style={{ fontSize: '1.25rem', fontWeight: 600, marginBottom: '8px' }}>
            {reports.length === 0
              ? 'No Active Lost Pet Alerts'
              : `No Active ${filterSpecies} Alerts`}
          </h2>
          <p style={{ fontSize: '0.9rem', color: 'var(--text-muted)', maxWidth: '460px', margin: '0 auto' }}>
            {reports.length === 0
              ? 'Everyone appears safe right now. Real alerts triggered in the PetConnect AI app appear here automatically.'
              : 'Try switching back to "All Pets" to view other alerts.'}
          </p>
        </div>
      ) : (
        <div className="card-grid-responsive">
          {filteredReports.map((pet) => {
            const cleanPhone = (pet.contact_phone || '').replace(/[^0-9+]/g, '');
            const showImage = Boolean(pet.image_url) && !failedImages[pet.id];
            return (
              <div
                key={pet.id}
                className="dossier-card"
                onMouseMove={handleSheen}
                style={{ padding: '22px', display: 'flex', flexDirection: 'column' }}
              >
                <div
                  style={{
                    display: 'flex',
                    justifyContent: 'space-between',
                    alignItems: 'center',
                    marginBottom: '14px',
                    gap: '8px',
                    flexWrap: 'wrap',
                  }}
                >
                  <span className={`pill-badge ${pet.status === 'ACTIVE' ? 'danger' : 'amber'}`}>
                    {pet.status === 'ACTIVE' ? 'SEARCHING ACTIVE' : 'SIGHTING REPORTED'}
                  </span>

                  {pet.reward_amount && (
                    <span
                      style={{
                        fontSize: '0.8rem',
                        fontFamily: 'var(--font-mono)',
                        fontWeight: 700,
                        color: 'var(--primary)',
                      }}
                    >
                      REWARD: {pet.reward_amount}
                    </span>
                  )}
                </div>

                <div style={{ display: 'flex', gap: '14px', marginBottom: '14px' }}>
                  {showImage ? (
                    <img
                      src={pet.image_url}
                      alt={pet.pet_name}
                      onError={() =>
                        setFailedImages((prev) => ({ ...prev, [pet.id]: true }))
                      }
                      style={{
                        width: '86px',
                        height: '86px',
                        borderRadius: '12px',
                        objectFit: 'cover',
                        border: '1px solid var(--border-medium)',
                        flexShrink: 0,
                      }}
                    />
                  ) : (
                    <div
                      aria-hidden="true"
                      style={{
                        width: '86px',
                        height: '86px',
                        borderRadius: '12px',
                        backgroundColor: 'var(--bg-inset)',
                        border: '1px solid var(--border-subtle)',
                        display: 'flex',
                        alignItems: 'center',
                        justifyContent: 'center',
                        flexShrink: 0,
                      }}
                    >
                      <Radio size={24} color="var(--text-muted)" />
                    </div>
                  )}
                  <div style={{ minWidth: 0 }}>
                    <h3 style={{ fontSize: '1.25rem', fontWeight: 600 }}>{pet.pet_name}</h3>
                    <p style={{ color: 'var(--text-secondary)', fontSize: '0.86rem' }}>{pet.breed}</p>
                    <div
                      style={{
                        display: 'flex',
                        alignItems: 'center',
                        gap: '5px',
                        color: 'var(--text-muted)',
                        fontSize: '0.8rem',
                        marginTop: '6px',
                      }}
                    >
                      <MapPin size={13} color="var(--primary)" aria-hidden="true" />
                      <span>{pet.last_seen_location}</span>
                    </div>
                    <div
                      style={{
                        display: 'flex',
                        alignItems: 'center',
                        gap: '5px',
                        color: 'var(--text-muted)',
                        fontSize: '0.8rem',
                        marginTop: '3px',
                      }}
                    >
                      <Clock size={13} aria-hidden="true" />
                      <span>{pet.last_seen_time}</span>
                    </div>
                  </div>
                </div>

                <div
                  style={{
                    padding: '10px 12px',
                    borderRadius: '8px',
                    backgroundColor: 'var(--bg-inset)',
                    border: '1px solid var(--border-subtle)',
                    fontSize: '0.82rem',
                    color: 'var(--text-secondary)',
                    marginBottom: '18px',
                  }}
                >
                  <strong>Details:</strong> {pet.distinctive_marks}
                </div>

                <div style={{ marginTop: 'auto', display: 'flex', gap: '10px', flexWrap: 'wrap' }}>
                  <button
                    type="button"
                    onClick={() => {
                      setSightingError(null);
                      setSightingSuccess(false);
                      setSightingModalPet(pet);
                    }}
                    className="btn-secondary"
                    style={{ flex: '1 1 150px', fontSize: '0.85rem' }}
                  >
                    <Eye size={15} />
                    <span>Report Sighting</span>
                  </button>

                  {cleanPhone.length >= 7 && (
                    <a
                      href={`tel:${cleanPhone}`}
                      className="btn-primary"
                      style={{ padding: '10px 14px', fontSize: '0.85rem' }}
                    >
                      <Phone size={15} />
                      <span>Call</span>
                    </a>
                  )}
                </div>
              </div>
            );
          })}
        </div>
      )}

      <AppDownloadBanner
        title="Lost your pet? Broadcast live alerts in-app"
        description="Activate Lost Mode, generate printable QR posters, and receive instant sighting notifications on Android."
      />

      {/* Accessible Sighting Modal */}
      <Modal
        isOpen={Boolean(sightingModalPet)}
        onClose={resetAndCloseModal}
        labelledBy="sighting-modal-title"
        maxWidth="480px"
        closeDisabled={submittingSighting}
      >
        <div style={{ padding: '24px' }}>
          {sightingModalPet && sightingSuccess ? (
            <div style={{ textAlign: 'center', padding: '16px 0' }} role="status" aria-live="polite">
              <CheckCircle2
                size={46}
                color="var(--primary)"
                style={{ margin: '0 auto 14px' }}
                aria-hidden="true"
              />
              <h3 id="sighting-modal-title" style={{ fontSize: '1.3rem', fontWeight: 600, marginBottom: '6px' }}>
                Sighting Recorded
              </h3>
              <p style={{ color: 'var(--text-secondary)', fontSize: '0.9rem' }}>
                Thank you for helping {sightingModalPet.pet_name}. Your sighting report has been saved.
              </p>
            </div>
          ) : sightingModalPet ? (
            <form onSubmit={handleSubmitSighting}>
              <div
                style={{
                  display: 'flex',
                  justifyContent: 'space-between',
                  alignItems: 'center',
                  gap: '12px',
                  marginBottom: '18px',
                }}
              >
                <h3 id="sighting-modal-title" style={{ fontSize: '1.2rem', fontWeight: 600 }}>
                  Report Sighting of {sightingModalPet.pet_name}
                </h3>
                <button
                  type="button"
                  aria-label="Close sighting form"
                  disabled={submittingSighting}
                  onClick={resetAndCloseModal}
                  className="icon-btn-circle"
                  style={{ width: '38px', height: '38px', border: 'none', flexShrink: 0 }}
                >
                  <X size={18} />
                </button>
              </div>

              <div style={{ marginBottom: '14px' }}>
                <label
                  htmlFor="sighting-location"
                  style={{
                    display: 'block',
                    fontSize: '0.84rem',
                    fontWeight: 600,
                    color: 'var(--text-secondary)',
                    marginBottom: '6px',
                  }}
                >
                  Where did you spot {sightingModalPet.pet_name}? *
                </label>
                <input
                  id="sighting-location"
                  type="text"
                  required
                  placeholder="Street, landmark, or neighborhood"
                  value={sightingLocation}
                  onChange={(e) => {
                    setSightingLocation(e.target.value);
                    if (sightingError) setSightingError(null);
                  }}
                  className="field-input"
                />
              </div>

              <div style={{ marginBottom: '18px' }}>
                <label
                  htmlFor="sighting-notes"
                  style={{
                    display: 'block',
                    fontSize: '0.84rem',
                    fontWeight: 600,
                    color: 'var(--text-secondary)',
                    marginBottom: '6px',
                  }}
                >
                  Observations / Condition (Optional)
                </label>
                <textarea
                  id="sighting-notes"
                  rows={3}
                  placeholder="Direction of travel, collar visible, behavior..."
                  value={sightingNotes}
                  onChange={(e) => setSightingNotes(e.target.value)}
                  className="field-input"
                  style={{ resize: 'vertical' }}
                />
              </div>

              {sightingError && (
                <div
                  role="alert"
                  style={{
                    display: 'flex',
                    alignItems: 'center',
                    gap: '8px',
                    padding: '10px 12px',
                    borderRadius: '8px',
                    backgroundColor: 'var(--danger-subtle)',
                    color: 'var(--danger)',
                    fontSize: '0.84rem',
                    marginBottom: '14px',
                  }}
                >
                  <AlertCircle size={15} style={{ flexShrink: 0 }} />
                  <span>{sightingError}</span>
                </div>
              )}

              <button
                type="submit"
                disabled={submittingSighting}
                className="btn-primary"
                style={{ width: '100%', padding: '13px' }}
              >
                {submittingSighting ? (
                  <>
                    <Loader2 size={16} style={{ animation: 'spin 1s linear infinite' }} />
                    <span>Sending Report...</span>
                  </>
                ) : (
                  <span>Send Sighting Alert to Guardian</span>
                )}
              </button>
            </form>
          ) : null}
        </div>
      </Modal>
    </div>
  );
};
