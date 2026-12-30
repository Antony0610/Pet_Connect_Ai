import React, { useEffect, useState } from 'react';
import { X, Send, Loader2, CheckCircle2, AlertCircle } from 'lucide-react';
import { AdoptionProfile } from '../types';
import { Modal } from './Modal';
import { AppDownloadBanner } from './AppDownloadBanner';

interface AdoptionApplicationModalProps {
  pet: AdoptionProfile | null;
  applicantName: string;
  applicantPhone: string;
  applicantHomeType: string;
  applicantMessage: string;
  submitting: boolean;
  submitted: boolean;
  trackingCode?: string | null;
  error: string | null;
  onNameChange: (val: string) => void;
  onPhoneChange: (val: string) => void;
  onHomeTypeChange: (val: string) => void;
  onMessageChange: (val: string) => void;
  onSubmit: (e: React.FormEvent) => void;
  onClose: () => void;
}

export const AdoptionApplicationModal: React.FC<AdoptionApplicationModalProps> = ({
  pet,
  applicantName,
  applicantPhone,
  applicantHomeType,
  applicantMessage,
  submitting,
  submitted,
  trackingCode,
  error,
  onNameChange,
  onPhoneChange,
  onHomeTypeChange,
  onMessageChange,
  onSubmit,
  onClose,
}) => {
  const [phoneError, setPhoneError] = useState<string | null>(null);

  useEffect(() => {
    setPhoneError(null);
  }, [pet]);

  const handleFormSubmit = (e: React.FormEvent) => {
    const digits = applicantPhone.replace(/[^0-9]/g, '');
    if (digits.length < 7 || digits.length > 15) {
      e.preventDefault();
      setPhoneError('Please enter a valid phone number (7–15 digits).');
      return;
    }
    setPhoneError(null);
    onSubmit(e);
  };

  return (
    <Modal
      isOpen={Boolean(pet)}
      onClose={onClose}
      labelledBy="adopt-modal-title"
      maxWidth="520px"
      closeDisabled={submitting}
    >
      <div style={{ padding: '26px 24px' }}>
        {pet && submitted ? (
          <div style={{ textAlign: 'center', padding: '12px 0' }} role="status" aria-live="polite">
            <CheckCircle2
              size={50}
              color="var(--primary)"
              style={{ margin: '0 auto 14px' }}
              aria-hidden="true"
            />
            <h3
              id="adopt-modal-title"
              style={{ fontSize: '1.35rem', fontWeight: 600, marginBottom: '8px' }}
            >
              Application Sent
            </h3>
            <p
              style={{
                color: 'var(--text-secondary)',
                fontSize: '0.92rem',
                lineHeight: 1.6,
                marginBottom: '12px',
              }}
            >
              Your inquiry for <strong>{pet.name}</strong> has been saved for{' '}
              {pet.shelter_name} to review inside PetConnect AI.
            </p>
            {trackingCode && (
              <div
                style={{
                  margin: '14px 0',
                  padding: '12px 16px',
                  borderRadius: '12px',
                  backgroundColor: 'var(--primary-subtle)',
                  border: '1px dashed var(--primary)',
                }}
              >
                <div
                  style={{
                    fontSize: '0.72rem',
                    fontFamily: 'var(--font-mono)',
                    letterSpacing: '0.08em',
                    textTransform: 'uppercase',
                    color: 'var(--primary)',
                    fontWeight: 700,
                    marginBottom: '4px',
                  }}
                >
                  Application Tracking Code
                </div>
                <div
                  style={{
                    fontFamily: 'var(--font-mono)',
                    fontSize: '1.3rem',
                    fontWeight: 800,
                    letterSpacing: '0.12em',
                    color: 'var(--text-primary)',
                  }}
                >
                  {trackingCode}
                </div>
                <div style={{ fontSize: '0.76rem', color: 'var(--text-muted)', marginTop: '4px' }}>
                  Save this code to check your application status anytime on this page.
                </div>
              </div>
            )}
            <AppDownloadBanner
              compact
              title="Track replies inside the app"
              description="Get notified when the guardian responds or schedules a meet-and-greet."
            />
          </div>
        ) : pet ? (
          <form onSubmit={handleFormSubmit} noValidate={false}>
            <div
              style={{
                display: 'flex',
                justifyContent: 'space-between',
                alignItems: 'flex-start',
                gap: '12px',
                marginBottom: '20px',
              }}
            >
              <div>
                <h3 id="adopt-modal-title" style={{ fontSize: '1.3rem', fontWeight: 600 }}>
                  Adopt {pet.name}
                </h3>
                <p style={{ fontSize: '0.82rem', color: 'var(--text-muted)', marginTop: '2px' }}>
                  {pet.shelter_name}
                </p>
              </div>
              <button
                type="button"
                aria-label="Close application form"
                disabled={submitting}
                onClick={onClose}
                className="icon-btn-circle"
                style={{ width: '38px', height: '38px', border: 'none', flexShrink: 0 }}
              >
                <X size={18} />
              </button>
            </div>

            <div style={{ marginBottom: '14px' }}>
              <label
                htmlFor="adopt-applicant-name"
                style={{
                  display: 'block',
                  fontSize: '0.84rem',
                  fontWeight: 600,
                  color: 'var(--text-secondary)',
                  marginBottom: '6px',
                }}
              >
                Full Name *
              </label>
              <input
                id="adopt-applicant-name"
                type="text"
                required
                autoComplete="name"
                placeholder="Your full name"
                value={applicantName}
                onChange={(e) => onNameChange(e.target.value)}
                className="field-input"
              />
            </div>

            <div style={{ marginBottom: '14px' }}>
              <label
                htmlFor="adopt-applicant-phone"
                style={{
                  display: 'block',
                  fontSize: '0.84rem',
                  fontWeight: 600,
                  color: 'var(--text-secondary)',
                  marginBottom: '6px',
                }}
              >
                Phone Number (Call / WhatsApp) *
              </label>
              <input
                id="adopt-applicant-phone"
                type="tel"
                required
                autoComplete="tel"
                placeholder="+91 98765 43210"
                value={applicantPhone}
                onChange={(e) => {
                  onPhoneChange(e.target.value);
                  if (phoneError) setPhoneError(null);
                }}
                aria-invalid={Boolean(phoneError)}
                className="field-input"
              />
              {phoneError && (
                <p
                  role="alert"
                  style={{
                    color: 'var(--danger)',
                    fontSize: '0.78rem',
                    fontWeight: 600,
                    marginTop: '5px',
                  }}
                >
                  {phoneError}
                </p>
              )}
            </div>

            <div style={{ marginBottom: '14px' }}>
              <label
                htmlFor="adopt-home-type"
                style={{
                  display: 'block',
                  fontSize: '0.84rem',
                  fontWeight: 600,
                  color: 'var(--text-secondary)',
                  marginBottom: '6px',
                }}
              >
                Home Environment
              </label>
              <select
                id="adopt-home-type"
                value={applicantHomeType}
                onChange={(e) => onHomeTypeChange(e.target.value)}
                className="field-input"
                style={{ backgroundColor: 'var(--bg-surface-elevated)' }}
              >
                <option value="Apartment">Apartment (Gated / Balcony)</option>
                <option value="Independent House with Yard">
                  Independent House with Fenced Yard
                </option>
                <option value="Farm / Villa">Farm / Villa Estate</option>
              </select>
            </div>

            <div style={{ marginBottom: '18px' }}>
              <label
                htmlFor="adopt-note"
                style={{
                  display: 'block',
                  fontSize: '0.84rem',
                  fontWeight: 600,
                  color: 'var(--text-secondary)',
                  marginBottom: '6px',
                }}
              >
                Personal Note / Experience (Optional)
              </label>
              <textarea
                id="adopt-note"
                rows={3}
                placeholder="Tell the guardian about your household or past pet experience..."
                value={applicantMessage}
                onChange={(e) => onMessageChange(e.target.value)}
                className="field-input"
                style={{ resize: 'vertical' }}
              />
            </div>

            {error && (
              <div
                role="alert"
                style={{
                  display: 'flex',
                  alignItems: 'center',
                  gap: '8px',
                  padding: '10px 14px',
                  borderRadius: '8px',
                  backgroundColor: 'var(--danger-subtle)',
                  border: '1px solid var(--danger)',
                  color: 'var(--danger)',
                  fontSize: '0.84rem',
                  marginBottom: '14px',
                }}
              >
                <AlertCircle size={16} style={{ flexShrink: 0 }} />
                <span>{error}</span>
              </div>
            )}

            <button
              type="submit"
              disabled={submitting}
              className="btn-primary"
              style={{ width: '100%', padding: '13px' }}
            >
              {submitting ? (
                <>
                  <Loader2 size={17} style={{ animation: 'spin 1s linear infinite' }} />
                  <span>Sending Application...</span>
                </>
              ) : (
                <>
                  <Send size={16} />
                  <span>Submit Adoption Application</span>
                </>
              )}
            </button>
          </form>
        ) : null}
      </div>
    </Modal>
  );
};
