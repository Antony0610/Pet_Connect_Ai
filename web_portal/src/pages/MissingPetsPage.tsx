import React, { useState, useEffect, useCallback } from 'react';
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
} from 'lucide-react';
import { supabase } from '../lib/supabase';
import { MissingPetReport } from '../types';

interface MissingPetsPageProps {
  navigate: (route: string) => void;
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

function normalizeSpecies(raw?: string | null): 'Dog' | 'Cat' | 'Other' {
  if (!raw) return 'Other';
  const lower = raw.toLowerCase();
  if (lower.includes('cat')) return 'Cat';
  if (lower.includes('dog')) return 'Dog';
  return 'Other';
}

export const MissingPetsPage: React.FC<MissingPetsPageProps> = () => {
  const [reports, setReports] = useState<MissingPetReport[]>([]);
  const [loading, setLoading] = useState(true);
  const [fetchError, setFetchError] = useState<string | null>(null);
  const [filterSpecies, setFilterSpecies] = useState<'All' | 'Dog' | 'Cat'>('All');
  const [sightingModalPet, setSightingModalPet] = useState<MissingPetReport | null>(null);
  const [sightingLocation, setSightingLocation] = useState('');
  const [sightingNotes, setSightingNotes] = useState('');
  const [sightingSuccess, setSightingSuccess] = useState(false);
  const [sightingError, setSightingError] = useState<string | null>(null);
  const [ownerUserId, setOwnerUserId] = useState<string | null>(null);

  const loadAlerts = useCallback(async () => {
    setLoading(true);
    setFetchError(null);
    setOwnerUserId(null);
    const params = new URLSearchParams(window.location.search);
    let alertId = params.get('id') || params.get('alert_id');

    if (!alertId) {
      const pathSegments = window.location.pathname.split('/').filter(Boolean);
      const mIdx = pathSegments.findIndex((s) => s === 'missing');
      if (mIdx !== -1 && pathSegments[mIdx + 1]) {
        alertId = pathSegments[mIdx + 1];
      }
    }

    const collected: MissingPetReport[] = [];

    try {
      // 1. If opened via a specific QR alert ID, look up that live alert record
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
              reward_amount: rpcData.reward_amount
                ? String(rpcData.reward_amount).startsWith('₹')
                  ? String(rpcData.reward_amount)
                  : `₹${rpcData.reward_amount}`
                : undefined,
              contact_phone: rpcData.contact_phone || '',
              distinctive_marks: rpcData.description || 'No additional description provided.',
              image_url: rpcData.pet_image_url || '',
              status: 'ACTIVE',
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
            setOwnerUserId(aRow.owner_id || pet.owner_id || null);
            collected.push({
              id: aRow.id,
              pet_name: pet.name || 'Unnamed Pet',
              species: normalizeSpecies(pet.species),
              breed: pet.breed || 'Not specified',
              last_seen_location: aRow.last_seen_location || ownerProf.city || 'Location not recorded',
              last_seen_time: formatAlertDate(aRow.last_seen_time || aRow.created_at),
              reward_amount: aRow.reward_amount ? `₹${aRow.reward_amount}` : undefined,
              contact_phone: aRow.contact_phone || ownerProf.phone || '',
              distinctive_marks: aRow.description || 'No additional description provided.',
              image_url: pet.image_url || '',
              status: 'ACTIVE',
            });
          }
        }
      }

      // 2. Load real active alerts from Supabase (`alert_status` column, supporting both cases)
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
            reward_amount: a.reward_amount ? `₹${a.reward_amount}` : undefined,
            contact_phone: a.contact_phone || '',
            distinctive_marks: a.description || 'No additional description provided.',
            image_url: pet.image_url || '',
            status: 'ACTIVE',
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
  }, [loadAlerts]);

  const handleSubmitSighting = async (e: React.FormEvent) => {
    e.preventDefault();
    if (!sightingLocation.trim() || !sightingModalPet) return;
    setSightingError(null);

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
        throw new Error('Unable to record sighting for this alert ID. Please retry or contact the guardian directly.');
      }

      if (ownerUserId) {
        try {
          await supabase.from('user_notifications').insert([
            {
              user_id: ownerUserId,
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
          p.id === sightingModalPet?.id ? { ...p, status: 'SIGHTING_REPORTED' } : p,
        ),
      );

      setSightingSuccess(true);
      setTimeout(() => {
        setSightingSuccess(false);
        setSightingModalPet(null);
        setSightingLocation('');
        setSightingNotes('');
      }, 2000);
    } catch (err: any) {
      setSightingError(err?.message || 'Unable to submit sighting. Please try again.');
    }
  };

  const filteredReports = reports.filter((r) =>
    filterSpecies === 'All' ? true : r.species === filterSpecies,
  );

  // Place blips deterministically from real active alerts (no fake Milo/Cleo blips)
  const radarBlips = filteredReports.slice(0, 6).map((pet, idx) => {
    const angle = (idx * 137.5 * Math.PI) / 180;
    const radius = 24 + (idx % 3) * 10;
    return {
      pet,
      top: `${50 + Math.sin(angle) * radius}%`,
      left: `${50 + Math.cos(angle) * radius}%`,
    };
  });

  return (
    <div style={{ maxWidth: '1280px', margin: '0 auto', padding: '40px 24px 80px' }}>
      {/* Header */}
      <div
        style={{
          marginBottom: '40px',
          display: 'flex',
          flexWrap: 'wrap',
          justifyContent: 'space-between',
          alignItems: 'flex-end',
          gap: '20px',
        }}
      >
        <div>
          <div
            style={{
              display: 'inline-flex',
              alignItems: 'center',
              gap: '8px',
              color: 'var(--secondary)',
              fontSize: '0.82rem',
              fontFamily: 'var(--font-mono)',
              fontWeight: 700,
              marginBottom: '10px',
            }}
          >
            <Radio size={16} />
            <span>COMMUNITY LOST PET RADAR</span>
          </div>
          <h1 style={{ fontSize: 'clamp(2rem, 4vw, 3rem)', fontWeight: 900, letterSpacing: '-0.03em' }}>
            Active Search & Rescue Grid
          </h1>
          <p style={{ color: 'var(--text-secondary)', maxWidth: '600px', fontSize: '1rem', marginTop: '8px' }}>
            Live missing pet alerts published from the PetConnect AI app. Only real active alerts appear on this grid.
          </p>
        </div>

        {/* Filters & Refresh */}
        <div style={{ display: 'flex', gap: '8px', alignItems: 'center', flexWrap: 'wrap' }}>
          {(['All', 'Dog', 'Cat'] as const).map((sp) => (
            <button
              key={sp}
              onClick={() => setFilterSpecies(sp)}
              style={{
                padding: '8px 16px',
                borderRadius: '8px',
                fontSize: '0.86rem',
                fontWeight: 600,
                backgroundColor: filterSpecies === sp ? 'var(--primary-subtle)' : 'var(--bg-inset)',
                color: filterSpecies === sp ? 'var(--primary)' : 'var(--text-secondary)',
                border:
                  filterSpecies === sp
                    ? '1px solid var(--primary)'
                    : '1px solid var(--border-subtle)',
              }}
            >
              {sp === 'All' ? 'All Pets' : `${sp}s`}
            </button>
          ))}

          <button
            onClick={loadAlerts}
            disabled={loading}
            className="btn-secondary"
            style={{ padding: '8px 14px', fontSize: '0.86rem' }}
          >
            <RefreshCw size={14} style={{ animation: loading ? 'spin 1s linear infinite' : 'none' }} />
            <span>{loading ? 'Syncing...' : 'Refresh'}</span>
          </button>
        </div>
      </div>

      {/* Live Radar Visualizer */}
      <div
        className="dossier-card"
        style={{
          padding: '24px',
          marginBottom: '40px',
          display: 'flex',
          flexDirection: 'column',
          alignItems: 'center',
        }}
      >
        <div
          style={{
            width: '100%',
            maxWidth: '820px',
            height: '240px',
            borderRadius: '16px',
            backgroundColor: 'var(--bg-inset)',
            border: '1px solid var(--border-medium)',
            position: 'relative',
            overflow: 'hidden',
            display: 'flex',
            alignItems: 'center',
            justifyContent: 'center',
          }}
        >
          {/* Radar Circles */}
          <div style={{ position: 'absolute', width: '80px', height: '80px', borderRadius: '50%', border: '1px dashed var(--border-medium)' }} />
          <div style={{ position: 'absolute', width: '160px', height: '160px', borderRadius: '50%', border: '1px dashed var(--border-medium)' }} />
          <div style={{ position: 'absolute', width: '240px', height: '240px', borderRadius: '50%', border: '1px dashed var(--border-subtle)' }} />

          {/* Animated Sweeper Wave */}
          <div
            style={{
              position: 'absolute',
              width: '140px',
              height: '140px',
              borderRadius: '50%',
              background: 'radial-gradient(circle, var(--primary-glow) 0%, transparent 70%)',
              animation: 'radarWave 3.5s cubic-bezier(0, 0.2, 0.8, 1) infinite',
            }}
          />

          {/* Live Alert Blips */}
          {radarBlips.map(({ pet, top, left }) => (
            <div
              key={pet.id}
              style={{
                position: 'absolute',
                top,
                left,
                transform: 'translate(-50%, -50%)',
                display: 'flex',
                alignItems: 'center',
                gap: '6px',
              }}
            >
              <div
                style={{
                  width: '10px',
                  height: '10px',
                  borderRadius: '50%',
                  backgroundColor: pet.status === 'ACTIVE' ? 'var(--danger)' : 'var(--accent-amber)',
                }}
              />
              <span
                style={{
                  fontSize: '0.72rem',
                  fontFamily: 'var(--font-mono)',
                  color: pet.status === 'ACTIVE' ? 'var(--danger)' : 'var(--accent-amber)',
                  fontWeight: 700,
                }}
              >
                {pet.pet_name}
              </span>
            </div>
          ))}

          {/* Center Beacon */}
          <div
            style={{
              width: '26px',
              height: '26px',
              borderRadius: '50%',
              backgroundColor: 'var(--primary)',
              display: 'flex',
              alignItems: 'center',
              justifyContent: 'center',
              color: 'var(--btn-primary-text)',
            }}
          >
            <Radio size={13} />
          </div>

          <div
            style={{
              position: 'absolute',
              bottom: '12px',
              left: '16px',
              fontSize: '0.74rem',
              fontFamily: 'var(--font-mono)',
              color: 'var(--text-muted)',
            }}
          >
            LIVE DATABASE FEED · ACTIVE ALERTS: {reports.length}
          </div>
        </div>
      </div>

      {/* Loading / Error / Empty / Cards Grid */}
      {loading ? (
        <div style={{ display: 'grid', gridTemplateColumns: 'repeat(auto-fill, minmax(340px, 1fr))', gap: '24px' }}>
          {[0, 1, 2].map((i) => (
            <div key={i} className="dossier-card" style={{ padding: '24px' }}>
              <div className="skeleton-shimmer" style={{ height: '20px', width: '45%', marginBottom: '16px' }} />
              <div className="skeleton-shimmer" style={{ height: '84px', marginBottom: '16px' }} />
              <div className="skeleton-shimmer" style={{ height: '40px', borderRadius: '8px' }} />
            </div>
          ))}
        </div>
      ) : fetchError ? (
        <div className="dossier-card" style={{ textAlign: 'center', padding: '56px 24px', borderColor: 'rgba(194, 81, 45, 0.35)' }}>
          <AlertCircle size={34} color="var(--danger)" style={{ margin: '0 auto 12px' }} />
          <h3 style={{ fontSize: '1.2rem', marginBottom: '6px' }}>Unable to Load Lost Pet Alerts</h3>
          <p style={{ fontSize: '0.9rem', color: 'var(--text-secondary)', marginBottom: '18px' }}>{fetchError}</p>
          <button onClick={loadAlerts} className="btn-primary">
            <RefreshCw size={15} />
            <span>Retry</span>
          </button>
        </div>
      ) : filteredReports.length === 0 ? (
        <div className="dossier-card" style={{ textAlign: 'center', padding: '68px 24px' }}>
          <Info size={36} color="var(--text-muted)" style={{ margin: '0 auto 14px' }} />
          <h3 style={{ fontSize: '1.25rem', marginBottom: '8px' }}>
            {reports.length === 0
              ? 'No Active Lost Pet Alerts'
              : `No Active ${filterSpecies} Alerts`}
          </h3>
          <p style={{ fontSize: '0.9rem', color: 'var(--text-muted)' }}>
            {reports.length === 0
              ? 'Everyone appears safe right now. Real alerts triggered in the PetConnect AI app will appear here automatically.'
              : 'Try switching back to "All Pets" to view other alerts.'}
          </p>
        </div>
      ) : (
        <div
          style={{
            display: 'grid',
            gridTemplateColumns: 'repeat(auto-fill, minmax(340px, 1fr))',
            gap: '24px',
          }}
        >
          {filteredReports.map((pet) => {
            const cleanPhone = (pet.contact_phone || '').replace(/[^0-9+]/g, '');
            return (
              <div
                key={pet.id}
                className="dossier-card"
                style={{
                  padding: '24px',
                  display: 'flex',
                  flexDirection: 'column',
                }}
              >
                {/* Status Pill */}
                <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center', marginBottom: '16px', gap: '8px' }}>
                  <span
                    className={`pill-badge ${pet.status === 'ACTIVE' ? 'danger' : 'amber'}`}
                    style={{ fontSize: '0.7rem' }}
                  >
                    {pet.status === 'ACTIVE' ? 'SEARCHING ACTIVE' : 'SIGHTING REPORTED'}
                  </span>

                  {pet.reward_amount && (
                    <span style={{ fontSize: '0.82rem', fontFamily: 'var(--font-mono)', fontWeight: 700, color: 'var(--primary)' }}>
                      REWARD: {pet.reward_amount}
                    </span>
                  )}
                </div>

                {/* Photo & Bio */}
                <div style={{ display: 'flex', gap: '16px', marginBottom: '16px' }}>
                  {pet.image_url ? (
                    <img
                      src={pet.image_url}
                      alt={pet.pet_name}
                      style={{
                        width: '90px',
                        height: '90px',
                        borderRadius: '12px',
                        objectFit: 'cover',
                        border: '1px solid var(--border-medium)',
                        flexShrink: 0,
                      }}
                    />
                  ) : (
                    <div
                      style={{
                        width: '90px',
                        height: '90px',
                        borderRadius: '12px',
                        backgroundColor: 'var(--bg-inset)',
                        border: '1px solid var(--border-subtle)',
                        display: 'flex',
                        alignItems: 'center',
                        justifyContent: 'center',
                        flexShrink: 0,
                      }}
                    >
                      <Radio size={26} color="var(--text-muted)" />
                    </div>
                  )}
                  <div>
                    <h3 style={{ fontSize: '1.3rem', fontWeight: 700 }}>{pet.pet_name}</h3>
                    <p style={{ color: 'var(--text-secondary)', fontSize: '0.88rem' }}>{pet.breed}</p>
                    <div style={{ display: 'flex', alignItems: 'center', gap: '6px', color: 'var(--text-muted)', fontSize: '0.8rem', marginTop: '6px' }}>
                      <MapPin size={13} color="var(--primary)" />
                      <span>{pet.last_seen_location}</span>
                    </div>
                    <div style={{ display: 'flex', alignItems: 'center', gap: '6px', color: 'var(--text-muted)', fontSize: '0.8rem', marginTop: '3px' }}>
                      <Clock size={13} />
                      <span>{pet.last_seen_time}</span>
                    </div>
                  </div>
                </div>

                {/* Marks */}
                <div
                  style={{
                    padding: '10px 14px',
                    borderRadius: '8px',
                    backgroundColor: 'var(--bg-inset)',
                    border: '1px solid var(--border-subtle)',
                    fontSize: '0.82rem',
                    color: 'var(--text-secondary)',
                    marginBottom: '20px',
                  }}
                >
                  <strong>Details:</strong> {pet.distinctive_marks}
                </div>

                {/* Action Buttons */}
                <div style={{ marginTop: 'auto', display: 'flex', gap: '10px' }}>
                  <button
                    onClick={() => {
                      setSightingError(null);
                      setSightingModalPet(pet);
                    }}
                    className="btn-secondary"
                    style={{ flex: 1, padding: '10px', fontSize: '0.86rem' }}
                  >
                    <Eye size={16} />
                    <span>Report Sighting</span>
                  </button>

                  {cleanPhone.length >= 10 && (
                    <a
                      href={`tel:${cleanPhone}`}
                      className="btn-primary"
                      style={{ padding: '10px 14px', fontSize: '0.86rem' }}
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

      {/* Sighting Modal */}
      {sightingModalPet && (
        <div
          style={{
            position: 'fixed',
            inset: 0,
            zIndex: 300,
            backgroundColor: 'rgba(0, 0, 0, 0.72)',
            backdropFilter: 'blur(8px)',
            display: 'flex',
            alignItems: 'center',
            justifyContent: 'center',
            padding: '20px',
          }}
          onClick={() => setSightingModalPet(null)}
        >
          <div
            style={{
              width: '100%',
              maxWidth: '480px',
              backgroundColor: 'var(--bg-surface)',
              border: '1px solid var(--border-medium)',
              borderRadius: 'var(--radius-lg)',
              padding: '28px',
              boxShadow: 'var(--shadow-lg)',
            }}
            onClick={(e) => e.stopPropagation()}
          >
            {sightingSuccess ? (
              <div style={{ textAlign: 'center', padding: '20px 0' }}>
                <CheckCircle2 size={48} color="var(--primary)" style={{ margin: '0 auto 16px' }} />
                <h3 style={{ fontSize: '1.3rem', fontWeight: 800, marginBottom: '8px' }}>Sighting Recorded!</h3>
                <p style={{ color: 'var(--text-secondary)', fontSize: '0.9rem' }}>
                  The pet guardian has been notified with your sighting details.
                </p>
              </div>
            ) : (
              <form onSubmit={handleSubmitSighting}>
                <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center', marginBottom: '20px' }}>
                  <h3 style={{ fontSize: '1.25rem', fontWeight: 800 }}>
                    Report Sighting of {sightingModalPet.pet_name}
                  </h3>
                  <button type="button" onClick={() => setSightingModalPet(null)}>
                    <X size={20} color="var(--text-muted)" />
                  </button>
                </div>

                <div style={{ marginBottom: '16px' }}>
                  <label style={{ display: 'block', fontSize: '0.85rem', fontWeight: 600, color: 'var(--text-secondary)', marginBottom: '6px' }}>
                    Where did you spot {sightingModalPet.pet_name}? *
                  </label>
                  <input
                    type="text"
                    required
                    placeholder="Street, landmark, or neighborhood"
                    value={sightingLocation}
                    onChange={(e) => setSightingLocation(e.target.value)}
                    style={{
                      width: '100%',
                      padding: '12px 14px',
                      borderRadius: '8px',
                      backgroundColor: 'var(--bg-inset)',
                      border: '1px solid var(--border-medium)',
                      color: 'var(--text-primary)',
                      fontSize: '0.92rem',
                    }}
                  />
                </div>

                <div style={{ marginBottom: '20px' }}>
                  <label style={{ display: 'block', fontSize: '0.85rem', fontWeight: 600, color: 'var(--text-secondary)', marginBottom: '6px' }}>
                    Observations / Condition (Optional)
                  </label>
                  <textarea
                    rows={3}
                    placeholder="Direction of travel, collar visible, behavior..."
                    value={sightingNotes}
                    onChange={(e) => setSightingNotes(e.target.value)}
                    style={{
                      width: '100%',
                      padding: '12px 14px',
                      borderRadius: '8px',
                      backgroundColor: 'var(--bg-inset)',
                      border: '1px solid var(--border-medium)',
                      color: 'var(--text-primary)',
                      fontSize: '0.92rem',
                      resize: 'none',
                    }}
                  />
                </div>

                {sightingError && (
                  <div style={{ display: 'flex', alignItems: 'center', gap: '8px', padding: '10px 12px', borderRadius: '8px', backgroundColor: 'var(--danger-subtle)', color: 'var(--danger)', fontSize: '0.84rem', marginBottom: '16px' }}>
                    <AlertCircle size={15} />
                    <span>{sightingError}</span>
                  </div>
                )}

                <button type="submit" className="btn-primary" style={{ width: '100%', padding: '13px' }}>
                  Send Sighting Alert to Guardian
                </button>
              </form>
            )}
          </div>
        </div>
      )}
    </div>
  );
};
