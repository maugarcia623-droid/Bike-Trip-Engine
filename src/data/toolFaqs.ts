import type { FreeWebToolId } from '../utils/toolCatalog';

export interface ToolFaqItem {
  q: string;
  a: string;
}

export interface BilingualToolFaqs {
  en: ToolFaqItem[];
  fr: ToolFaqItem[];
}

export const TOOL_FAQS: Record<FreeWebToolId, BilingualToolFaqs> = {
  hub: {
    en: [
      {
        q: 'Do I need an account to use Cadence’s cycling calculators?',
        a: 'No. Every tool on /tools runs directly in your browser with zero login, zero paywall, and no saved personal data required.',
      },
      {
        q: 'Can I drop a GPX, TCX, or FIT file into these tools?',
        a: 'Yes. Loop Wind-Flipper, Water & Bakery Radar, Stem Sticker, and Tyre Pressure all accept local GPX, TCX, and FIT files or route URLs.',
      },
      {
        q: 'Can I open my tool calculation as a full ride plan?',
        a: 'Yes. Any route or setup you test in the free tools can be opened straight into the full Cadence Ride Plan cockpit or pushed to Garmin and Wahoo.',
      },
    ],
    fr: [
      {
        q: 'Faut-il créer un compte pour utiliser les outils vélo Cadence ?',
        a: 'Non. Chaque outil sur /fr/outils tourne directement dans ton navigateur, sans inscription, sans pub et sans compte obligatoire.',
      },
      {
        q: 'Puis-je importer un fichier GPX, TCX ou FIT dans ces outils ?',
        a: 'Oui. Le sens de boucle selon le vent, le radar eau & boulangeries, le sticker de cadre et la pression de pneus acceptent tes fichiers GPX, TCX et FIT.',
      },
      {
        q: 'Puis-je transformer mon calcul en plan de sortie complet ?',
        a: 'Oui. En un clic, tu peux ouvrir ton itinéraire dans le cockpit complet Cadence pour obtenir la météo heure par heure, la checklist et l’envoi vers Garmin ou Wahoo.',
      },
    ],
  },
  'fuel-plan': {
    en: [
      {
        q: 'How many carbs per hour does the cycling fuel calculator recommend?',
        a: 'It scales between roughly 30 g/h on easy spins and 60–90 g/h on longer or harder rides, matching your ride intensity and stomach tolerance.',
      },
      {
        q: 'Can I plan real food instead of energy gels?',
        a: 'Yes. You can pick real-food options (dates, bananas, oat bars, rice cakes, or bakery stops) and copy a clean grocery list for your ride.',
      },
      {
        q: 'Does it adjust bottles for hot weather?',
        a: 'Yes. Warmer temperatures and higher effort raise your hourly fluid target so you know how many bottles and water refills to plan.',
      },
    ],
    fr: [
      {
        q: 'Combien de glucides par heure faut-il viser à vélo ?',
        a: 'L’outil ajuste automatiquement entre ~30 g/h sur sortie tranquille et 60 à 90 g/h sur sortie longue ou intense, selon ton niveau et ton confort digestif.',
      },
      {
        q: 'Puis-je prévoir du ravitaillement avec de vrais aliments plutôt que des gels ?',
        a: 'Oui. Tu peux choisir des aliments simples (dattes, bananes, barres d’avoine, pâtes de fruits, options végan ou sans gluten) et copier ta liste de courses.',
      },
      {
        q: 'Le calcul tient-il compte de la chaleur pour les bidons ?',
        a: 'Oui. Plus il fait chaud et plus l’allure est soutenue, plus la cible hydrique augmente pour t’indiquer le nombre exact de bidons et de recharges d’eau.',
      },
    ],
  },
  'flip-my-loop': {
    en: [
      {
        q: 'Why does riding a cycling loop clockwise vs. counter-clockwise matter?',
        a: 'Because wind rarely stays neutral—riding into a headwind early when your legs are fresh and riding home with a tailwind saves both watts and minutes.',
      },
      {
        q: 'What is the "Invisible Hill" wind metric?',
        a: 'It translates aerodynamic headwind drag into an equivalent road gradient and ghost climbing meters so you can feel how hard the wind will push back.',
      },
      {
        q: 'What if I don’t have a GPX file handy?',
        a: 'You can switch to live city wind mode to check today’s wind speed, equivalent hill grade, and the best direction to roll out from town.',
      },
    ],
    fr: [
      {
        q: 'Pourquoi le sens horaire ou anti-horaire change-t-il tout sur une boucle ?',
        a: 'Parce que prendre le vent de face à l’aller quand tu es frais et profiter du vent de dos au retour économise de précieux watts et de longues minutes en fin de sortie.',
      },
      {
        q: 'Qu’est-ce que la « côte invisible » calculée par Cadence ?',
        a: 'Elle traduit la résistance du vent de face en pourcentage de pente équivalent et en mètres de dénivelé fantôme pour comprendre l’effort réel.',
      },
      {
        q: 'Et si je n’ai pas de fichier GPX sous la main ?',
        a: 'Tu peux passer en mode vent en direct sur ta ville pour voir la pente invisible du jour et la meilleure direction pour partir.',
      },
    ],
  },
  'water-bakery': {
    en: [
      {
        q: 'How does the GPX water and bakery scanner know if a bakery is open?',
        a: 'It estimates your arrival time (ETA) at each kilometer along your GPX based on your pace and checks OpenStreetMap opening hours at that exact hour.',
      },
      {
        q: 'Why does Cadence highlight cemetery water taps?',
        a: 'Across France and much of Europe, municipal cemeteries almost always have a free, reliable potable water tap near the main gate—a lifesaver on rural loops.',
      },
      {
        q: 'What is a "water desert" warning?',
        a: 'If a stretch between two reliable water points exceeds your bottle autonomy on a warm day, Cadence flags the dry gap so you can top up beforehand.',
      },
    ],
    fr: [
      {
        q: 'Comment le scanner sait-il si une boulangerie sera ouverte à mon passage ?',
        a: 'Il calcule ton heure d’arrivée estimée à chaque kilomètre du GPX selon ton allure, puis vérifie les horaires d’ouverture à cet horaire précis.',
      },
      {
        q: 'Pourquoi Cadence affiche-t-il les points d’eau des cimetières ?',
        a: 'En France et en Europe, les cimetières communaux disposent quasi systématiquement d’un robinet d’eau gratuit près de l’entrée, précieux sur les longues boucles rurales.',
      },
      {
        q: 'Que signifie une alerte « zone sèche » ?',
        a: 'Lorsque la distance entre deux points d’eau dépasse l’autonomie de tes bidons, Cadence te prévient pour éviter la panne sèche en plein cagnard.',
      },
    ],
  },
  'stem-sticker': {
    en: [
      {
        q: 'How do I print the top-tube stem sticker at true 1:1 scale?',
        a: 'Print the page at 100% scale (no "Fit to page"), verify the built-in 5 cm ruler with a real ruler, cut along the dashed crop marks, and seal it with clear packing tape.',
      },
      {
        q: 'What sizes are available for road and gravel bikes?',
        a: 'You can switch between a narrow 36 mm Road stem preset and a wider 46 mm Gravel / Bikepacking top-tube preset, with 1 or 2 copies per sheet.',
      },
      {
        q: 'Can I include my own custom km cues, climbs, and bakeries?',
        a: 'Yes. Every climb split, open bakery, water tap, fuel cue, and custom note can be toggled or edited before printing.',
      },
    ],
    fr: [
      {
        q: 'Comment imprimer le sticker de potence à l’échelle réelle 1:1 ?',
        a: 'Imprime à 100 % (sans ajustement à la page), vérifie la règle de 5 cm imprimée, découpe sur les repères puis protège la bande avec du scotch transparent.',
      },
      {
        q: 'Quelles largeurs sont proposées pour route et gravel ?',
        a: 'Tu peux choisir entre le format Route (36 mm) et le format Gravel / Bikepacking (46 mm), en 1 ou 2 exemplaires sur la même page A4.',
      },
      {
        q: 'Puis-je personnaliser les cols, boulangeries et notes kilométriques ?',
        a: 'Oui. Tu peux activer ou éditer chaque col, point d’eau, boulangerie, rappel de ravito et note personnalisée avant d’imprimer.',
      },
    ],
  },
  'tyre-pressure': {
    en: [
      {
        q: 'What is the 15% tyre drop method?',
        a: 'It targets roughly 15% vertical tyre deflection under your actual front/rear weight distribution (rider + bike + luggage) for the best blend of speed and grip.',
      },
      {
        q: 'Why does the calculator cap hookless rims at 5.0 bar (72.5 PSI)?',
        a: 'Per ETRTO hookless safety standards, exceeding 5.0 bar (72.5 PSI) increases tyre blow-off risk on hookless rims, so Cadence enforces that ceiling automatically.',
      },
      {
        q: 'Can it read road vs. gravel surfaces from my GPX?',
        a: 'Yes. Drop a GPX file to detect your route’s tarmac vs. gravel mix and dial in pressure for the roughest sectors.',
      },
    ],
    fr: [
      {
        q: 'Qu’est-ce que la méthode des 15 % d’écrasement ?',
        a: 'Elle cale la pression avant et arrière sur ton poids total réel (cycliste + vélo + sacoches) pour optimiser rendement, confort et adhérence sans pincement.',
      },
      {
        q: 'Pourquoi la pression hookless est-elle plafonnée à 5,0 bar ?',
        a: 'Selon la norme ETRTO pour jantes sans crochet (hookless), dépasser 5,0 bar augmente le risque de déjantage. Cadence applique cette limite de sécurité automatiquement.',
      },
      {
        q: 'L’outil peut-il analyser la surface de mon fichier GPX ?',
        a: 'Oui. Dépose un GPX pour détecter automatiquement la proportion de bitume et de chemins gravel et ajuster la pression recommandée.',
      },
    ],
  },
  'what-to-wear': {
    en: [
      {
        q: 'Why does cycling wind chill feel colder than the weather forecast?',
        a: 'Even on a calm day, riding at 25–30 km/h creates your own headwind. Cadence factors riding speed, wind gusts, and rain risk into its layer picks.',
      },
      {
        q: 'How are the bike light lumen recommendations calculated?',
        a: 'Using solar altitude for your ride window, Cadence flags twilight (500–700 lm) or full-darkness riding (800–1,000 lm + reflective gear).',
      },
      {
        q: 'Does it adapt if it starts cold and warms up later?',
        a: 'Yes. It highlights removable layers like arm warmers and packable wind vests so you stay comfortable from rollout to finish.',
      },
    ],
    fr: [
      {
        q: 'Pourquoi a-t-on plus froid à vélo que la température annoncée ?',
        a: 'À 25–30 km/h, ta propre vitesse crée un refroidissement éolien permanent. Cadence intègre ta vitesse, le vent et la pluie pour recommander les bonnes couches.',
      },
      {
        q: 'Comment sont calculés les lumens conseillés pour l’éclairage ?',
        a: 'Selon la hauteur du soleil pendant ta sortie, l’outil indique si un feu diurne suffit ou s’il faut passer à 500–700 lm (crépuscule) ou 800–1 000 lm (nuit).',
      },
      {
        q: 'L’outil gère-t-il les départs frais suivis d’une matinée douce ?',
        a: 'Oui. Il privilégie les couches modulables (manchettes, gilet coupe-vent compact) faciles à ranger une fois réchauffé.',
      },
    ],
  },
  'leave-by': {
    en: [
      {
        q: 'What buffers are included in the Leave-By Clock?',
        a: 'It counts backward from your target arrival time using moving time, headwind slowdown, coffee/urban pauses, and your locker or shower prep time.',
      },
      {
        q: 'Does live wind change my departure time?',
        a: 'Yes. A strong headwind slows your average speed on the same effort, so Cadence shifts your rollout minute earlier automatically.',
      },
      {
        q: 'Is this useful for group café rides as well as bike commuting?',
        a: 'Yes. Pick your target meetup or train arrival time and it tells you the exact minute to clip in.',
      },
    ],
    fr: [
      {
        q: 'Quelles marges sont intégrées dans le calculateur d’heure de départ ?',
        a: 'Il remonte depuis ton heure d’arrivée cible en additionnant temps de selle, frein du vent de face, feux urbains et temps de douche ou vestiaire.',
      },
      {
        q: 'Le vent du jour modifie-t-il l’heure de départ ?',
        a: 'Oui. Un vent de face soutenu réduit la vitesse moyenne à effort égal : Cadence avance automatiquement ta minute de départ.',
      },
      {
        q: 'Est-ce utile aussi pour un rendez-vous club ou un train ?',
        a: 'Oui. Indique simplement l’heure du café ou du train et l’outil te donne l’heure exacte à laquelle enfourcher le vélo.',
      },
    ],
  },
  wind: {
    en: [
      {
        q: 'How does Cadence calculate wind cost without a power meter?',
        a: 'It models aerodynamic drag (CdA), air density, rolling resistance, and system mass to show how many extra watts and minutes a headwind costs.',
      },
      {
        q: 'Why does a headwind cost more time than a tailwind gives back?',
        a: 'Because aerodynamic drag rises with the square of relative airspeed—you spend far more minutes fighting the headwind than you save flying with the tailwind.',
      },
      {
        q: 'Can I compare road, gravel, and commuter riding positions?',
        a: 'Yes. Switching riding posture updates your frontal drag area (CdA) immediately so you see how tucked vs. upright positions change wind impact.',
      },
    ],
    fr: [
      {
        q: 'Comment Cadence calcule-t-il le coût du vent sans capteur de puissance ?',
        a: 'Il combine traînée aérodynamique (CdA), densité de l’air, résistance au roulement et masse totale pour estimer watts, kcal et minutes perdus ou gagnés.',
      },
      {
        q: 'Pourquoi le vent de face pénalise-t-il plus que le vent de dos ne compense ?',
        a: 'La résistance de l’air augmente au carré de la vitesse relative : tu passes beaucoup plus de temps dans la portion vent de face que dans la portion vent de dos.',
      },
      {
        q: 'Puis-je comparer position route, gravel ou vélotaf ?',
        a: 'Oui. Changer de posture ajuste immédiatement ton profil aérodynamique (CdA) pour mesurer l’écart concret sur ta sortie.',
      },
    ],
  },
};
