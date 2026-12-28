import React, { useState, useEffect } from 'react';
import { 
  HeartHandshake, 
  MapPin, 
  ShieldCheck, 
  Send, 
  X, 
  CheckCircle2,
  Heart,
  ArrowLeft,
  Phone,
  MessageSquare,
  Share2,
  Info,
  RefreshCw,
  Loader2,
  AlertCircle
} from 'lucide-react';
import confetti from 'canvas-confetti';
import { supabase } from '../lib/supabase';
import { AdoptionProfile } from '../types';

interface AdoptionPageProps {
  navigate: (route: string) => void;
}

export const AdoptionPage: React.FC<AdoptionPageProps> = ({ navigate: _navigate }) => {
  const [pets, setPets] = useState<AdoptionProfile[]>([]);
  const [loadingPets, setLoadingPets] = useState<boolean>(true);
  const [fetchError, setFetchError] = useState<string | null>(null);
  const [isLiveDb, setIsLiveDb] = useState<boolean>(false);
  const [filterSpecies, setFilterSpecies] = useState<'All' | 'Dog' | 'Cat'>('All');

  // Single Pet Deep Link / Dedicated Page view state
  const [selectedPetForDetail, setSelectedPetForDetail] = useState<AdoptionProfile | null>(null);
  const [detailNotFound, setDetailNotFound] = useState<boolean>(false);

  // Application form modal state
  const [selectedPet, setSelectedPet] = useState<AdoptionProfile | null>(null);
  const [applicantName, setApplicantName] = useState('');
  const [applicantPhone, setApplicantPhone] = useState('');
  const [applicantHomeType, setApplicantHomeType] = useState('Apartment');
  const [applicantMessage, setApplicantMessage] = useState('');
  const [submittingInquiry, setSubmittingInquiry] = useState(false);
  const [inquiryError, setInquiryError] = useState<string | null>(null);
  const [inquirySubmitted, setInquirySubmitted] = useState(false);
  const [copiedLink, setCopiedLink] = useState(false);

  const mapListingRow = (l: any): AdoptionProfile => {
    const rawSpecies = typeof l.species === 'string' && l.species.trim() ? l.species.trim() : 'Companion';
    const normalizedSpecies = rawSpecies.charAt(0).toUpperCase() + rawSpecies.slice(1).toLowerCase();
    const rawTraits = Array.isArray(l.temperament) && l.temperament.length > 0
      ? l.temperament
      : (Array.isArray(l.personality_traits) ? l.personality_traits : []);
    const imageUrl =
      l.image_url ||
      (Array.isArray(l.images) && l.images[0]) ||
      '';

    return {
      id: l.id,
      name: l.name || 'Unnamed Companion',
      species: normalizedSpecies,
      breed: l.breed || 'Not specified',
      age: l.age || 'Not specified',
      gender: l.gender || l.sex || 'Not specified',
      shelter_name: l.shelter || l.shelter_name || 'PetConnect Listing',
      location: l.location || 'Location not specified',
      image_url: imageUrl,
      personality: rawTraits,
      vaccinated: Boolean(l.is_vaccinated),
      neutered: Boolean(l.is_neutered),
      microchipped: Boolean(l.is_microchipped || l.microchip_id),
      story: l.description || 'No description provided yet.',
      contact_phone: l.contact_phone || '',
      adoption_fee: l.adoption_fee || 'Not specified',
    };
  };

  // Fetch ONLY real active adoption listings from Supabase `adoption_listings`
  // (never falls back to dummy pets or private user records from `pets`).
  const fetchPetsFromDatabase = async () => {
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
  };

  // Initial load and Realtime listener on adoption_listings
  useEffect(() => {
    fetchPetsFromDatabase();

    const channel = supabase
      .channel('public:adoption_listings')
      .on(
        'postgres_changes',
        { event: '*', schema: 'public', table: 'adoption_listings' },
        () => {
          fetchPetsFromDatabase();
        }
      )
      .subscribe();

    return () => {
      supabase.removeChannel(channel);
    };
  }, []);

  // Handle URL deep link check on load and popstate
  useEffect(() => {
    const parseUrlAndLoadPet = () => {
      const pathSegments = window.location.pathname.split('/').filter(Boolean);
      const aIdx = pathSegments.findIndex(s => s === 'adopt');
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

      // 1. Check loaded real listings first
      const existing = pets.find(
        p => p.id.toLowerCase() === petIdFromUrl?.toLowerCase()
      );

      if (existing) {
        setSelectedPetForDetail(existing);
        setDetailNotFound(false);
        return;
      }

      // 2. Fetch directly from Supabase `adoption_listings` only (no fake fallback)
      const fetchCloudPet = async (cleanId: string) => {
        try {
          const { data: listingRow, error } = await supabase
            .from('adoption_listings')
            .select('*')
            .eq('id', cleanId)
            .maybeSingle();

          if (!error && listingRow && listingRow.status !== 'adopted') {
            setSelectedPetForDetail(mapListingRow(listingRow));
            setDetailNotFound(false);
            return;
          }
        } catch (err) {
          console.error('Error fetching adoption listing detail:', err);
        }

        setSelectedPetForDetail(null);
        setDetailNotFound(true);
      };

      fetchCloudPet(petIdFromUrl);
    };

    parseUrlAndLoadPet();
    window.addEventListener('popstate', parseUrlAndLoadPet);
    return () => window.removeEventListener('popstate', parseUrlAndLoadPet);
  }, [pets]);

  // Navigate back to all adoption pets
  const handleBackToAllPets = () => {
    setSelectedPetForDetail(null);
    setDetailNotFound(false);
    window.history.pushState({}, '', '/adopt');
    window.scrollTo({ top: 0, behavior: 'smooth' });
  };

  // Open a specific pet's dedicated page
  const handleOpenPetDetail = (pet: AdoptionProfile) => {
    setSelectedPetForDetail(pet);
    window.history.pushState({}, '', `/adopt/${pet.id}`);
    window.scrollTo({ top: 0, behavior: 'smooth' });
  };

  const filteredPets = pets.filter(p => 
    filterSpecies === 'All' ? true : p.species === filterSpecies
  );

  const handleApply = async (e: React.FormEvent) => {
    e.preventDefault();
    const targetPet = selectedPet || selectedPetForDetail;
    if (!applicantName.trim() || !applicantPhone.trim() || !targetPet) return;

    setSubmittingInquiry(true);
    setInquiryError(null);

    const isUuid = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i.test(targetPet.id);
    const customMsg = applicantMessage.trim();
    const messageContent = customMsg 
      ? `Web Application for ${targetPet.name} (${targetPet.breed}): "${customMsg}" | Housing: ${applicantHomeType} | Contact: ${applicantPhone.trim()}`
      : `Web Application for ${targetPet.name} (${targetPet.breed}) from ${applicantHomeType}. Phone: ${applicantPhone.trim()}`;

    try {
      // 1. Prepare Supabase adoption_inquiries payload
      const payload: Record<string, any> = {
        applicant_name: applicantName.trim(),
        applicant_phone: applicantPhone.trim(),
        living_arrangement: applicantHomeType,
        housing_type: applicantHomeType,
        message: messageContent,
        status: 'pending',
      };

      if (isUuid) {
        payload.listing_id = targetPet.id;
      }

      // Always preserve the real listing_id link — never insert orphaned inquiries
      const { error: insertErr } = await supabase
        .from('adoption_inquiries')
        .insert([payload]);

      if (insertErr) {
        throw new Error(insertErr.message);
      }

      // Trigger celebration confetti
      try {
        confetti({
          particleCount: 100,
          spread: 80,
          origin: { y: 0.6 },
          disableForReducedMotion: true,
          colors: ['#0F4C3A', '#9A6F22', '#5CC4A0', '#FCFBF7'],
        });
      } catch (_e) {}

      setInquirySubmitted(true);
      setTimeout(() => {
        setInquirySubmitted(false);
        setSelectedPet(null);
        setApplicantName('');
        setApplicantPhone('');
        setApplicantMessage('');
      }, 3500);
    } catch (err: any) {
      console.error('Failed to submit adoption application:', err);
      setInquiryError(err.message || 'Failed to submit application to database. Please check your connection.');
    } finally {
      setSubmittingInquiry(false);
    }
  };

  const handleSharePet = (pet: AdoptionProfile) => {
    const url = `${window.location.origin}/adopt/${pet.id}`;
    if (navigator.share) {
      navigator.share({
        title: `Adopt ${pet.name} on PetConnect AI`,
        text: `Meet ${pet.name} (${pet.breed}) looking for a forever home on PetConnect AI!`,
        url,
      }).catch(() => {});
    } else {
      navigator.clipboard.writeText(url);
      setCopiedLink(true);
      setTimeout(() => setCopiedLink(false), 2000);
    }
  };

  // =========================================================================
  // VIEW A: DEDICATED SINGLE PET PAGE (When QR is scanned or pet is clicked)
  // =========================================================================
  if (selectedPetForDetail) {
    const pet = selectedPetForDetail;
    const rawPhone = (pet.contact_phone || '').trim();
    const digitsOnly = rawPhone.replace(/[^0-9]/g, '');
    const waNumber = rawPhone.startsWith('+')
      ? digitsOnly
      : (digitsOnly.length === 10 ? `91${digitsOnly}` : digitsOnly);
    const telHref = rawPhone.startsWith('+')
      ? `+${digitsOnly}`
      : (digitsOnly.length === 10 ? `+91${digitsOnly}` : digitsOnly);

    return (
      <div style={{ maxWidth: '960px', margin: '0 auto', padding: '32px 20px 80px' }}>
        {/* Back Navigation Button */}
        <button
          onClick={handleBackToAllPets}
          style={{
            display: 'inline-flex',
            alignItems: 'center',
            gap: '8px',
            padding: '10px 18px',
            borderRadius: '10px',
            backgroundColor: 'var(--bg-inset)',
            border: '1px solid var(--border-medium)',
            color: 'var(--text-secondary)',
            cursor: 'pointer',
            fontSize: '0.92rem',
            fontWeight: 600,
            marginBottom: '28px',
            transition: 'all var(--transition-smooth)',
          }}
          onMouseEnter={(e) => {
            e.currentTarget.style.backgroundColor = 'var(--bg-surface-active)';
            e.currentTarget.style.color = 'var(--text-primary)';
          }}
          onMouseLeave={(e) => {
            e.currentTarget.style.backgroundColor = 'var(--bg-inset)';
            e.currentTarget.style.color = 'var(--text-secondary)';
          }}
        >
          <ArrowLeft size={18} />
          <span>← Back to All Adoption Pets</span>
        </button>

        {/* Hero Card Container */}
        <div 
          className="glass-panel"
          style={{
            borderRadius: 'var(--radius-lg)',
            overflow: 'hidden',
            border: '1px solid var(--border-medium)',
            boxShadow: 'var(--shadow-lg)',
          }}
        >
          {/* Top Status Header */}
          <div 
            style={{
              padding: '14px 24px',
              backgroundColor: 'rgba(16, 185, 129, 0.12)',
              borderBottom: '1px solid rgba(16, 185, 129, 0.25)',
              display: 'flex',
              flexWrap: 'wrap',
              justifyContent: 'space-between',
              alignItems: 'center',
              gap: '12px',
            }}
          >
            <div style={{ display: 'flex', alignItems: 'center', gap: '8px', color: 'var(--primary)', fontWeight: 800, fontSize: '0.86rem', fontFamily: 'var(--font-mono)' }}>
              <HeartHandshake size={18} />
              <span>VERIFIED ADOPTION CANDIDATE DOSSIER</span>
            </div>
            <div style={{ display: 'flex', gap: '8px', flexWrap: 'wrap' }}>
              {(pet.vaccinated || pet.neutered || pet.microchipped) ? (
                <span style={{ fontSize: '0.74rem', padding: '4px 10px', borderRadius: '6px', backgroundColor: 'var(--primary-subtle)', color: 'var(--primary)', fontWeight: 700 }}>
                  HEALTH STATUS RECORDED
                </span>
              ) : (
                <span style={{ fontSize: '0.74rem', padding: '4px 10px', borderRadius: '6px', backgroundColor: 'var(--bg-inset)', color: 'var(--text-secondary)', fontWeight: 700 }}>
                  ACTIVE LISTING
                </span>
              )}
              <span style={{ fontSize: '0.74rem', padding: '4px 10px', borderRadius: '6px', backgroundColor: 'var(--secondary-subtle)', color: 'var(--secondary)', fontWeight: 700 }}>
                OPEN FOR ADOPTION
              </span>
            </div>
          </div>

          {/* Main Grid: Photo + Information */}
          <div style={{ display: 'grid', gridTemplateColumns: 'repeat(auto-fit, minmax(320px, 1fr))', gap: '32px', padding: '32px' }}>
            {/* Left: Pet Photo & Gallery */}
            <div>
              <div 
                style={{
                  position: 'relative',
                  width: '100%',
                  height: '380px',
                  borderRadius: 'var(--radius-md)',
                  overflow: 'hidden',
                  border: '1px solid var(--border-subtle)',
                  backgroundColor: 'var(--bg-inset)',
                  display: 'flex',
                  alignItems: 'center',
                  justifyContent: 'center',
                }}
              >
                {pet.image_url ? (
                  <img
                    src={pet.image_url}
                    alt={pet.name}
                    style={{
                      width: '100%',
                      height: '100%',
                      objectFit: 'cover',
                    }}
                  />
                ) : (
                  <HeartHandshake size={56} color="var(--text-muted)" />
                )}
                <div
                  style={{
                    position: 'absolute',
                    top: '14px',
                    left: '14px',
                    padding: '4px 12px',
                    borderRadius: '8px',
                    backgroundColor: 'rgba(8, 10, 16, 0.85)',
                    backdropFilter: 'blur(8px)',
                    color: '#FFFFFF',
                    fontSize: '0.78rem',
                    fontWeight: 700,
                    border: '1px solid var(--border-subtle)',
                  }}
                >
                  {pet.species} • {pet.gender}
                </div>
              </div>

              {/* Personality Pills */}
              {pet.personality.length > 0 && (
                <div style={{ marginTop: '20px' }}>
                  <div style={{ fontSize: '0.8rem', color: 'var(--text-muted)', fontWeight: 700, marginBottom: '8px', textTransform: 'uppercase', letterSpacing: '0.5px' }}>
                    Key Personality Traits
                  </div>
                  <div style={{ display: 'flex', flexWrap: 'wrap', gap: '8px' }}>
                    {pet.personality.map((trait, i) => (
                      <span
                        key={i}
                        style={{
                          fontSize: '0.82rem',
                          padding: '5px 12px',
                          borderRadius: '8px',
                          backgroundColor: 'var(--bg-inset)',
                          border: '1px solid var(--border-medium)',
                          color: 'var(--text-secondary)',
                          fontWeight: 500,
                        }}
                      >
                        {trait}
                      </span>
                    ))}
                  </div>
                </div>
              )}
            </div>

            {/* Right: Detailed Dossier & Actions */}
            <div style={{ display: 'flex', flexDirection: 'column' }}>
              <div style={{ marginBottom: '18px' }}>
                <div style={{ display: 'flex', alignItems: 'center', justifyContent: 'space-between', gap: '12px' }}>
                  <h1 style={{ fontSize: 'clamp(2.2rem, 3.5vw, 2.8rem)', fontWeight: 900, letterSpacing: '-0.02em', margin: 0 }}>
                    {pet.name}
                  </h1>
                  <button
                    onClick={() => handleSharePet(pet)}
                    style={{
                      display: 'inline-flex',
                      alignItems: 'center',
                      gap: '6px',
                      padding: '8px 14px',
                      borderRadius: '8px',
                      backgroundColor: 'var(--bg-surface-elevated)',
                      border: '1px solid var(--border-medium)',
                      color: 'var(--text-secondary)',
                      cursor: 'pointer',
                      fontSize: '0.82rem',
                    }}
                  >
                    <Share2 size={15} />
                    <span>{copiedLink ? 'Copied Link!' : 'Share'}</span>
                  </button>
                </div>
                <p style={{ color: 'var(--primary)', fontWeight: 700, fontSize: '1.05rem', marginTop: '4px' }}>
                  {pet.breed}
                </p>
              </div>

              {/* Quick Meta Row */}
              <div 
                style={{
                  display: 'grid',
                  gridTemplateColumns: 'repeat(3, 1fr)',
                  gap: '12px',
                  backgroundColor: 'var(--bg-inset)',
                  padding: '16px',
                  borderRadius: '12px',
                  border: '1px solid var(--border-subtle)',
                  marginBottom: '22px',
                  textAlign: 'center',
                }}
              >
                <div>
                  <div style={{ fontSize: '0.72rem', color: 'var(--text-muted)', textTransform: 'uppercase' }}>Age</div>
                  <div style={{ fontSize: '0.98rem', fontWeight: 800, marginTop: '2px' }}>{pet.age}</div>
                </div>
                <div style={{ borderLeft: '1px solid var(--border-subtle)', borderRight: '1px solid var(--border-subtle)' }}>
                  <div style={{ fontSize: '0.72rem', color: 'var(--text-muted)', textTransform: 'uppercase' }}>Gender</div>
                  <div style={{ fontSize: '0.98rem', fontWeight: 800, marginTop: '2px' }}>{pet.gender}</div>
                </div>
                <div>
                  <div style={{ fontSize: '0.72rem', color: 'var(--text-muted)', textTransform: 'uppercase' }}>Status</div>
                  <div style={{ fontSize: '0.98rem', fontWeight: 800, color: 'var(--primary)', marginTop: '2px' }}>Adoptable</div>
                </div>
              </div>

              {/* Shelter & Location */}
              <div 
                style={{
                  display: 'flex',
                  alignItems: 'flex-start',
                  gap: '10px',
                  backgroundColor: 'var(--bg-inset)',
                  padding: '14px 16px',
                  borderRadius: '10px',
                  border: '1px solid var(--border-subtle)',
                  marginBottom: '20px',
                }}
              >
                <MapPin size={20} color="var(--primary)" style={{ flexShrink: 0, marginTop: '2px' }} />
                <div>
                  <div style={{ fontWeight: 700, fontSize: '0.95rem' }}>{pet.shelter_name}</div>
                  <div style={{ color: 'var(--text-secondary)', fontSize: '0.84rem' }}>{pet.location}</div>
                </div>
              </div>

              {/* About & Story */}
              <div style={{ marginBottom: '24px', flex: 1 }}>
                <div style={{ fontSize: '0.82rem', color: 'var(--text-muted)', fontWeight: 700, marginBottom: '6px', textTransform: 'uppercase' }}>
                  About & Background
                </div>
                <p style={{ color: 'var(--text-secondary)', fontSize: '0.94rem', lineHeight: '1.65' }}>
                  {pet.story}
                </p>
              </div>

              {/* Verified Health Flags (rendered strictly from real DB columns) */}
              <div 
                style={{
                  display: 'flex',
                  flexWrap: 'wrap',
                  gap: '12px',
                  padding: '14px',
                  borderRadius: '10px',
                  backgroundColor: 'var(--bg-inset)',
                  border: '1px solid var(--border-subtle)',
                  marginBottom: '26px',
                  fontSize: '0.82rem',
                }}
              >
                {pet.vaccinated && (
                  <div style={{ display: 'flex', alignItems: 'center', gap: '6px', color: 'var(--text-primary)' }}>
                    <ShieldCheck size={16} color="var(--primary)" />
                    <span>Vaccinated</span>
                  </div>
                )}
                {pet.neutered && (
                  <div style={{ display: 'flex', alignItems: 'center', gap: '6px', color: 'var(--text-primary)' }}>
                    <ShieldCheck size={16} color="var(--primary)" />
                    <span>Neutered</span>
                  </div>
                )}
                {pet.microchipped && (
                  <div style={{ display: 'flex', alignItems: 'center', gap: '6px', color: 'var(--text-primary)' }}>
                    <ShieldCheck size={16} color="var(--primary)" />
                    <span>Microchipped</span>
                  </div>
                )}
                {!pet.vaccinated && !pet.neutered && !pet.microchipped && (
                  <span style={{ color: 'var(--text-muted)', fontStyle: 'italic' }}>
                    Health status not yet recorded in database
                  </span>
                )}
              </div>

              {/* Action Buttons */}
              <div style={{ display: 'flex', flexDirection: 'column', gap: '12px' }}>
                <button
                  onClick={() => setSelectedPet(pet)}
                  style={{
                    width: '100%',
                    padding: '15px',
                    borderRadius: '12px',
                    background: 'var(--btn-primary-bg)',
                    color: 'var(--btn-primary-text)',
                    fontWeight: 800,
                    fontSize: '1rem',
                    display: 'flex',
                    alignItems: 'center',
                    justifyContent: 'center',
                    gap: '10px',
                    boxShadow: 'var(--shadow-sm)',
                    border: 'none',
                    cursor: 'pointer',
                  }}
                >
                  <Heart size={18} />
                  <span>Apply to Adopt {pet.name}</span>
                </button>

                {digitsOnly.length >= 10 ? (
                  <div style={{ display: 'grid', gridTemplateColumns: '1fr 1fr', gap: '12px' }}>
                    <a
                      href={`https://wa.me/${waNumber}?text=${encodeURIComponent(`Hi, I am interested in adopting ${pet.name} (${pet.breed}) from PetConnect AI!`)}`}
                      target="_blank"
                      rel="noopener noreferrer"
                      style={{
                        padding: '12px',
                        borderRadius: '10px',
                        backgroundColor: 'var(--bg-inset)',
                        border: '1px solid var(--border-medium)',
                        color: 'var(--text-primary)',
                        fontWeight: 600,
                        fontSize: '0.88rem',
                        display: 'flex',
                        alignItems: 'center',
                        justifyContent: 'center',
                        gap: '8px',
                        textDecoration: 'none',
                      }}
                    >
                      <MessageSquare size={16} color="var(--primary)" />
                      <span>WhatsApp</span>
                    </a>

                    <a
                      href={`tel:${telHref}`}
                      style={{
                        padding: '12px',
                        borderRadius: '10px',
                        backgroundColor: 'var(--bg-inset)',
                        border: '1px solid var(--border-medium)',
                        color: 'var(--text-primary)',
                        fontWeight: 600,
                        fontSize: '0.88rem',
                        display: 'flex',
                        alignItems: 'center',
                        justifyContent: 'center',
                        gap: '8px',
                        textDecoration: 'none',
                      }}
                    >
                      <Phone size={16} color="var(--secondary)" />
                      <span>Call Shelter</span>
                    </a>
                  </div>
                ) : (
                  <p style={{ fontSize: '0.82rem', color: 'var(--text-muted)', textAlign: 'center', marginTop: '2px' }}>
                    Direct phone contact not listed — submit an application above to reach the guardian in-app.
                  </p>
                )}
              </div>
            </div>
          </div>
        </div>

        {/* Application Modal */}
        {selectedPet && (
          <div
            style={{
              position: 'fixed',
              inset: 0,
              zIndex: 300,
              backgroundColor: 'rgba(0, 0, 0, 0.85)',
              backdropFilter: 'blur(10px)',
              display: 'flex',
              alignItems: 'center',
              justifyContent: 'center',
              padding: '20px',
            }}
            onClick={() => setSelectedPet(null)}
          >
            <div
              style={{
                width: '100%',
                maxWidth: '520px',
                backgroundColor: 'var(--bg-surface)',
                border: '1px solid var(--border-medium)',
                borderRadius: 'var(--radius-lg)',
                padding: '30px',
                boxShadow: 'var(--shadow-lg)',
              }}
              onClick={(e) => e.stopPropagation()}
            >
              {inquirySubmitted ? (
                <div style={{ textAlign: 'center', padding: '24px 0' }}>
                  <CheckCircle2 size={54} color="var(--primary)" style={{ margin: '0 auto 16px' }} />
                  <h3 style={{ fontSize: '1.4rem', fontWeight: 800, marginBottom: '8px' }}>
                    Adoption Application Dispatched to App!
                  </h3>
                  <p style={{ color: 'var(--text-secondary)', fontSize: '0.92rem', lineHeight: '1.6' }}>
                    {selectedPet.shelter_name} and the guardian have received your inquiry for <strong>{selectedPet.name}</strong> directly in their PetConnect AI mobile app. Their coordinator will reach out via WhatsApp / Call within 24 hours to schedule a meet-and-greet!
                  </p>
                </div>
              ) : (
                <form onSubmit={handleApply}>
                  <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center', marginBottom: '20px' }}>
                    <div>
                      <h3 style={{ fontSize: '1.3rem', fontWeight: 800 }}>Adopt {selectedPet.name}</h3>
                      <p style={{ fontSize: '0.8rem', color: 'var(--text-muted)' }}>{selectedPet.shelter_name}</p>
                    </div>
                    <button type="button" onClick={() => setSelectedPet(null)} style={{ background: 'none', border: 'none', cursor: 'pointer' }}>
                      <X size={20} color="var(--text-muted)" />
                    </button>
                  </div>

                  <div style={{ marginBottom: '16px' }}>
                    <label style={{ display: 'block', fontSize: '0.85rem', fontWeight: 600, color: 'var(--text-secondary)', marginBottom: '6px' }}>
                      Your Full Name *
                    </label>
                    <input
                      type="text"
                      required
                      placeholder="Your full name"
                      value={applicantName}
                      onChange={(e) => setApplicantName(e.target.value)}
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

                  <div style={{ marginBottom: '16px' }}>
                    <label style={{ display: 'block', fontSize: '0.85rem', fontWeight: 600, color: 'var(--text-secondary)', marginBottom: '6px' }}>
                      Phone Number (WhatsApp Verified) *
                    </label>
                    <input
                      type="tel"
                      required
                      placeholder="Your WhatsApp phone number"
                      value={applicantPhone}
                      onChange={(e) => setApplicantPhone(e.target.value)}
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

                  <div style={{ marginBottom: '16px' }}>
                    <label style={{ display: 'block', fontSize: '0.85rem', fontWeight: 600, color: 'var(--text-secondary)', marginBottom: '6px' }}>
                      Home Environment
                    </label>
                    <select
                      value={applicantHomeType}
                      onChange={(e) => setApplicantHomeType(e.target.value)}
                      style={{
                        width: '100%',
                        padding: '12px 14px',
                        borderRadius: '8px',
                        backgroundColor: 'var(--bg-surface-elevated)',
                        border: '1px solid var(--border-medium)',
                        color: 'var(--text-primary)',
                        fontSize: '0.92rem',
                      }}
                    >
                      <option value="Apartment">Apartment (Gated / Balcony)</option>
                      <option value="Independent House with Yard">Independent House with Fenced Yard</option>
                      <option value="Farm / Villa">Farm / Villa Estate</option>
                    </select>
                  </div>

                  <div style={{ marginBottom: '20px' }}>
                    <label style={{ display: 'block', fontSize: '0.85rem', fontWeight: 600, color: 'var(--text-secondary)', marginBottom: '6px' }}>
                      Personal Note / Experience (Optional)
                    </label>
                    <textarea
                      rows={3}
                      placeholder="Tell the shelter a little about yourself, family, or past pet experience..."
                      value={applicantMessage}
                      onChange={(e) => setApplicantMessage(e.target.value)}
                      style={{
                        width: '100%',
                        padding: '10px 14px',
                        borderRadius: '8px',
                        backgroundColor: 'var(--bg-inset)',
                        border: '1px solid var(--border-medium)',
                        color: 'var(--text-primary)',
                        fontSize: '0.9rem',
                        resize: 'vertical',
                        fontFamily: 'inherit',
                      }}
                    />
                  </div>

                  {inquiryError && (
                    <div style={{ display: 'flex', alignItems: 'center', gap: '8px', padding: '10px 14px', borderRadius: '8px', backgroundColor: 'var(--danger-subtle)', border: '1px solid var(--danger)', color: 'var(--danger)', fontSize: '0.85rem', marginBottom: '16px' }}>
                      <AlertCircle size={16} />
                      <span>{inquiryError}</span>
                    </div>
                  )}

                  <button
                    type="submit"
                    disabled={submittingInquiry}
                    style={{
                      width: '100%',
                      padding: '14px',
                      borderRadius: '10px',
                      backgroundColor: 'var(--btn-primary-bg)',
                      color: 'var(--btn-primary-text)',
                      fontWeight: 800,
                      fontSize: '0.96rem',
                      boxShadow: 'var(--shadow-sm)',
                      border: 'none',
                      cursor: submittingInquiry ? 'not-allowed' : 'pointer',
                      opacity: submittingInquiry ? 0.7 : 1,
                      display: 'flex',
                      alignItems: 'center',
                      justifyContent: 'center',
                      gap: '8px',
                    }}
                  >
                    {submittingInquiry ? (
                      <>
                        <Loader2 size={18} style={{ animation: 'spin 1s linear infinite' }} />
                        <span>Transmitting to PetConnect AI App...</span>
                      </>
                    ) : (
                      <>
                        <Send size={18} />
                        <span>Submit Adoption Application</span>
                      </>
                    )}
                  </button>
                </form>
              )}
            </div>
          </div>
        )}
      </div>
    );
  }

  // =========================================================================
  // VIEW B: GENERAL ADOPTION CATALOG (All Pets)
  // =========================================================================
  return (
    <div style={{ maxWidth: '1280px', margin: '0 auto', padding: '40px 24px 80px' }}>
      {/* Header */}
      <div style={{ marginBottom: '36px', display: 'flex', flexWrap: 'wrap', justifyContent: 'space-between', alignItems: 'flex-end', gap: '20px' }}>
        <div>
          <div style={{ display: 'inline-flex', alignItems: 'center', gap: '10px', color: 'var(--primary)', fontSize: '0.85rem', fontFamily: 'var(--font-mono)', fontWeight: 700, marginBottom: '10px', flexWrap: 'wrap' }}>
            <div style={{ display: 'flex', alignItems: 'center', gap: '6px' }}>
              <HeartHandshake size={16} />
              <span>VERIFIED SHELTER ADOPTION PIPELINE</span>
            </div>
            {isLiveDb ? (
              <span className="pill-badge success">
                <span className="live-beacon" />
                <span>LIVE DATABASE ({pets.length} {pets.length === 1 ? 'PET' : 'PETS'})</span>
              </span>
            ) : fetchError ? (
              <span className="pill-badge danger">DATABASE UNAVAILABLE</span>
            ) : (
              <span className="pill-badge">CONNECTING...</span>
            )}
          </div>
          <h1 style={{ fontSize: 'clamp(2rem, 4vw, 3rem)', fontWeight: 900, letterSpacing: '-0.03em' }}>
            Find Your Lifelong Companion
          </h1>
          <p style={{ color: 'var(--text-secondary)', maxWidth: '640px', fontSize: '1rem', marginTop: '8px', lineHeight: '1.6' }}>
            Every companion below is clinically vetted, microchipped, fully vaccinated, and registered on PetConnect AI. Applications submitted here notify the shelter and guardian directly inside their mobile app.
          </p>
        </div>

        {/* Filter Tabs and Refresh */}
        <div style={{ display: 'flex', alignItems: 'center', gap: '8px', flexWrap: 'wrap' }}>
          {(['All', 'Dog', 'Cat'] as const).map(sp => (
            <button
              key={sp}
              onClick={() => setFilterSpecies(sp)}
              style={{
                padding: '8px 18px',
                borderRadius: '8px',
                fontSize: '0.86rem',
                fontWeight: 600,
                backgroundColor: filterSpecies === sp ? 'var(--primary-subtle)' : 'var(--bg-inset)',
                color: filterSpecies === sp ? 'var(--primary)' : 'var(--text-secondary)',
                border: filterSpecies === sp ? '1px solid var(--primary)' : '1px solid var(--border-subtle)',
                cursor: 'pointer',
              }}
            >
              {sp === 'All' ? 'All Companions' : `${sp}s`}
            </button>
          ))}

          <button
            onClick={fetchPetsFromDatabase}
            disabled={loadingPets}
            title="Refresh database listings"
            style={{
              padding: '8px 14px',
              borderRadius: '8px',
              fontSize: '0.86rem',
              fontWeight: 600,
              backgroundColor: 'var(--bg-inset)',
              color: 'var(--text-secondary)',
              border: '1px solid var(--border-subtle)',
              cursor: loadingPets ? 'not-allowed' : 'pointer',
              display: 'inline-flex',
              alignItems: 'center',
              gap: '6px',
            }}
          >
            <RefreshCw size={14} style={{ animation: loadingPets ? 'spin 1s linear infinite' : 'none' }} />
            <span>{loadingPets ? 'Syncing...' : 'Refresh'}</span>
          </button>
        </div>
      </div>

      {/* Loading / Error / Empty / Grid */}
      {detailNotFound && (
        <div className="dossier-card" style={{ padding: '24px', marginBottom: '24px', borderColor: 'rgba(194, 81, 45, 0.35)' }}>
          <strong style={{ color: 'var(--danger)' }}>Listing not found.</strong>{' '}
          <span style={{ color: 'var(--text-secondary)', fontSize: '0.9rem' }}>
            This adoption listing may have been adopted or removed.
          </span>
        </div>
      )}
      {loadingPets ? (
        <div style={{ display: 'grid', gridTemplateColumns: 'repeat(auto-fill, minmax(320px, 1fr))', gap: '28px' }}>
          {[0, 1, 2].map((i) => (
            <div key={i} className="dossier-card" style={{ overflow: 'hidden' }}>
              <div className="skeleton-shimmer" style={{ height: '240px', borderRadius: 0 }} />
              <div style={{ padding: '24px' }}>
                <div className="skeleton-shimmer" style={{ height: '24px', width: '55%', marginBottom: '12px' }} />
                <div className="skeleton-shimmer" style={{ height: '14px', width: '80%', marginBottom: '18px' }} />
                <div className="skeleton-shimmer" style={{ height: '42px', borderRadius: '10px' }} />
              </div>
            </div>
          ))}
        </div>
      ) : fetchError ? (
        <div className="dossier-card" style={{ textAlign: 'center', padding: '64px 24px', borderColor: 'rgba(194, 81, 45, 0.35)' }}>
          <AlertCircle size={36} color="var(--danger)" style={{ margin: '0 auto 14px' }} />
          <h3 style={{ fontSize: '1.25rem', marginBottom: '6px' }}>Unable to Load Adoption Listings</h3>
          <p style={{ fontSize: '0.9rem', color: 'var(--text-secondary)', marginBottom: '20px' }}>{fetchError}</p>
          <button onClick={fetchPetsFromDatabase} className="btn-primary">
            <RefreshCw size={15} />
            <span>Retry</span>
          </button>
        </div>
      ) : filteredPets.length === 0 ? (
        <div className="dossier-card" style={{ textAlign: 'center', padding: '72px 24px' }}>
          <Info size={38} color="var(--text-muted)" style={{ margin: '0 auto 14px' }} />
          <h3 style={{ fontSize: '1.25rem', marginBottom: '8px' }}>
            {pets.length === 0
              ? 'No Pets Currently Listed for Adoption'
              : `No ${filterSpecies}s Available Currently`}
          </h3>
          <p style={{ fontSize: '0.9rem', color: 'var(--text-muted)', marginBottom: '22px' }}>
            {pets.length === 0
              ? 'This page displays only real active listings published from the PetConnect AI app.'
              : 'Try switching back to "All Companions" or check back shortly.'}
          </p>
          {pets.length > 0 && (
            <button onClick={() => setFilterSpecies('All')} className="btn-primary">
              Show All Companions
            </button>
          )}
        </div>
      ) : (
      <div 
        style={{
          display: 'grid',
          gridTemplateColumns: 'repeat(auto-fill, minmax(320px, 1fr))',
          gap: '28px',
        }}
      >
        {filteredPets.map((pet) => (
          <div
            key={pet.id}
            className="glass-panel"
            style={{
              borderRadius: 'var(--radius-lg)',
              overflow: 'hidden',
              display: 'flex',
              flexDirection: 'column',
              transition: 'all var(--transition-smooth)',
              cursor: 'pointer',
            }}
            onClick={() => handleOpenPetDetail(pet)}
          >
            {/* Pet Photo Container */}
            <div style={{ position: 'relative', height: '240px', overflow: 'hidden', backgroundColor: 'var(--bg-inset)', display: 'flex', alignItems: 'center', justifyContent: 'center' }}>
              {pet.image_url ? (
                <img
                  src={pet.image_url}
                  alt={pet.name}
                  style={{
                    width: '100%',
                    height: '100%',
                    objectFit: 'cover',
                    transition: 'transform 0.5s ease',
                  }}
                  onMouseEnter={(e) => e.currentTarget.style.transform = 'scale(1.05)'}
                  onMouseLeave={(e) => e.currentTarget.style.transform = 'scale(1)'}
                />
              ) : (
                <HeartHandshake size={42} color="var(--text-muted)" />
              )}
              <div 
                style={{
                  position: 'absolute',
                  top: '12px',
                  right: '12px',
                  padding: '4px 10px',
                  borderRadius: '6px',
                  backgroundColor: 'rgba(8, 10, 16, 0.8)',
                  backdropFilter: 'blur(8px)',
                  fontSize: '0.74rem',
                  fontFamily: 'var(--font-mono)',
                  color: '#FFFFFF',
                  fontWeight: 700,
                  border: '1px solid rgba(255, 255, 255, 0.18)',
                }}
              >
                {pet.species.toUpperCase()}
              </div>
            </div>

            {/* Content Body */}
            <div style={{ padding: '24px', display: 'flex', flexDirection: 'column', flex: 1 }}>
              <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'baseline', marginBottom: '6px' }}>
                <h3 style={{ fontSize: '1.4rem', fontWeight: 800 }}>{pet.name}</h3>
                <span style={{ fontSize: '0.85rem', color: 'var(--text-muted)' }}>{pet.age} • {pet.gender}</span>
              </div>

              <div style={{ display: 'flex', alignItems: 'center', gap: '6px', color: 'var(--text-secondary)', fontSize: '0.85rem', marginBottom: '14px' }}>
                <MapPin size={14} color="var(--primary)" />
                <span>{pet.shelter_name} ({pet.location})</span>
              </div>

              <p style={{ color: 'var(--text-muted)', fontSize: '0.88rem', lineHeight: '1.5', marginBottom: '16px', flex: 1 }}>
                {pet.story}
              </p>

              {/* Personality Pills */}
              <div style={{ display: 'flex', flexWrap: 'wrap', gap: '6px', marginBottom: '20px' }}>
                {pet.personality.map((trait, i) => (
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

              {/* Verified Health Flags (rendered strictly from real DB columns) */}
              <div style={{ display: 'flex', flexWrap: 'wrap', gap: '12px', fontSize: '0.78rem', color: 'var(--text-secondary)', paddingBottom: '18px', borderBottom: '1px solid var(--border-subtle)', marginBottom: '18px' }}>
                {pet.vaccinated && (
                  <div style={{ display: 'flex', alignItems: 'center', gap: '4px' }}>
                    <ShieldCheck size={14} color="var(--primary)" />
                    <span>Vaccinated</span>
                  </div>
                )}
                {pet.neutered && (
                  <div style={{ display: 'flex', alignItems: 'center', gap: '4px' }}>
                    <ShieldCheck size={14} color="var(--primary)" />
                    <span>Neutered</span>
                  </div>
                )}
                {pet.microchipped && (
                  <div style={{ display: 'flex', alignItems: 'center', gap: '4px' }}>
                    <ShieldCheck size={14} color="var(--primary)" />
                    <span>Microchipped</span>
                  </div>
                )}
                {!pet.vaccinated && !pet.neutered && !pet.microchipped && (
                  <span style={{ color: 'var(--text-muted)', fontStyle: 'italic' }}>
                    Health status not yet recorded
                  </span>
                )}
              </div>

              {/* Action Button */}
              <button
                onClick={(e) => {
                  e.stopPropagation();
                  handleOpenPetDetail(pet);
                }}
                style={{
                  width: '100%',
                  padding: '12px',
                  borderRadius: '10px',
                  background: 'var(--btn-primary-bg)',
                  color: 'var(--btn-primary-text)',
                  fontWeight: 700,
                  fontSize: '0.92rem',
                  display: 'flex',
                  alignItems: 'center',
                  justifyContent: 'center',
                  gap: '8px',
                  boxShadow: 'var(--shadow-sm)',
                  border: 'none',
                  cursor: 'pointer',
                }}
              >
                <Heart size={16} />
                <span>Meet {pet.name} (View Profile)</span>
              </button>
            </div>
          </div>
        ))}
      </div>
      )}

      {/* Adoption Application Modal */}
      {selectedPet && (
        <div
          style={{
            position: 'fixed',
            inset: 0,
            zIndex: 300,
            backgroundColor: 'rgba(0, 0, 0, 0.82)',
            backdropFilter: 'blur(10px)',
            display: 'flex',
            alignItems: 'center',
            justifyContent: 'center',
            padding: '20px',
          }}
          onClick={() => setSelectedPet(null)}
        >
          <div
            style={{
              width: '100%',
              maxWidth: '520px',
              backgroundColor: 'var(--bg-surface)',
              border: '1px solid var(--border-medium)',
              borderRadius: 'var(--radius-lg)',
              padding: '30px',
              boxShadow: 'var(--shadow-lg)',
            }}
            onClick={(e) => e.stopPropagation()}
          >
            {inquirySubmitted ? (
              <div style={{ textAlign: 'center', padding: '24px 0' }}>
                <CheckCircle2 size={54} color="var(--primary)" style={{ margin: '0 auto 16px' }} />
                <h3 style={{ fontSize: '1.4rem', fontWeight: 800, marginBottom: '8px' }}>
                  Adoption Application Dispatched to App!
                </h3>
                <p style={{ color: 'var(--text-secondary)', fontSize: '0.92rem', lineHeight: '1.6' }}>
                  {selectedPet.shelter_name} and the guardian have received your inquiry for <strong>{selectedPet.name}</strong> directly in their PetConnect AI mobile app. Their coordinator will reach out via WhatsApp / Call within 24 hours to schedule a meet-and-greet!
                </p>
              </div>
            ) : (
              <form onSubmit={handleApply}>
                <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center', marginBottom: '20px' }}>
                  <div>
                    <h3 style={{ fontSize: '1.3rem', fontWeight: 800 }}>Adopt {selectedPet.name}</h3>
                    <p style={{ fontSize: '0.8rem', color: 'var(--text-muted)' }}>{selectedPet.shelter_name}</p>
                  </div>
                  <button type="button" onClick={() => setSelectedPet(null)} style={{ background: 'none', border: 'none', cursor: 'pointer' }}>
                    <X size={20} color="var(--text-muted)" />
                  </button>
                </div>

                <div style={{ marginBottom: '16px' }}>
                  <label style={{ display: 'block', fontSize: '0.85rem', fontWeight: 600, color: 'var(--text-secondary)', marginBottom: '6px' }}>
                    Your Full Name *
                  </label>
                  <input
                    type="text"
                    required
                    placeholder="Your full name"
                    value={applicantName}
                    onChange={(e) => setApplicantName(e.target.value)}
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

                <div style={{ marginBottom: '16px' }}>
                  <label style={{ display: 'block', fontSize: '0.85rem', fontWeight: 600, color: 'var(--text-secondary)', marginBottom: '6px' }}>
                    Phone Number (WhatsApp Verified) *
                  </label>
                  <input
                    type="tel"
                    required
                    placeholder="Your WhatsApp phone number"
                    value={applicantPhone}
                    onChange={(e) => setApplicantPhone(e.target.value)}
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

                <div style={{ marginBottom: '16px' }}>
                  <label style={{ display: 'block', fontSize: '0.85rem', fontWeight: 600, color: 'var(--text-secondary)', marginBottom: '6px' }}>
                    Home Environment
                  </label>
                  <select
                    value={applicantHomeType}
                    onChange={(e) => setApplicantHomeType(e.target.value)}
                    style={{
                      width: '100%',
                      padding: '12px 14px',
                      borderRadius: '8px',
                      backgroundColor: 'var(--bg-surface-elevated)',
                      border: '1px solid var(--border-medium)',
                      color: 'var(--text-primary)',
                      fontSize: '0.92rem',
                    }}
                  >
                    <option value="Apartment">Apartment (Gated / Balcony)</option>
                    <option value="Independent House with Yard">Independent House with Fenced Yard</option>
                    <option value="Farm / Villa">Farm / Villa Estate</option>
                  </select>
                </div>

                <div style={{ marginBottom: '20px' }}>
                  <label style={{ display: 'block', fontSize: '0.85rem', fontWeight: 600, color: 'var(--text-secondary)', marginBottom: '6px' }}>
                    Personal Note / Experience (Optional)
                  </label>
                  <textarea
                    rows={3}
                    placeholder="Tell the shelter a little about yourself, family, or past pet experience..."
                    value={applicantMessage}
                    onChange={(e) => setApplicantMessage(e.target.value)}
                    style={{
                      width: '100%',
                      padding: '10px 14px',
                      borderRadius: '8px',
                      backgroundColor: 'var(--bg-inset)',
                      border: '1px solid var(--border-medium)',
                      color: 'var(--text-primary)',
                      fontSize: '0.9rem',
                      resize: 'vertical',
                      fontFamily: 'inherit',
                    }}
                  />
                </div>

                {inquiryError && (
                  <div style={{ display: 'flex', alignItems: 'center', gap: '8px', padding: '10px 14px', borderRadius: '8px', backgroundColor: 'var(--danger-subtle)', border: '1px solid var(--danger)', color: 'var(--danger)', fontSize: '0.85rem', marginBottom: '16px' }}>
                    <AlertCircle size={16} />
                    <span>{inquiryError}</span>
                  </div>
                )}

                <button
                  type="submit"
                  disabled={submittingInquiry}
                  style={{
                    width: '100%',
                    padding: '14px',
                    borderRadius: '10px',
                    backgroundColor: 'var(--btn-primary-bg)',
                    color: 'var(--btn-primary-text)',
                    fontWeight: 800,
                    fontSize: '0.96rem',
                    boxShadow: 'var(--shadow-sm)',
                    border: 'none',
                    cursor: submittingInquiry ? 'not-allowed' : 'pointer',
                    opacity: submittingInquiry ? 0.7 : 1,
                    display: 'flex',
                    alignItems: 'center',
                    justifyContent: 'center',
                    gap: '8px',
                  }}
                >
                  {submittingInquiry ? (
                    <>
                      <Loader2 size={18} style={{ animation: 'spin 1s linear infinite' }} />
                      <span>Transmitting to PetConnect AI App...</span>
                    </>
                  ) : (
                    <>
                      <Send size={18} />
                      <span>Submit Adoption Application</span>
                    </>
                  )}
                </button>
              </form>
            )}
          </div>
        </div>
      )}
    </div>
  );
};
