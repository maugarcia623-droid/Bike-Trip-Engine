import React from 'react';
import { ChevronRight } from '@/components/icons';
import { TOOL_FAQS } from '../../data/toolFaqs';
import type { FreeWebToolId } from '../../utils/toolCatalog';

export interface ToolFaqSectionProps {
  toolId: FreeWebToolId;
  lang: 'en' | 'fr';
  className?: string;
}

export const ToolFaqSection: React.FC<ToolFaqSectionProps> = ({
  toolId,
  lang,
  className = '',
}) => {
  const isFr = lang === 'fr';
  const items = isFr ? TOOL_FAQS[toolId].fr : TOOL_FAQS[toolId].en;

  if (!items || items.length === 0) return null;

  return (
    <section
      aria-label={isFr ? 'Questions fréquentes' : 'Frequently asked questions'}
      className={`rounded-card bg-card dark:bg-pod p-4 sm:p-5 ring-1 ring-inset ring-black/8 dark:ring-white/10 shadow-xs space-y-2.5 ${className}`}
    >
      <h2 className="text-sm sm:text-base font-extrabold font-rounded text-ink tracking-tight px-1">
        {isFr ? 'Questions fréquentes' : 'Quick answers'}
      </h2>

      <div className="divide-y divide-ink/8 dark:divide-white/10">
        {items.map((item) => (
          <details key={item.q} className="group py-2.5 first:pt-1 last:pb-0.5">
            <summary className="list-none flex items-center justify-between gap-3 cursor-pointer select-none px-1 py-0.5 text-xs sm:text-sm font-bold font-rounded text-ink hover:text-ink/80 transition-colors [&::-webkit-details-marker]:hidden">
              <span>{item.q}</span>
              <ChevronRight className="w-4 h-4 shrink-0 text-ink-muted transition-transform duration-200 group-open:rotate-90" />
            </summary>
            <p className="mt-2 px-1 text-xs sm:text-sm font-body text-ink-muted leading-relaxed">
              {item.a}
            </p>
          </details>
        ))}
      </div>
    </section>
  );
};
