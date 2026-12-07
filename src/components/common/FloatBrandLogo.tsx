import { useId } from 'react';

interface FloatBrandLogoProps {
  className?: string;
  glow?: boolean;
}

export function FloatBrandLogo({ className = 'w-10 h-10', glow = false }: FloatBrandLogoProps) {
  const uid = useId().replace(/:/g, '');
  const gradId1 = `floatGoldTop_${uid}`;
  const gradId2 = `floatGoldInner_${uid}`;
  const gradId3 = `floatGoldEdge_${uid}`;

  return (
    <svg
      viewBox="0 0 200 260"
      fill="none"
      xmlns="http://www.w3.org/2000/svg"
      className={className}
      style={
        glow
          ? { filter: 'drop-shadow(0 0 26px rgba(245, 212, 166, 0.35))' }
          : undefined
      }
      aria-label="FLOAT Logo"
    >
      <defs>
        <linearGradient id={gradId1} x1="40" y1="20" x2="175" y2="115" gradientUnits="userSpaceOnUse">
          <stop offset="0%" stopColor="#D7B184" />
          <stop offset="45%" stopColor="#F6DFC2" />
          <stop offset="85%" stopColor="#FFF7EC" />
          <stop offset="100%" stopColor="#E7C69C" />
        </linearGradient>
        <linearGradient id={gradId2} x1="65" y1="80" x2="160" y2="145" gradientUnits="userSpaceOnUse">
          <stop offset="0%" stopColor="#BE9364" />
          <stop offset="50%" stopColor="#E6C59C" />
          <stop offset="100%" stopColor="#FFF4E4" />
        </linearGradient>
        <linearGradient id={gradId3} x1="55" y1="65" x2="115" y2="245" gradientUnits="userSpaceOnUse">
          <stop offset="0%" stopColor="#FFF8EE" />
          <stop offset="45%" stopColor="#E8C69C" />
          <stop offset="80%" stopColor="#F7E1C4" />
          <stop offset="100%" stopColor="#C89B6B" />
        </linearGradient>
      </defs>

      {/* Inner lower crossbar ribbon of the F */}
      <path
        d="M84 148 C74 128, 78 104, 102 92 C122 82, 146 82, 166 85 C144 90, 120 97, 105 112 C94 123, 92 138, 98 156 Z"
        fill={`url(#${gradId2})`}
      />

      {/* Upper sweeping crest ribbon of the F */}
      <path
        d="M72 132 C54 104, 62 72, 92 56 C120 41, 156 44, 174 22 C173 48, 152 65, 118 74 C88 82, 74 102, 78 136 Z"
        fill={`url(#${gradId1})`}
      />

      {/* Continuous S-curve stem ribbon from left curve down to tapered tip */}
      <path
        d="M72 68 C52 86, 52 118, 74 144 C98 172, 112 204, 72 246 C102 212, 92 182, 68 152 C44 122, 46 86, 72 68 Z"
        fill={`url(#${gradId3})`}
      />
    </svg>
  );
}
