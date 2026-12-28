import React from 'react';

interface BrandLogoProps {
  size?: number;
  wordmarkSize?: string;
  showWordmark?: boolean;
}

/**
 * Unified PetConnect brand mark matching the mobile app launcher icon
 * (`assets/icons/app_icon.png`) paired with the Fraunces editorial wordmark.
 */
export const BrandLogo: React.FC<BrandLogoProps> = ({
  size = 32,
  wordmarkSize = '1.25rem',
  showWordmark = true,
}) => {
  const radius = Math.round(size * 0.28);

  return (
    <span
      style={{
        display: 'inline-flex',
        alignItems: 'center',
        gap: '10px',
        userSelect: 'none',
      }}
    >
      <img
        src="/brand-logo.png"
        alt=""
        width={size}
        height={size}
        aria-hidden="true"
        style={{
          width: `${size}px`,
          height: `${size}px`,
          borderRadius: `${radius}px`,
          objectFit: 'cover',
          flexShrink: 0,
          boxShadow: '0 2px 8px rgba(15, 76, 58, 0.22)',
          border: '1px solid rgba(15, 76, 58, 0.14)',
          display: 'block',
        }}
      />
      {showWordmark && (
        <span
          style={{
            fontFamily: 'var(--font-display)',
            fontSize: wordmarkSize,
            fontWeight: 600,
            letterSpacing: '-0.03em',
            color: 'var(--text-primary)',
            lineHeight: 1,
          }}
        >
          PetConnect
        </span>
      )}
    </span>
  );
};
