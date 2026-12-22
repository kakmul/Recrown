const DOTS = 46;
const GOLDEN_ANGLE = 2.39996322972865;

/** The Recrown mark, drawn the way the app draws it: the dots of a hair whorl at the crown. */
export function Mark({ size = 28, className }: { size?: number; className?: string }) {
  const dots = [];
  for (let i = 2; i < DOTS; i += 1) {
    const share = (i + 0.5) / DOTS;
    const distance = Math.sqrt(share) * 43;
    const angle = i * GOLDEN_ANGLE;
    dots.push(
      <circle
        key={i}
        cx={(50 + Math.cos(angle) * distance).toFixed(2)}
        cy={(50 + Math.sin(angle) * distance).toFixed(2)}
        r={((7 + 13 * share) / 4).toFixed(2)}
      />,
    );
  }
  return (
    <svg width={size} height={size} viewBox="0 0 100 100" fill="currentColor" aria-hidden="true" className={className}>
      {dots}
    </svg>
  );
}
