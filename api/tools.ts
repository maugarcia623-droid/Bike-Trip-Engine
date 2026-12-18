import { TOOL_FAQS, type ToolFaqItem } from '../src/data/toolFaqs.js';
import {
  TOOL_CATALOG,
  TOOL_HUB_META,
  findToolEntryById,
  type FreeWebToolId,
} from '../src/utils/toolCatalog.js';

const CANONICAL_ORIGIN = 'https://ridecadence.cc';

const BOT_UA_REGEX =
  /facebookexternalhit|facebot|twitterbot|whatsapp|slackbot|discordbot|telegrambot|linkedinbot|applebot|skypeuripreview|embedly|pinterest|vkshare|redditbot|signal|line-poker|googlebot|bingbot|duckduckbot|kakaotalk|viber|mattermost|imessage|linkpresentation|oai-searchbot|chatgpt-user|gptbot|perplexitybot|claudebot|claude-searchbot|anthropic-ai/i;

interface BilingualSeoRecord {
  id: FreeWebToolId;
  enPath: string;
  frPath: string;
  enTitle: string;
  frTitle: string;
  enDescription: string;
  frDescription: string;
  enFaqs: ToolFaqItem[];
  frFaqs: ToolFaqItem[];
}

function escapeHtml(value: string): string {
  return value
    .replace(/&/g, '&amp;')
    .replace(/</g, '&lt;')
    .replace(/>/g, '&gt;')
    .replace(/"/g, '&quot;')
    .replace(/'/g, '&#39;');
}

function resolveOrigin(request: Request, url: URL): string {
  const forwardedProto = request.headers.get('x-forwarded-proto')?.split(',')[0]?.trim();
  const forwardedHost = request.headers.get('x-forwarded-host')?.split(',')[0]?.trim();
  const host = forwardedHost || request.headers.get('host') || url.host;
  const proto = forwardedProto || url.protocol.replace(/:$/, '') || 'https';
  return `${proto}://${host}`;
}

function resolveLocaleAndTool(url: URL): { lang: 'en' | 'fr'; record: BilingualSeoRecord } {
  const pathname = (url.pathname || '/').replace(/\/+$/, '') || '/';
  const queryLang = (url.searchParams.get('lang') || '').trim().toLowerCase();
  const isFr = queryLang === 'fr' || /^\/fr(\/|$)/i.test(pathname);
  const lang: 'en' | 'fr' = isFr ? 'fr' : 'en';

  const rawSlug =
    (url.searchParams.get('slug') || '').trim().toLowerCase() ||
    (pathname.match(/^\/(?:tools|fr\/outils)\/([a-z0-9-]+)$/i)?.[1] || '').toLowerCase();

  const entry = rawSlug ? findToolEntryById(rawSlug) : null;
  if (!entry) {
    return {
      lang,
      record: {
        id: 'hub',
        enPath: '/tools',
        frPath: '/fr/outils',
        enTitle: TOOL_HUB_META.seoTitleEn,
        frTitle: TOOL_HUB_META.seoTitleFr,
        enDescription: TOOL_HUB_META.seoDescriptionEn,
        frDescription: TOOL_HUB_META.seoDescriptionFr,
        enFaqs: TOOL_FAQS.hub.en,
        frFaqs: TOOL_FAQS.hub.fr,
      },
    };
  }

  return {
    lang,
    record: {
      id: entry.id,
      enPath: `/tools/${entry.slug}`,
      frPath: `/fr/outils/${entry.frSlug}`,
      enTitle: entry.seoTitleEn,
      frTitle: entry.seoTitleFr,
      enDescription: entry.seoDescriptionEn,
      frDescription: entry.seoDescriptionFr,
      enFaqs: TOOL_FAQS[entry.id].en,
      frFaqs: TOOL_FAQS[entry.id].fr,
    },
  };
}

function buildToolJsonLd(meta: {
  lang: 'en' | 'fr';
  title: string;
  description: string;
  canonicalUrl: string;
  imageUrl: string;
  faqs: ToolFaqItem[];
}): string {
  const webApp = {
    '@type': 'WebApplication',
    name: meta.title,
    url: meta.canonicalUrl,
    image: meta.imageUrl,
    description: meta.description,
    applicationCategory: 'SportsApplication',
    operatingSystem: 'Any',
    inLanguage: meta.lang,
    isAccessibleForFree: true,
    offers: {
      '@type': 'Offer',
      price: '0',
      priceCurrency: 'USD',
    },
    isPartOf: {
      '@type': 'WebSite',
      name: 'Cadence',
      url: `${CANONICAL_ORIGIN}/`,
    },
  };

  const faqPage = {
    '@type': 'FAQPage',
    mainEntity: meta.faqs.map((item) => ({
      '@type': 'Question',
      name: item.q,
      acceptedAnswer: {
        '@type': 'Answer',
        text: item.a,
      },
    })),
  };

  const graph = {
    '@context': 'https://schema.org',
    '@graph': meta.faqs.length > 0 ? [webApp, faqPage] : [webApp],
  };

  return JSON.stringify(graph).replace(/</g, '\\u003c');
}

function buildHreflangTags(enUrl: string, frUrl: string): string {
  const enEsc = escapeHtml(enUrl);
  const frEsc = escapeHtml(frUrl);
  return [
    `<link rel="alternate" hreflang="en" href="${enEsc}" />`,
    `<link rel="alternate" hreflang="fr" href="${frEsc}" />`,
    `<link rel="alternate" hreflang="x-default" href="${enEsc}" />`,
  ].join('\n    ');
}

function injectMetaIntoSpaHtml(
  html: string,
  meta: {
    lang: 'en' | 'fr';
    title: string;
    description: string;
    canonicalUrl: string;
    enUrl: string;
    frUrl: string;
    imageUrl: string;
    faqs: ToolFaqItem[];
  }
): string {
  const t = escapeHtml(meta.title);
  const d = escapeHtml(meta.description);
  const u = escapeHtml(meta.canonicalUrl);
  const img = escapeHtml(meta.imageUrl);
  const jsonLdScript = `<script type="application/ld+json" id="cadence-ld-json">${buildToolJsonLd(meta)}</script>`;
  const hreflangTags = buildHreflangTags(meta.enUrl, meta.frUrl);

  let out = html
    .replace(/<html\s+lang="[^"]*"/i, `<html lang="${meta.lang}"`)
    .replace(/<title>[\s\S]*?<\/title>/i, `<title>${t}</title>`)
    .replace(/<meta\s+name="description"\s+content="[^"]*"\s*\/?>/i, `<meta name="description" content="${d}" />`)
    .replace(/<meta\s+property="og:title"\s+content="[^"]*"\s*\/?>/i, `<meta property="og:title" content="${t}" />`)
    .replace(/<meta\s+property="og:description"\s+content="[^"]*"\s*\/?>/i, `<meta property="og:description" content="${d}" />`)
    .replace(/<meta\s+property="og:image"\s+content="[^"]*"\s*\/?>/i, `<meta property="og:image" content="${img}" />`)
    .replace(/<meta\s+name="twitter:title"\s+content="[^"]*"\s*\/?>/i, `<meta name="twitter:title" content="${t}" />`)
    .replace(/<meta\s+name="twitter:description"\s+content="[^"]*"\s*\/?>/i, `<meta name="twitter:description" content="${d}" />`)
    .replace(/<meta\s+name="twitter:image"\s+content="[^"]*"\s*\/?>/i, `<meta name="twitter:image" content="${img}" />`);

  if (/<link\s+rel="canonical"[^>]*\/?>/i.test(out)) {
    out = out.replace(/<link\s+rel="canonical"[^>]*\/?>/i, `<link rel="canonical" href="${u}" />\n    ${hreflangTags}`);
  } else {
    out = out.replace('</head>', `    <link rel="canonical" href="${u}" />\n    ${hreflangTags}\n  </head>`);
  }

  if (/<meta\s+property="og:url"[^>]*\/?>/i.test(out)) {
    out = out.replace(/<meta\s+property="og:url"[^>]*\/?>/i, `<meta property="og:url" content="${u}" />`);
  } else {
    out = out.replace('</head>', `    <meta property="og:url" content="${u}" />\n  </head>`);
  }

  if (/<script\s+type="application\/ld\+json"[^>]*>[\s\S]*?<\/script>/i.test(out)) {
    out = out.replace(/<script\s+type="application\/ld\+json"[^>]*>[\s\S]*?<\/script>/i, jsonLdScript);
  } else {
    out = out.replace('</head>', `    ${jsonLdScript}\n  </head>`);
  }

  return out;
}

function buildBotHtml(meta: {
  lang: 'en' | 'fr';
  title: string;
  description: string;
  canonicalUrl: string;
  enUrl: string;
  frUrl: string;
  imageUrl: string;
  faqs: ToolFaqItem[];
}): string {
  const isFr = meta.lang === 'fr';
  const t = escapeHtml(meta.title);
  const d = escapeHtml(meta.description);
  const u = escapeHtml(meta.canonicalUrl);
  const img = escapeHtml(meta.imageUrl);
  const jsonLd = buildToolJsonLd(meta);
  const hreflangTags = buildHreflangTags(meta.enUrl, meta.frUrl);

  const faqHtml =
    meta.faqs.length > 0
      ? `\n      <section>\n        <h2>${isFr ? 'Questions fréquentes' : 'Frequently asked questions'}</h2>\n        <dl>\n${meta.faqs
          .map(
            (item) =>
              `          <dt>${escapeHtml(item.q)}</dt>\n          <dd>${escapeHtml(item.a)}</dd>`
          )
          .join('\n')}\n        </dl>\n      </section>`
      : '';

  const toolLinksHtml = TOOL_CATALOG.map((entry) => {
    const href = isFr ? `${CANONICAL_ORIGIN}/fr/outils/${entry.frSlug}` : `${CANONICAL_ORIGIN}/tools/${entry.slug}`;
    const label = isFr ? entry.titleFr : entry.titleEn;
    return `<a href="${escapeHtml(href)}">${escapeHtml(label)}</a>`;
  }).join(' · ');

  return `<!doctype html>
<html lang="${meta.lang}">
  <head>
    <meta charset="UTF-8" />
    <meta name="viewport" content="width=device-width, initial-scale=1.0" />
    <title>${t}</title>
    <meta name="description" content="${d}" />
    <link rel="canonical" href="${u}" />
    ${hreflangTags}
    <meta property="og:type" content="website" />
    <meta property="og:site_name" content="Cadence" />
    <meta property="og:url" content="${u}" />
    <meta property="og:title" content="${t}" />
    <meta property="og:description" content="${d}" />
    <meta property="og:image" content="${img}" />
    <meta name="twitter:card" content="summary_large_image" />
    <meta name="twitter:title" content="${t}" />
    <meta name="twitter:description" content="${d}" />
    <meta name="twitter:image" content="${img}" />
    <script type="application/ld+json">${jsonLd}</script>
  </head>
  <body>
    <main>
      <h1>${t}</h1>
      <p>${d}</p>${faqHtml}
      <p><a href="${u}">${isFr ? 'Ouvrir dans Cadence' : 'Open in Cadence'}</a> · <a href="${CANONICAL_ORIGIN}${isFr ? '/fr/outils' : '/tools'}">${isFr ? 'Tous les outils vélo gratuits' : 'All free Cadence cycling tools'}</a></p>
      <nav>${toolLinksHtml}</nav>
    </main>
  </body>
</html>`;
}

export async function GET(request: Request): Promise<Response> {
  const url = new URL(request.url);
  const origin = resolveOrigin(request, url);
  const { lang, record } = resolveLocaleAndTool(url);
  const isFr = lang === 'fr';

  const enUrl = `${CANONICAL_ORIGIN}${record.enPath}`;
  const frUrl = `${CANONICAL_ORIGIN}${record.frPath}`;

  const meta = {
    lang,
    title: isFr ? record.frTitle : record.enTitle,
    description: isFr ? record.frDescription : record.enDescription,
    canonicalUrl: isFr ? frUrl : enUrl,
    enUrl,
    frUrl,
    imageUrl: `${CANONICAL_ORIGIN}/images/ride-plan-light.jpg`,
    faqs: isFr ? record.frFaqs : record.enFaqs,
  };

  const userAgent = request.headers.get('user-agent') || '';
  if (BOT_UA_REGEX.test(userAgent)) {
    return new Response(buildBotHtml(meta), {
      status: 200,
      headers: {
        'Content-Type': 'text/html; charset=utf-8',
        'Cache-Control': 'public, s-maxage=3600, stale-while-revalidate=86400',
      },
    });
  }

  try {
    const shellRes = await fetch(`${origin}/index.html`, {
      headers: { Accept: 'text/html' },
      signal: AbortSignal.timeout(2000),
    });

    if (shellRes.ok) {
      const shellHtml = await shellRes.text();
      if (shellHtml.includes('</head>')) {
        return new Response(injectMetaIntoSpaHtml(shellHtml, meta), {
          status: 200,
          headers: {
            'Content-Type': 'text/html; charset=utf-8',
            'Cache-Control': 'public, max-age=0, s-maxage=600, stale-while-revalidate=86400',
          },
        });
      }
    }
  } catch (err) {
    console.error('Failed to fetch SPA shell for /tools route:', err);
  }

  const fallbackPath = isFr ? record.frPath : record.enPath;
  return Response.redirect(`${origin}/?tool=${encodeURIComponent(record.id === 'hub' ? 'fuel-plan' : record.id)}&from=${encodeURIComponent(fallbackPath)}`, 302);
}
