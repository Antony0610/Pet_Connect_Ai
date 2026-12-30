import React, { useState, useEffect, useCallback, useRef } from 'react';
import {
  HeartHandshake,
  MapPin,
  ShieldCheck,
  Heart,
  ArrowLeft,
  Phone,
  MessageSquare,
  Share2,
  Info,
  RefreshCw,
  AlertCircle,
} from 'lucide-react';
import confetti from 'canvas-confetti';
import { supabase } from '../lib/supabase';
import { AdoptionProfile } from '../types';
import { usePointerSheen } from '../hooks/useMotion';
import { AdoptionApplicationModal } from '../components/AdoptionApplicationModal';
import { AppDownloadBanner } from '../components/AppDownloadBanner';

interface AdoptionPageProps {
  navigate: (route: string) => void;
}

function safeImageUrl(raw?: unknown): string {
  return typeof raw === 'string' && /^https?:\/\//i.test(raw) ? raw : '';
}

export const AdoptionPage: React.FC<AdoptionPageProps> = () => {
  const [pets, setPets] = useState<AdoptionProfile[]>([]);
  const [loadingPets, setLoadingPets] = useState<boolean>(true);
  const [fetchError, setFetchError] = useState<string | null>(null);
  const [isLiveDb, setIsLiveDb] = useState<boolean>(false);
  const [filterSpecies, setFilterSpecies] = useState<'All' | 'Dog' | 'Cat' | 'Other'>('All');
  const [failedImages, setFailedImages] = useState<Record<string, boolean>>({});

  const [selectedPetForDetail, setSelectedPetForDetail] = useState<AdoptionProfile | null>(null);
  const [detailNotFound, setDetailNotFound] = useState<boolean>(false);
  const listScrollYRef = useRef<number>(0);

  const [selectedPet, setSelectedPet] = useState<AdoptionProfile | null>(null);
  const [applicantName, setApplicantName] = useState('');
  const [applicantPhone, setApplicantPhone] = useState('');
  const [applicantHomeType, setApplicantHomeType] = useState('Apartment');
  const [applicantMessage, setApplicantMessage] = useState('');
  const [submittingInquiry, setSubmittingInquiry] = useState(false);
  const [inquiryError, setInquiryError] = useState<string | null>(null);
  const [inquirySubmitted, setInquirySubmitted] = useState(false);
  const [trackingCode, setTrackingCode] = useState<string | null>(null);
  const [trackerInput, setTrackerInput] = useState('');
  const [trackerLoading, setTrackerLoading] = useState(false);
  const [trackerResult, setTrackerResult] = useState<{
    tracking_code: string;
    pet_name: string;
    status: string;
    updated_at?: string;
  } | null>(null);
  const [trackerError, setTrackerError] = useState<string | null>(null);
  const [copiedLink, setCopiedLink] = useState(false);
  const [shareError, setShareError] = useState(false);

  const petsRef = useRef<AdoptionProfile[]>([]);
  petsRef.current = pets;
  const resetTimerRef = useRef<ReturnType<typeof setTimeout> | null>(null);
  const copyTimerRef = useRef<ReturnType<typeof setTimeout> | null>(null);
  const handleSheen = usePointerSheen();

  useEffect(() => {
    return () => {
      if (resetTimerRef.current) clearTimeout(resetTimerRef.current);
      if (copyTimerRef.current) clearTimeout(copyTimerRef.current);
    };
  }, []);

  const mapListingRow = useCallback((l: any): AdoptionProfile => {
    const rawSpecies =
      typeof l.species === 'string' && l.species.trim() ? l.species.trim() : 'Companion';
    const normalizedSpecies =
      rawSpecies.charAt(0).toUpperCase() + rawSpecies.slice(1).toLowerCase();
    const rawTraits =
      Array.isArray(l.temperament) && l.temperament.length > 0
        ? l.temperament
        : Array.isArray(l.personality_traits)
          ? l.personality_traits
          : [];
    const candidateImage = l.image_url || (Array.isArray(l.images) && l.images[0]) || '';

    return {
      id: l.id,
      name: l.name || 'Unnamed Companion',
      species: normalizedSpecies,
      breed: l.breed || 'Not specified',
      age: l.age || 'Not specified',
      gender: l.gender || l.sex || 'Not specified',
      shelter_name: l.shelter || l.shelter_name || 'PetConnect Listing',
      location: l.location || 'Location not specified',
      image_url: safeImageUrl(candidateImage),
      personality: rawTraits,
      vaccinated: Boolean(l.is_vaccinated),
      neutered: Boolean(l.is_neutered),
      microchipped: Boolean(l.is_microchipped || l.microchip_id),
      story: l.description || 'No description provided yet.',
      contact_phone: l.contact_phone || '',
      adoption_fee: l.adoption_fee || 'Not specified',
    };
  }, []);

  const fetchPetsFromDatabase = useCallback(async () => {
    setLoadingPets(true);
    setFetchError(null);
    try {
      const { data: listings, error: listingsError } = await supabase
        .from('adoption_listings')
        .select('*')
        .eq('status', 'active')
        .order('created_at', { ascending: false });

      if (listingsError) {
        throw new Error(listingsError.message);
      }

      const mappedListings: AdoptionProfile[] = (listings ?? []).map(mapListingRow);
      setPets(mappedListings);
      setIsLiveDb(true);
    } catch (err: any) {
      console.error('Error fetching live adoption listings:', err);
      setPets([]);
      setIsLiveDb(false);
      setFetchError(err?.message || 'Unable to load adoption listings from Supabase.');
    } finally {
      setLoadingPets(false);
    }
  }, [mapListingRow]);

  useEffect(() => {
    fetchPetsFromDatabase();

    const channel = supabase
      .channel('public:adoption_listings')
      .on(
        'postgres_changes',
        { event: '*', schema: 'public', table: 'adoption_listings' },
        () => {
          fetchPetsFromDatabase();
        },
      )
      .subscribe();

    return () => {
      supabase.removeChannel(channel);
    };
  }, [fetchPetsFromDatabase]);

  // Stable deep-link / popstate handler (reads latest pets via ref, no re-register loop!)
  useEffect(() => {
    let active = true;

    const parseUrlAndLoadPet = async () => {
      const pathSegments = window.location.pathname.split('/').filter(Boolean);
      const aIdx = pathSegments.findIndex((s) => s === 'adopt');
      let petIdFromUrl: string | null = null;

      if (aIdx !== -1 && pathSegments[aIdx + 1]) {
        petIdFromUrl = pathSegments[aIdx + 1];
      }

      const params = new URLSearchParams(window.location.search);
      if (!petIdFromUrl) {
        petIdFromUrl = params.get('id') || params.get('pet_id');
      }

      if (!petIdFromUrl) {
        setSelectedPetForDetail(null);
        setDetailNotFound(false);
        return;
      }

      const existing = petsRef.current.find(
        (p) => p.id.toLowerCase() === petIdFromUrl?.toLowerCase(),
      );

      if (existing) {
        setSelectedPetForDetail(existing);
        setDetailNotFound(false);
        return;
      }

      try {
        const { data: listingRow, error } = await supabase
          .from('adoption_listings')
          .select('*')
          .eq('id', petIdFromUrl)
          .maybeSingle();

        if (!active) return;
        if (!error && listingRow && listingRow.status !== 'adopted') {
          setSelectedPetForDetail(mapListingRow(listingRow));
          setDetailNotFound(false);
          return;
        }
      } catch (err) {
        console.error('Error fetching adoption listing detail:', err);
      }

      if (!active) return;
      setSelectedPetForDetail(null);
      setDetailNotFound(true);
    };

    parseUrlAndLoadPet();
    window.addEventListener('popstate', parseUrlAndLoadPet);
    return () => {
      active = false;
      window.removeEventListener('popstate', parseUrlAndLoadPet);
    };
  }, [mapListingRow]);

  const handleBackToAllPets = () => {
    setSelectedPetForDetail(null);
    setDetailNotFound(false);
    window.history.pushState({}, '', '/adopt');
    window.requestAnimationFrame(() => {
      window.scrollTo({ top: listScrollYRef.current, behavior: 'auto' });
    });
  };

  const handleOpenPetDetail = (pet: AdoptionProfile) => {
    listScrollYRef.current = window.scrollY;
    setSelectedPetForDetail(pet);
    window.history.pushState({}, '', `/adopt/${pet.id}`);
    window.scrollTo({ top: 0, behavior: 'smooth' });
  };

  const closeModal = () => {
    if (resetTimerRef.current) clearTimeout(resetTimerRef.current);
    setSelectedPet(null);
    setInquirySubmitted(false);
    setInquiryError(null);
    setTrackingCode(null);
  };

  const filteredPets = pets.filter((p) => {
    if (filterSpecies === 'All') return true;
    if (filterSpecies === 'Other') return p.species !== 'Dog' && p.species !== 'Cat';
    return p.species === filterSpecies;
  });

  const handleApply = async (e: React.FormEvent) => {
    e.preventDefault();
    const targetPet = selectedPet || selectedPetForDetail;
    if (!applicantName.trim() || !applicantPhone.trim() || !targetPet || submittingInquiry) return;

    setSubmittingInquiry(true);
    setInquiryError(null);

    const isUuid = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i.test(
      targetPet.id,
    );
    if (!isUuid) {
      setInquiryError('This listing cannot accept applications until cloud sync completes.');
      setSubmittingInquiry(false);
      return;
    }
    const customMsg = applicantMessage.trim();
    const messageContent = customMsg
      ? `Web Application for ${targetPet.name} (${targetPet.breed}): "${customMsg}" | Housing: ${applicantHomeType} | Contact: ${applicantPhone.trim()}`
      : `Web Application for ${targetPet.name} (${targetPet.breed}) from ${applicantHomeType}. Phone: ${applicantPhone.trim()}`;

    try {
      const { data: rpcRes, error: rpcErr } = await supabase.rpc(
        'submit_public_adoption_inquiry',
        {
          p_listing_id: targetPet.id,
          p_applicant_name: applicantName.trim(),
          p_applicant_phone: applicantPhone.trim(),
          p_living_arrangement: applicantHomeType,
          p_message: messageContent,
        },
      );
      if (rpcErr || !rpcRes || rpcRes.success !== true) {
        throw new Error(rpcErr?.message || rpcRes?.error || 'Could not submit application.');
      }
      if (typeof rpcRes.tracking_code === 'string' && rpcRes.tracking_code.trim()) {
        setTrackingCode(rpcRes.tracking_code.trim());
      }

      try {
        confetti({
          particleCount: 90,
          spread: 76,
          origin: { y: 0.6 },
          disableForReducedMotion: true,
          colors: ['#0F4C3A', '#9A6F22', '#5CC4A0', '#FCFBF7'],
        });
      } catch {
        // Non-fatal celebration failure
      }

      setInquirySubmitted(true);
      setApplicantName('');
      setApplicantPhone('');
      setApplicantMessage('');
    } catch (err: any) {
      console.error('Failed to submit adoption application:', err);
      setInquiryError(
        err?.message || 'Failed to submit application. Please check your connection and retry.',
      );
    } finally {
      setSubmittingInquiry(false);
    }
  };

  const handleLookupTrackingCode = async (e: React.FormEvent) => {
    e.preventDefault();
    const code = trackerInput.trim().toUpperCase();
    if (!code) return;
    setTrackerLoading(true);
    setTrackerError(null);
    setTrackerResult(null);
    try {
      const { data, error } = await supabase.rpc('get_adoption_inquiry_status', {
        p_tracking_code: code,
      });
      if (error || !data) {
        setTrackerError('No application found for that tracking code.');
        return;
      }
      setTrackerResult(data);
    } catch {
      setTrackerError('Unable to check status right now. Please try again.');
    } finally {
      setTrackerLoading(false);
    }
  };

  const handleSharePet = async (pet: AdoptionProfile) => {
    setShareError(false);
    const url = `${window.location.origin}/adopt/${pet.id}`;
    if (navigator.share) {
      try {
        await navigator.share({
          title: `Adopt ${pet.name} on PetConnect AI`,
          text: `Meet ${pet.name} (${pet.breed}) looking for a home on PetConnect AI!`,
          url,
        });
        return;
      } catch {
        // User cancelled or share failed; fall through to clipboard check only if unsupported
        return;
      }
    }
    try {
      if (!navigator.clipboard?.writeText) throw new Error('Clipboard unavailable');
      await navigator.clipboard.writeText(url);
      setCopiedLink(true);
      if (copyTimerRef.current) clearTimeout(copyTimerRef.current);
      copyTimerRef.current = setTimeout(() => setCopiedLink(false), 2000);
    } catch {
      setShareError(true);
      if (copyTimerRef.current) clearTimeout(copyTimerRef.current);
      copyTimerRef.current = setTimeout(() => setShareError(false), 2600);
    }
  };

  const applicationModal = (
    <AdoptionApplicationModal
      pet={selectedPet}
      applicantName={applicantName}
      applicantPhone={applicantPhone}
      applicantHomeType={applicantHomeType}
      applicantMessage={applicantMessage}
      submitting={submittingInquiry}
      submitted={inquirySubmitted}
      trackingCode={trackingCode}
      error={inquiryError}
      onNameChange={setApplicantName}
      onPhoneChange={setApplicantPhone}
      onHomeTypeChange={setApplicantHomeType}
      onMessageChange={setApplicantMessage}
      onSubmit={handleApply}
      onClose={closeModal}
    />
  );

  // =========================================================================
  // VIEW A: DEDICATED SINGLE PET PAGE
  // =========================================================================
  if (selectedPetForDetail) {
    const pet = selectedPetForDetail;
    const rawPhone = (pet.contact_phone || '').trim();
    const digitsOnly = rawPhone.replace(/[^0-9]/g, '');
    const waNumber = rawPhone.startsWith('+')
      ? digitsOnly
      : digitsOnly.length === 10
        ? `91${digitsOnly}`
        : digitsOnly;
    const telHref = rawPhone.startsWith('+')
      ? `+${digitsOnly}`
      : digitsOnly.length === 10
        ? `+91${digitsOnly}`
        : digitsOnly;
    const showDetailImage = Boolean(pet.image_url) && !failedImages[pet.id];

    return (
      <div className="page-shell-narrow" style={{ maxWidth: '960px' }}>
        <button
          type="button"
          onClick={handleBackToAllPets}
          className="btn-secondary"
          style={{ padding: '8px 14px', minHeight: '40px', fontSize: '0.88rem', marginBottom: '22px' }}
        >
          <ArrowLeft size={16} />
          <span>Back to All Adoption Pets</span>
        </button>

        <div className="glass-panel">
          {/* Status Ribbon */}
          <div
            style={{
              padding: '14px 22px',
              backgroundColor: 'var(--primary-subtle)',
              borderBottom: '1px solid var(--border-subtle)',
              display: 'flex',
              flexWrap: 'wrap',
              justifyContent: 'space-between',
              alignItems: 'center',
              gap: '10px',
            }}
          >
            <div
              style={{
                display: 'flex',
                alignItems: 'center',
                gap: '8px',
                color: 'var(--primary)',
                fontWeight: 700,
                fontSize: '0.8rem',
                fontFamily: 'var(--font-mono)',
              }}
            >
              <HeartHandshake size={16} aria-hidden="true" />
              <span>ADOPTION LISTING DOSSIER</span>
            </div>
            <div style={{ display: 'flex', gap: '8px', flexWrap: 'wrap' }}>
              {(pet.vaccinated || pet.neutered || pet.microchipped) && (
                <span className="pill-badge success">HEALTH RECORDED</span>
              )}
              <span className="pill-badge" style={{ backgroundColor: 'var(--secondary-subtle)', color: 'var(--secondary)', borderColor: 'transparent' }}>
                OPEN FOR ADOPTION
              </span>
            </div>
          </div>

          <div
            style={{
              display: 'grid',
              gridTemplateColumns: 'repeat(auto-fit, minmax(min(100%, 280px), 1fr))',
              gap: '26px',
              padding: 'clamp(18px, 4vw, 30px)',
            }}
          >
            <div>
              <div
                style={{
                  position: 'relative',
                  width: '100%',
                  aspectRatio: '4 / 3',
                  borderRadius: 'var(--radius-md)',
                  overflow: 'hidden',
                  border: '1px solid var(--border-subtle)',
                  backgroundColor: 'var(--bg-inset)',
                  display: 'flex',
                  alignItems: 'center',
                  justifyContent: 'center',
                }}
              >
                {showDetailImage ? (
                  <img
                    src={pet.image_url}
                    alt={pet.name}
                    onError={() => setFailedImages((prev) => ({ ...prev, [pet.id]: true }))}
                    style={{ width: '100%', height: '100%', objectFit: 'cover' }}
                  />
                ) : (
                  <HeartHandshake size={52} color="var(--text-muted)" aria-hidden="true" />
                )}
                <div
                  style={{
                    position: 'absolute',
                    top: '12px',
                    left: '12px',
                    padding: '4px 10px',
                    borderRadius: '8px',
                    backgroundColor: 'rgba(14, 18, 16, 0.84)',
                    backdropFilter: 'blur(8px)',
                    color: '#FFFFFF',
                    fontSize: '0.75rem',
                    fontWeight: 700,
                    border: '1px solid rgba(255, 255, 255, 0.2)',
                  }}
                >
                  {pet.species} · {pet.gender}
                </div>
              </div>

              {pet.personality.length > 0 && (
                <div style={{ marginTop: '16px' }}>
                  <div className="eyebrow-mono" style={{ fontSize: '0.68rem', marginBottom: '8px' }}>
                    Personality Traits
                  </div>
                  <div style={{ display: 'flex', flexWrap: 'wrap', gap: '8px' }}>
                    {pet.personality.map((trait, i) => (
                      <span key={i} className="pill-badge" style={{ textTransform: 'none', letterSpacing: 0 }}>
                        {trait}
                      </span>
                    ))}
                  </div>
                </div>
              )}
            </div>

            <div style={{ display: 'flex', flexDirection: 'column', minWidth: 0 }}>
              <div style={{ marginBottom: '16px' }}>
                <div
                  style={{
                    display: 'flex',
                    alignItems: 'flex-start',
                    justifyContent: 'space-between',
                    gap: '12px',
                    flexWrap: 'wrap',
                  }}
                >
                  <h1 style={{ fontSize: 'clamp(1.9rem, 3.5vw, 2.5rem)', fontWeight: 500 }}>
                    {pet.name}
                  </h1>
                  <button
                    type="button"
                    onClick={() => handleSharePet(pet)}
                    className="btn-secondary"
                    style={{ minHeight: '38px', padding: '6px 12px', fontSize: '0.82rem' }}
                  >
                    <Share2 size={14} />
                    <span>{copiedLink ? 'Copied!' : shareError ? 'Copy failed' : 'Share'}</span>
                  </button>
                </div>
                <p style={{ color: 'var(--primary)', fontWeight: 700, fontSize: '1rem', marginTop: '4px' }}>
                  {pet.breed}
                </p>
              </div>

              <div
                style={{
                  display: 'grid',
                  gridTemplateColumns: 'repeat(3, minmax(0, 1fr))',
                  gap: '8px',
                  backgroundColor: 'var(--bg-inset)',
                  padding: '14px 10px',
                  borderRadius: '12px',
                  border: '1px solid var(--border-subtle)',
                  marginBottom: '18px',
                  textAlign: 'center',
                }}
              >
                <div>
                  <div className="eyebrow-mono" style={{ fontSize: '0.64rem', justifyContent: 'center' }}>
                    Age
                  </div>
                  <div style={{ fontSize: '0.92rem', fontWeight: 700, marginTop: '2px' }}>{pet.age}</div>
                </div>
                <div style={{ borderLeft: '1px solid var(--border-subtle)', borderRight: '1px solid var(--border-subtle)' }}>
                  <div className="eyebrow-mono" style={{ fontSize: '0.64rem', justifyContent: 'center' }}>
                    Gender
                  </div>
                  <div style={{ fontSize: '0.92rem', fontWeight: 700, marginTop: '2px' }}>{pet.gender}</div>
                </div>
                <div>
                  <div className="eyebrow-mono" style={{ fontSize: '0.64rem', justifyContent: 'center' }}>
                    Status
                  </div>
                  <div style={{ fontSize: '0.92rem', fontWeight: 700, color: 'var(--primary)', marginTop: '2px' }}>
                    Adoptable
                  </div>
                </div>
              </div>

              <div
                style={{
                  display: 'flex',
                  alignItems: 'flex-start',
                  gap: '10px',
                  backgroundColor: 'var(--bg-inset)',
                  padding: '12px 14px',
                  borderRadius: '10px',
                  border: '1px solid var(--border-subtle)',
                  marginBottom: '16px',
                }}
              >
                <MapPin size={18} color="var(--primary)" style={{ flexShrink: 0, marginTop: '2px' }} aria-hidden="true" />
                <div>
                  <div style={{ fontWeight: 700, fontSize: '0.92rem' }}>{pet.shelter_name}</div>
                  <div style={{ color: 'var(--text-secondary)', fontSize: '0.82rem' }}>{pet.location}</div>
                </div>
              </div>

              <div style={{ marginBottom: '18px', flex: 1 }}>
                <div className="eyebrow-mono" style={{ fontSize: '0.68rem', marginBottom: '6px' }}>
                  About &amp; Background
                </div>
                <p style={{ color: 'var(--text-secondary)', fontSize: '0.92rem', lineHeight: 1.62 }}>
                  {pet.story}
                </p>
              </div>

              <div
                style={{
                  display: 'flex',
                  flexWrap: 'wrap',
                  gap: '12px',
                  padding: '12px 14px',
                  borderRadius: '10px',
                  backgroundColor: 'var(--bg-inset)',
                  border: '1px solid var(--border-subtle)',
                  marginBottom: '20px',
                  fontSize: '0.82rem',
                }}
              >
                {pet.vaccinated && (
                  <div style={{ display: 'flex', alignItems: 'center', gap: '6px' }}>
                    <ShieldCheck size={15} color="var(--primary)" aria-hidden="true" />
                    <span>Vaccinated</span>
                  </div>
                )}
                {pet.neutered && (
                  <div style={{ display: 'flex', alignItems: 'center', gap: '6px' }}>
                    <ShieldCheck size={15} color="var(--primary)" aria-hidden="true" />
                    <span>Neutered</span>
                  </div>
                )}
                {pet.microchipped && (
                  <div style={{ display: 'flex', alignItems: 'center', gap: '6px' }}>
                    <ShieldCheck size={15} color="var(--primary)" aria-hidden="true" />
                    <span>Microchipped</span>
                  </div>
                )}
                {!pet.vaccinated && !pet.neutered && !pet.microchipped && (
                  <span style={{ color: 'var(--text-muted)', fontStyle: 'italic' }}>
                    Health status not yet recorded in database
                  </span>
                )}
              </div>

              <div style={{ display: 'flex', flexDirection: 'column', gap: '10px' }}>
                <button
                  type="button"
                  onClick={() => setSelectedPet(pet)}
                  className="btn-primary"
                  style={{ width: '100%', padding: '14px', fontSize: '0.96rem' }}
                >
                  <Heart size={17} />
                  <span>Apply to Adopt {pet.name}</span>
                </button>

                {digitsOnly.length >= 7 ? (
                  <div style={{ display: 'grid', gridTemplateColumns: '1fr 1fr', gap: '10px' }}>
                    <a
                      href={`https://wa.me/${waNumber}?text=${encodeURIComponent(`Hi, I am interested in adopting ${pet.name} (${pet.breed}) from PetConnect AI!`)}`}
                      target="_blank"
                      rel="noopener noreferrer"
                      className="btn-secondary"
                      style={{ fontSize: '0.86rem' }}
                    >
                      <MessageSquare size={15} color="var(--primary)" aria-hidden="true" />
                      <span>WhatsApp</span>
                    </a>

                    <a
                      href={`tel:${telHref}`}
                      className="btn-secondary"
                      style={{ fontSize: '0.86rem' }}
                    >
                      <Phone size={15} color="var(--secondary)" aria-hidden="true" />
                      <span>Call Shelter</span>
                    </a>
                  </div>
                ) : (
                  <p style={{ fontSize: '0.8rem', color: 'var(--text-muted)', textAlign: 'center' }}>
                    Direct phone contact not listed — submit an application above to reach the guardian.
                  </p>
                )}
              </div>
            </div>
          </div>
        </div>

        <AppDownloadBanner
          compact
          title="List or manage adoptions inside the Android app"
          description="Receive applications, update health badges, and message adopters directly."
        />

        {applicationModal}
      </div>
    );
  }

  // =========================================================================
  // VIEW B: GENERAL ADOPTION CATALOG
  // =========================================================================
  return (
    <div className="page-shell">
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
          <div style={{ display: 'flex', alignItems: 'center', gap: '8px', flexWrap: 'wrap', marginBottom: '12px' }}>
            <span className="pill-badge success">
              <HeartHandshake size={14} aria-hidden="true" />
              <span>Shelter Adoption Directory</span>
            </span>
            {isLiveDb ? (
              <span className="pill-badge success">
                <span className="live-beacon" aria-hidden="true" />
                <span>LIVE ({pets.length})</span>
              </span>
            ) : fetchError ? (
              <span className="pill-badge danger">UNAVAILABLE</span>
            ) : (
              <span className="pill-badge">CONNECTING...</span>
            )}
          </div>
          <h1
            style={{
              fontSize: 'clamp(1.9rem, 4vw, 2.75rem)',
              fontWeight: 500,
              letterSpacing: '-0.03em',
            }}
          >
            Find Your Lifelong Companion
          </h1>
          <p
            style={{
              color: 'var(--text-secondary)',
              maxWidth: '600px',
              fontSize: '0.98rem',
              marginTop: '8px',
              lineHeight: 1.6,
            }}
          >
            Active adoption listings synced from Supabase. Health badges reflect only fields recorded by each shelter or guardian.
          </p>
        </div>

        <div style={{ display: 'flex', alignItems: 'center', gap: '8px', flexWrap: 'wrap' }}>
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
                {sp === 'All' ? 'All' : sp === 'Other' ? 'Other' : `${sp}s`}
              </button>
            );
          })}

          <button
            type="button"
            onClick={fetchPetsFromDatabase}
            disabled={loadingPets}
            className="btn-secondary"
            style={{ minHeight: '40px', padding: '8px 14px', fontSize: '0.84rem' }}
          >
            <RefreshCw
              size={14}
              style={{ animation: loadingPets ? 'spin 1s linear infinite' : 'none' }}
              aria-hidden="true"
            />
            <span>{loadingPets ? 'Syncing...' : 'Refresh'}</span>
          </button>
        </div>
      </div>

      {detailNotFound && (
        <div
          role="alert"
          className="dossier-card"
          style={{
            padding: '18px 20px',
            marginBottom: '20px',
            borderColor: 'color-mix(in srgb, var(--danger) 38%, transparent)',
          }}
        >
          <strong style={{ color: 'var(--danger)' }}>Listing not found.</strong>{' '}
          <span style={{ color: 'var(--text-secondary)', fontSize: '0.9rem' }}>
            This adoption listing may have been adopted or removed.
          </span>
        </div>
      )}

      {loadingPets ? (
        <div className="card-grid-responsive">
          {[0, 1, 2].map((i) => (
            <div key={i} className="dossier-card" style={{ overflow: 'hidden' }}>
              <div className="skeleton-shimmer" style={{ height: '220px', borderRadius: 0 }} />
              <div style={{ padding: '20px' }}>
                <div className="skeleton-shimmer" style={{ height: '22px', width: '55%', marginBottom: '12px' }} />
                <div className="skeleton-shimmer" style={{ height: '14px', width: '80%', marginBottom: '18px' }} />
                <div className="skeleton-shimmer" style={{ height: '42px', borderRadius: '10px' }} />
              </div>
            </div>
          ))}
        </div>
      ) : fetchError ? (
        <div
          role="alert"
          className="dossier-card"
          style={{
            textAlign: 'center',
            padding: '52px 24px',
            borderColor: 'color-mix(in srgb, var(--danger) 38%, transparent)',
          }}
        >
          <AlertCircle size={34} color="var(--danger)" style={{ margin: '0 auto 12px' }} />
          <h2 style={{ fontSize: '1.2rem', fontWeight: 600, marginBottom: '6px' }}>
            Unable to Load Adoption Listings
          </h2>
          <p style={{ fontSize: '0.9rem', color: 'var(--text-secondary)', marginBottom: '18px' }}>
            {fetchError}
          </p>
          <button type="button" onClick={fetchPetsFromDatabase} className="btn-primary">
            <RefreshCw size={15} />
            <span>Retry</span>
          </button>
        </div>
      ) : filteredPets.length === 0 ? (
        <div className="dossier-card" style={{ textAlign: 'center', padding: '56px 24px' }}>
          <Info size={34} color="var(--text-muted)" style={{ margin: '0 auto 12px' }} />
          <h2 style={{ fontSize: '1.2rem', fontWeight: 600, marginBottom: '8px' }}>
            {pets.length === 0
              ? 'No Pets Currently Listed for Adoption'
              : `No ${filterSpecies}s Available Currently`}
          </h2>
          <p style={{ fontSize: '0.9rem', color: 'var(--text-muted)', marginBottom: '18px' }}>
            {pets.length === 0
              ? 'Listings published inside the PetConnect AI app appear here automatically.'
              : 'Try switching back to "All" to see other companions.'}
          </p>
          {pets.length > 0 && (
            <button type="button" onClick={() => setFilterSpecies('All')} className="btn-primary">
              Show All Companions
            </button>
          )}
        </div>
      ) : (
        <div className="card-grid-responsive">
          {filteredPets.map((pet) => {
            const showCardImage = Boolean(pet.image_url) && !failedImages[pet.id];
            return (
              <div
                key={pet.id}
                className="dossier-card"
                onMouseMove={handleSheen}
                style={{ display: 'flex', flexDirection: 'column' }}
              >
                <button
                  type="button"
                  onClick={() => handleOpenPetDetail(pet)}
                  aria-label={`View adoption profile for ${pet.name}`}
                  style={{
                    position: 'relative',
                    height: '220px',
                    width: '100%',
                    overflow: 'hidden',
                    backgroundColor: 'var(--bg-inset)',
                    display: 'flex',
                    alignItems: 'center',
                    justifyContent: 'center',
                  }}
                >
                  {showCardImage ? (
                    <img
                      src={pet.image_url}
                      alt={pet.name}
                      onError={() =>
                        setFailedImages((prev) => ({ ...prev, [pet.id]: true }))
                      }
                      style={{
                        width: '100%',
                        height: '100%',
                        objectFit: 'cover',
                        transition: 'transform 0.48s var(--ease-editorial)',
                      }}
                      onMouseEnter={(e) => (e.currentTarget.style.transform = 'scale(1.05)')}
                      onMouseLeave={(e) => (e.currentTarget.style.transform = 'scale(1)')}
                    />
                  ) : (
                    <HeartHandshake size={42} color="var(--text-muted)" aria-hidden="true" />
                  )}
                  <span
                    style={{
                      position: 'absolute',
                      top: '12px',
                      right: '12px',
                      padding: '4px 10px',
                      borderRadius: '6px',
                      backgroundColor: 'rgba(14, 18, 16, 0.82)',
                      backdropFilter: 'blur(8px)',
                      fontSize: '0.72rem',
                      fontFamily: 'var(--font-mono)',
                      color: '#FFFFFF',
                      fontWeight: 700,
                      border: '1px solid rgba(255, 255, 255, 0.2)',
                    }}
                  >
                    {pet.species.toUpperCase()}
                  </span>
                </button>

                <div style={{ padding: '20px', display: 'flex', flexDirection: 'column', flex: 1 }}>
                  <div
                    style={{
                      display: 'flex',
                      justifyContent: 'space-between',
                      alignItems: 'baseline',
                      gap: '8px',
                      flexWrap: 'wrap',
                      marginBottom: '6px',
                    }}
                  >
                    <h3 style={{ fontSize: '1.3rem', fontWeight: 600 }}>{pet.name}</h3>
                    <span style={{ fontSize: '0.82rem', color: 'var(--text-muted)' }}>
                      {pet.age} · {pet.gender}
                    </span>
                  </div>

                  <div
                    style={{
                      display: 'flex',
                      alignItems: 'center',
                      gap: '5px',
                      color: 'var(--text-secondary)',
                      fontSize: '0.84rem',
                      marginBottom: '12px',
                    }}
                  >
                    <MapPin size={14} color="var(--primary)" aria-hidden="true" />
                    <span>
                      {pet.shelter_name} ({pet.location})
                    </span>
                  </div>

                  <p
                    style={{
                      color: 'var(--text-muted)',
                      fontSize: '0.86rem',
                      lineHeight: 1.5,
                      marginBottom: '14px',
                      display: '-webkit-box',
                      WebkitLineClamp: 3,
                      WebkitBoxOrient: 'vertical',
                      overflow: 'hidden',
                    }}
                  >
                    {pet.story}
                  </p>

                  {pet.personality.length > 0 && (
                    <div style={{ display: 'flex', flexWrap: 'wrap', gap: '6px', marginBottom: '14px' }}>
                      {pet.personality.slice(0, 4).map((trait, i) => (
                        <span
                          key={i}
                          style={{
                            fontSize: '0.72rem',
                            padding: '3px 8px',
                            borderRadius: '6px',
                            backgroundColor: 'var(--bg-inset)',
                            border: '1px solid var(--border-subtle)',
                            color: 'var(--text-secondary)',
                          }}
                        >
                          {trait}
                        </span>
                      ))}
                    </div>
                  )}

                  <div
                    style={{
                      display: 'flex',
                      flexWrap: 'wrap',
                      gap: '10px',
                      fontSize: '0.78rem',
                      color: 'var(--text-secondary)',
                      paddingBottom: '14px',
                      borderBottom: '1px solid var(--border-subtle)',
                      marginBottom: '14px',
                      marginTop: 'auto',
                    }}
                  >
                    {pet.vaccinated && (
                      <div style={{ display: 'flex', alignItems: 'center', gap: '4px' }}>
                        <ShieldCheck size={14} color="var(--primary)" aria-hidden="true" />
                        <span>Vaccinated</span>
                      </div>
                    )}
                    {pet.neutered && (
                      <div style={{ display: 'flex', alignItems: 'center', gap: '4px' }}>
                        <ShieldCheck size={14} color="var(--primary)" aria-hidden="true" />
                        <span>Neutered</span>
                      </div>
                    )}
                    {pet.microchipped && (
                      <div style={{ display: 'flex', alignItems: 'center', gap: '4px' }}>
                        <ShieldCheck size={14} color="var(--primary)" aria-hidden="true" />
                        <span>Microchipped</span>
                      </div>
                    )}
                    {!pet.vaccinated && !pet.neutered && !pet.microchipped && (
                      <span style={{ color: 'var(--text-muted)', fontStyle: 'italic' }}>
                        Health status not yet recorded
                      </span>
                    )}
                  </div>

                  <button
                    type="button"
                    onClick={() => handleOpenPetDetail(pet)}
                    className="btn-primary"
                    style={{ width: '100%', fontSize: '0.88rem' }}
                  >
                    <Heart size={15} />
                    <span>Meet {pet.name}</span>
                  </button>
                </div>
              </div>
            );
          })}
        </div>
      )}

      <AppDownloadBanner
        title="Adopt, list pets & receive inquiries in-app"
        description="Get instant mobile notifications when shelters review your application or respond to a listing."
      />

      {/* Innovative Feature #3: Privacy-Safe Public Application Tracker */}
      <section
        aria-label="Track adoption application"
        className="flat-card"
        style={{ marginTop: '24px', padding: '22px 24px' }}
      >
        <div
          style={{
            display: 'flex',
            flexWrap: 'wrap',
            alignItems: 'center',
            justifyContent: 'space-between',
            gap: '16px',
          }}
        >
          <div style={{ minWidth: '220px', flex: '1 1 280px' }}>
            <div className="eyebrow-mono" style={{ color: 'var(--primary)', marginBottom: '4px' }}>
              APPLICATION TRACKER
            </div>
            <h2 style={{ fontSize: '1.15rem', fontWeight: 600, marginBottom: '4px' }}>
              Already applied? Check your status
            </h2>
            <p style={{ fontSize: '0.84rem', color: 'var(--text-secondary)' }}>
              Enter your <code>PC-XXXXXX</code> code to see real-time review status — zero personal info shown.
            </p>
          </div>
          <form
            onSubmit={handleLookupTrackingCode}
            style={{ display: 'flex', gap: '8px', flexWrap: 'wrap', flex: '1 1 280px', maxWidth: '420px' }}
          >
            <input
              type="text"
              value={trackerInput}
              onChange={(e) => {
                setTrackerInput(e.target.value.toUpperCase());
                if (trackerError) setTrackerError(null);
              }}
              placeholder="PC-XXXXXX"
              aria-label="Application tracking code"
              className="field-input"
              style={{
                flex: '1 1 160px',
                fontFamily: 'var(--font-mono)',
                letterSpacing: '0.08em',
                textTransform: 'uppercase',
              }}
            />
            <button
              type="submit"
              disabled={trackerLoading}
              className="btn-secondary"
              style={{ flexShrink: 0, padding: '10px 18px' }}
            >
              {trackerLoading ? 'Checking...' : 'Check Status'}
            </button>
          </form>
        </div>

        {trackerError && (
          <p role="alert" style={{ marginTop: '12px', color: 'var(--danger)', fontSize: '0.84rem', fontWeight: 600 }}>
            {trackerError}
          </p>
        )}

        {trackerResult && (
          <div
            role="status"
            style={{
              marginTop: '14px',
              padding: '12px 16px',
              borderRadius: '10px',
              backgroundColor: 'var(--primary-subtle)',
              border: '1px solid color-mix(in srgb, var(--primary) 35%, transparent)',
              display: 'flex',
              flexWrap: 'wrap',
              gap: '12px',
              alignItems: 'center',
              justifyContent: 'space-between',
            }}
          >
            <div>
              <span style={{ fontFamily: 'var(--font-mono)', fontWeight: 700, color: 'var(--primary)', marginRight: '10px' }}>
                {trackerResult.tracking_code}
              </span>
              <strong>{trackerResult.pet_name}</strong>
            </div>
            <span className="pill-badge success">
              {trackerResult.status.replace(/_/g, ' ').toUpperCase()}
            </span>
          </div>
        )}
      </section>

      {applicationModal}
    </div>
  );
};
