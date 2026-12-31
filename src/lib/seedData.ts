import type { MinimalPairRule } from "./evaluator";
import type { UserProgressState } from "./fsrs6";
import type { ConceptNode, ConceptPrerequisite } from "./session";

export type SensoryChannel =
  | "movement"
  | "visual"
  | "sound"
  | "smell"
  | "taste"
  | "touch";

export interface SensoryCue {
  channel: SensoryChannel;
  activePromptMd: string;
  commutePromptMd: string;
}

export interface MemoryPair {
  level: 1 | 2 | 3;
  frontMd: string;
  backMd: string;
  mismatchRuleMd: string;
}

export interface ExampleConnection {
  keyword: string;
  bridgeMd: string;
}

export interface ConceptSorterExample {
  id: string;
  textMd: string;
  correctCategory: string;
  whyWrongMd: string;
}

export interface MicroChunk {
  chunkId: string;
  conceptId: string;
  moduleId: string;
  title: string;
  explanationMd: string;
  contextMd: string;
  exampleConnections: ExampleConnection[];
  sensoryCues: SensoryCue[];
  strictMinimalPairs: MinimalPairRule[];
  memoryPair: MemoryPair;
  clozePromptMd: string;
  expectedAnswer: string;
  wordBank: string[];
  sorterCategory?: string;
  sorterExamples?: ConceptSorterExample[];
}

export interface StudyNewsItem {
  newsId: string;
  category: "practice_tip" | "research";
  topicTag: string;
  title: string;
  summaryMd: string;
  practiceTakeawayMd: string;
  evidenceLevel:
    | "practice_guideline"
    | "human_rct"
    | "meta_analysis"
    | "observational"
    | "animal_preclinical";
  evidenceLabel: string;
  peerReviewed: boolean;
  citation: string;
  sourceUrl: string;
  publishedDate: string;
}

export const CONCEPT_NODES: ConceptNode[] = [
  {
    conceptId: "es_c1_restaurant_basis",
    moduleId: "es_pro_a1_b1",
    title: "Artikel & Restaurant-Basis",
    summaryMd:
      "Grundlegende maskuline und feminine Nomen im geschäftlichen Arbeitsessen sicher mit Artikel abrufen.",
    sortOrder: 1,
  },
  {
    conceptId: "es_c2_minimalpaare_essen",
    moduleId: "es_pro_a1_b1",
    title: "Verwechslungspaare im Arbeitsessen",
    summaryMd:
      "Kritische Minimalpaare wie el pato / la pata / el plato und Akzent-Paare (el vs. él) fehlerfrei unterscheiden.",
    sortOrder: 2,
  },
  {
    conceptId: "es_c3_vergangenheit_beruf",
    moduleId: "es_pro_a1_b1",
    title: "Vergangenheit im Beruf: Indefinido vs. Imperfecto",
    summaryMd:
      "Abgeschlossene Projektereignisse (Indefinido) klar von Gewohnheiten und Rahmenbedingungen (Imperfecto) trennen.",
    sortOrder: 3,
  },
];

export const CONCEPT_PREREQUISITES: ConceptPrerequisite[] = [
  {
    conceptId: "es_c2_minimalpaare_essen",
    prerequisiteConceptId: "es_c1_restaurant_basis",
  },
  {
    conceptId: "es_c3_vergangenheit_beruf",
    prerequisiteConceptId: "es_c2_minimalpaare_essen",
  },
];

export const MICRO_CHUNKS: MicroChunk[] = [
  {
    chunkId: "es_a1_042_el_pato",
    conceptId: "es_c2_minimalpaare_essen",
    moduleId: "es_pro_a1_b1",
    title: "el pato (die Ente)",
    explanationMd:
      "el pato bedeutet „die Ente“ (Gericht oder Tier). Ein einzelner Buchstabe ändert die Bedeutung komplett: la pata ist die Pfote/Tischbein, el plato der Teller.",
    contextMd:
      "Beim Geschäftsessen in Madrid bestellst du knusprige Ente: „Para mí, el pato asado, por favor.“",
    exampleConnections: [
      {
        keyword: "Patschende Ente",
        bridgeMd:
          "Stell dir vor, wie eine Ente laut „pat-pat“ über einen Holztisch watschelt: el pato.",
      },
      {
        keyword: "Pato ohne L wie leerer Teller",
        bridgeMd:
          "el pLato hat ein L für flachen Teller; el pato ohne L ist das Tier bzw. Gericht.",
      },
    ],
    sensoryCues: [
      {
        channel: "taste",
        activePromptMd:
          "Sprich „el pato“ laut aus und schmecke kurz den würzigen Geschmack gebratener Ente.",
        commutePromptMd:
          "Stell dir innerlich das Aroma und den Geschmack knuspriger Ente auf der Zunge vor.",
      },
      {
        channel: "visual",
        activePromptMd:
          "Zeichne kurz mit dem Finger eine Ente in die Luft und sieh das fehlende „l“ gegenüber „plato“.",
        commutePromptMd:
          "Sieh vor deinem inneren Auge eine Ente auf einem Teller — Teller = plato, Ente = pato.",
      },
      {
        channel: "sound",
        activePromptMd:
          "Betone das offene „a“ laut: el PA-to (kurz, klar, ohne „l“).",
        commutePromptMd:
          "Höre den kurzen Rhythmus „el PA-to“ zweimal klar in deinem inneren Ohr.",
      },
    ],
    strictMinimalPairs: [
      {
        distractor: "la pata",
        whyWrongMd:
          "„la pata“ bedeutet Pfote, Tierbein oder Tischbein – nicht die Ente („el pato“).",
      },
      {
        distractor: "el plato",
        whyWrongMd:
          "„el plato“ (mit „l“) bedeutet der Teller oder der Gang – für Ente fehlt das „l“: „el pato“.",
      },
    ],
    memoryPair: {
      level: 1,
      frontMd: "el pato",
      backMd: "die Ente (Tier / Gericht)",
      mismatchRuleMd:
        "el pato ist die Ente; mit „l“ wäre es el plato (Teller), feminin la pata (Pfote).",
    },
    clozePromptMd:
      "Im Restaurant möchtest du gebratene Ente bestellen: „Para mí, ___ asado, por favor.“",
    expectedAnswer: "el pato",
    wordBank: ["el pato", "el plato", "la pata", "la cuenta"],
  },
  {
    chunkId: "es_a1_011_la_cuenta",
    conceptId: "es_c1_restaurant_basis",
    moduleId: "es_pro_a1_b1",
    title: "la cuenta (die Rechnung)",
    explanationMd:
      "la cuenta bezeichnet die Rechnung im Restaurant sowie ein Bankkonto. Weiblicher Artikel „la“.",
    contextMd:
      "Nach dem Mittagessen mit Kundinnen bittest du höflich um die Rechnung: „¿Nos trae la cuenta, por favor?“",
    exampleConnections: [
      {
        keyword: "Account / Konto",
        bridgeMd:
          "cuenta klingt verwandt mit „Account“ und „Konto“ — wer zählt, zahlt la cuenta.",
      },
      {
        keyword: "Quittung am Ende",
        bridgeMd:
          "Am Ende des Gesprächs wandert la cuenta (die Rechnung) über den Tisch.",
      },
    ],
    sensoryCues: [
      {
        channel: "movement",
        activePromptMd:
          "Mache die typische Schreibgeste in der Luft und sage „la cuenta, por favor“.",
        commutePromptMd:
          "Simuliere mental das kurze Handzeichen an den Kellner für die Rechnung.",
      },
      {
        channel: "visual",
        activePromptMd:
          "Stell dir das kleine Ledermäppchen mit dem Kassenbon auf dem Tisch vor.",
        commutePromptMd:
          "Visualisiere die gefaltete Rechnungskarte auf dem weißen Tischtuch.",
      },
      {
        channel: "touch",
        activePromptMd:
          "Tippe leicht auf den Tisch, als würdest du die Karte auf das Zahlungsterminal legen.",
        commutePromptMd:
          "Spüre gedanklich das glatte Papier der Rechnung zwischen deinen Fingern.",
      },
    ],
    strictMinimalPairs: [
      {
        distractor: "el cuento",
        whyWrongMd:
          "„el cuento“ bedeutet die Geschichte oder das Märchen – die Rechnung ist feminin „la cuenta“.",
      },
    ],
    memoryPair: {
      level: 1,
      frontMd: "la cuenta",
      backMd: "die Rechnung / das Konto",
      mismatchRuleMd:
        "la cuenta (feminin) ist die Rechnung; el cuento (maskulin) bedeutet die Geschichte.",
    },
    clozePromptMd:
      "Du möchtest am Ende des Arbeitsessens zahlen: „Disculpe, ¿me trae ___, por favor?“",
    expectedAnswer: "la cuenta",
    wordBank: ["la cuenta", "el cuento", "la mesa", "el plato"],
  },
  {
    chunkId: "es_a1_012_el_plato",
    conceptId: "es_c1_restaurant_basis",
    moduleId: "es_pro_a1_b1",
    title: "el plato (der Teller / Gang)",
    explanationMd:
      "el plato bedeutet sowohl Teller als auch Gang im Menü („primer plato“, „segundo plato“).",
    contextMd:
      "Beim Mittagsmenü fragt die Bedienung nach deinem Hauptgang: „¿Qué prefiere de segundo plato?“",
    exampleConnections: [
      {
        keyword: "Platte / flach",
        bridgeMd:
          "plato wie „Platte“ — ein flacher Teller oder ein angerichteter Gang.",
      },
      {
        keyword: "L wie flache Linie",
        bridgeMd:
          "Das „l“ in el plato erinnert an die flache Linie eines Tellers.",
      },
    ],
    sensoryCues: [
      {
        channel: "touch",
        activePromptMd:
          "Hebe imaginär einen warmen Porzellanteller an und sprich „el plato“.",
        commutePromptMd:
          "Spüre mental die warme Keramik eines Tellers in beiden Händen.",
      },
      {
        channel: "visual",
        activePromptMd:
          "Sieh ein zweigängiges Tagesmenü mit „primer plato“ und „segundo plato“.",
        commutePromptMd:
          "Stell dir das Wort „plato“ als weißen, runden Teller vor.",
      },
      {
        channel: "taste",
        activePromptMd:
          "Verknüpfe „segundo plato“ mit dem Duft deines liebsten Hauptgerichts.",
        commutePromptMd:
          "Erinnere dich innerlich an den Geschmack deines Lieblings-Hauptgangs.",
      },
    ],
    strictMinimalPairs: [
      {
        distractor: "el pato",
        whyWrongMd:
          "„el pato“ (ohne „l“) ist die Ente – für den Teller/Gang brauchst du „el plato“.",
      },
    ],
    memoryPair: {
      level: 1,
      frontMd: "el plato",
      backMd: "der Teller / der Menügang",
      mismatchRuleMd:
        "el plato (mit „l“ wie Platte) ist der Teller/Gang, el pato ist die Ente.",
    },
    clozePromptMd:
      "Beim Tagesmenü wählst du den zweiten Gang: „De segundo ___ quiero pescado.“",
    expectedAnswer: "plato",
    wordBank: ["plato", "pato", "pata", "mesa"],
  },
  {
    chunkId: "es_a1_013_la_mesa",
    conceptId: "es_c1_restaurant_basis",
    moduleId: "es_pro_a1_b1",
    title: "la mesa (der Tisch)",
    explanationMd:
      "la mesa bedeutet der Tisch – sowohl im Restaurant als auch im Besprechungsraum.",
    contextMd:
      "Am Empfang fragst du nach eurer Reservierung: „Tenemos una mesa reservada para cuatro.“",
    exampleConnections: [
      {
        keyword: "Messe / Tafel",
        bridgeMd:
          "Auf der Messe steht an jedem Stand ein Tisch — la mesa.",
      },
      {
        keyword: "Mesa-Tafelberg",
        bridgeMd:
          "Wie ein flacher Tafelberg (Mesa) steht la mesa stabil im Raum.",
      },
    ],
    sensoryCues: [
      {
        channel: "touch",
        activePromptMd:
          "Lege beide Handflächen kurz auf deine Tischplatte und sage „la mesa“.",
        commutePromptMd:
          "Stell dir das glatte Holz einer großen Konferenztafel unter deinen Händen vor.",
      },
      {
        channel: "visual",
        activePromptMd:
          "Sieh einen reservierten Vierertisch am Fenster mit dem Schild „Reservado“.",
        commutePromptMd:
          "Visualisiere vier Stühle um einen ruhigen Ecktisch.",
      },
      {
        channel: "sound",
        activePromptMd:
          "Sprich weich mit stimmlosem s: „la ME-sa“.",
        commutePromptMd:
          "Höre das kurze, klare „la ME-sa“ im Kopf.",
      },
    ],
    strictMinimalPairs: [
      {
        distractor: "el mes",
        whyWrongMd:
          "„el mes“ bedeutet der Monat – der Tisch ist feminin „la mesa“.",
      },
    ],
    memoryPair: {
      level: 1,
      frontMd: "la mesa",
      backMd: "der Tisch",
      mismatchRuleMd:
        "la mesa ist der Tisch; el mes (ohne -a) bedeutet der Monat.",
    },
    clozePromptMd:
      "Am Eingang des Lokals sagst du: „Tengo ___ reservada a nombre de Weber.“",
    expectedAnswer: "la mesa",
    wordBank: ["la mesa", "el mes", "la cuenta", "la carta"],
  },
  {
    chunkId: "es_a1_043_el_vs_el",
    conceptId: "es_c2_minimalpaare_essen",
    moduleId: "es_pro_a1_b1",
    title: "el (der) vs. él (er)",
    explanationMd:
      "Der Akzent unterscheidet Wortarten: „el“ ohne Akzent ist der bestimmte Artikel, „él“ mit Akzent ist das Pronomen „er“.",
    contextMd:
      "Im Teammeeting stellst du den Projektleiter vor: „Él es el director del proyecto.“",
    exampleConnections: [
      {
        keyword: "Akzent wie ein Kopf",
        bridgeMd:
          "Das Personalpronomen „él“ (er) trägt einen Akzent oben drauf – wie eine Person mit Hut.",
      },
      {
        keyword: "Artikel bleibt schlank",
        bridgeMd:
          "Der Artikel „el“ steht immer vor einem Nomen und braucht keinen Akzent.",
      },
    ],
    sensoryCues: [
      {
        channel: "visual",
        activePromptMd:
          "Zeichne gedanklich einen kleinen schrägen Akzent-Hut über das „é“ in „él“.",
        commutePromptMd:
          "Sieh den Akzent auf „él“ als Pfeil, der auf eine Person zeigt.",
      },
      {
        channel: "sound",
        activePromptMd:
          "Sprich „ÉL es el jefe“ laut und betone das erste „él“ kräftig.",
        commutePromptMd:
          "Höre den Unterschied: betontes „ÉL“ (er) gegenüber unbetontem „el“ (der).",
      },
      {
        channel: "movement",
        activePromptMd:
          "Deute bei „él“ kurz mit offener Hand zur Seite, als würdest du jemanden vorstellen.",
        commutePromptMd:
          "Stell dir eine einladende Handbewegung vor, während du „él“ denkst.",
      },
    ],
    strictMinimalPairs: [
      {
        distractor: "el",
        whyWrongMd:
          "Ohne Akzent ist „el“ der Artikel („der“). Für das Pronomen „er“ ist der Akzent zwingend: „él“.",
      },
    ],
    memoryPair: {
      level: 2,
      frontMd: "él (mit Akzent)",
      backMd: "er (Personalpronomen)",
      mismatchRuleMd:
        "„él“ mit Akzent heißt „er“; „el“ ohne Akzent ist der Artikel „der“.",
    },
    clozePromptMd:
      "Du zeigst auf deinen Kollegen als Ansprechpartner: „___ coordina la reunión.“",
    expectedAnswer: "él",
    wordBank: ["él", "el", "ella", "ese"],
  },
  {
    chunkId: "es_a1_044_ano_vs_anio",
    conceptId: "es_c2_minimalpaare_essen",
    moduleId: "es_pro_a1_b1",
    title: "el año (das Jahr)",
    explanationMd:
      "Die Tilde auf dem ñ ist im Spanischen ein eigener Buchstabe: „año“ heißt Jahr, ohne Tilde entsteht ein völlig anderes, peinliches Wort.",
    contextMd:
      "Im Jahresgespräch fasst du zusammen: „Este año lanzamos dos nuevos productos.“",
    exampleConnections: [
      {
        keyword: "Tilde wie eine Welle der Zeit",
        bridgeMd:
          "Die geschwungene Tilde über dem ñ symbolisiert die vier Jahreszeiten eines Jahres: año.",
      },
      {
        keyword: "Klang „anj-o“",
        bridgeMd:
          "Sprich das ñ weich wie „nj“ in „Champagner“ — nur mit Tilde wird es das Jahr.",
      },
    ],
    sensoryCues: [
      {
        channel: "movement",
        activePromptMd:
          "Zeichne mit dem Zeigefinger eine kleine Wellenlinie (~) in die Luft und sage „el año“.",
        commutePromptMd:
          "Fahre im Kopf die geschwungene Tilde über dem „ñ“ nach.",
      },
      {
        channel: "sound",
        activePromptMd:
          "Sprich deutlich „AN-jo“ (mit weichem nj-Laut), niemals hartes „n“.",
        commutePromptMd:
          "Höre das weiche „nj“ in „el año“ als klares Erkennungszeichen.",
      },
      {
        channel: "visual",
        activePromptMd:
          "Sieh einen Jahreskalender mit einer großen blauen Tilde über der Zahl 2026.",
        commutePromptMd:
          "Stell dir das Wort „año“ mit hervorgehobener Tilde vor.",
      },
    ],
    strictMinimalPairs: [
      {
        distractor: "ano",
        whyWrongMd:
          "Ohne Tilde („ano“) ändert sich die Bedeutung komplett (Anus). Für „Jahr“ ist die Tilde zwingend: „año“.",
      },
      {
        distractor: "el ano",
        whyWrongMd:
          "Achtung Minimalpaar: „el ano“ ist nicht „das Jahr“. Nutze zwingend die Tilde: „el año“.",
      },
    ],
    memoryPair: {
      level: 2,
      frontMd: "el año",
      backMd: "das Jahr (Tilde zwingend)",
      mismatchRuleMd:
        "Ohne Tilde entsteht ein kritisches Minimalpaar — „das Jahr“ braucht zwingend das ñ (el año).",
    },
    clozePromptMd:
      "Im Rückblick auf das Geschäftsjahr sagst du: „El próximo ___ abrimos en Bilbao.“",
    expectedAnswer: "año",
    wordBank: ["año", "mes", "día", "plato"],
  },
  {
    chunkId: "es_a1_045_la_carta",
    conceptId: "es_c1_restaurant_basis",
    moduleId: "es_pro_a1_b1",
    title: "la carta (die Speisekarte / Brief)",
    explanationMd:
      "la carta steht im Restaurant für die Speisekarte, im Büro für einen formellen Brief.",
    contextMd:
      "Nachdem ihr Platz genommen habt, bittest du um die Karte: „¿Podemos ver la carta?“",
    exampleConnections: [
      {
        keyword: "Speise-Karte",
        bridgeMd:
          "carta entspricht direkt dem deutschen „Karte“ (Speisekarte oder formeller Brief).",
      },
      {
        keyword: "À la carte",
        bridgeMd:
          "Aus der Gastronomie kennst du „à la carte“ — auf Spanisch „a la carta“.",
      },
    ],
    sensoryCues: [
      {
        channel: "touch",
        activePromptMd:
          "Öffne beide Hände wie eine aufgeschlagene Speisekarte und sage „la carta“.",
        commutePromptMd:
          "Stell dir das Aufklappen einer schweren Speisekarte vor.",
      },
      {
        channel: "visual",
        activePromptMd:
          "Sieh die Überschrift „La Carta“ in klaren Lettern auf der ersten Seite.",
        commutePromptMd:
          "Visualisiere eine aufgeschlagene Menü-Karte auf deinem Tisch.",
      },
      {
        channel: "smell",
        activePromptMd:
          "Verbinde das Öffnen der Karte mit dem Duft nach frischem Brot und Olivenöl.",
        commutePromptMd:
          "Erinnere dich innerlich an den Geruch einer spanischen Tapas-Bar.",
      },
    ],
    strictMinimalPairs: [
      {
        distractor: "el cuarto",
        whyWrongMd:
          "„el cuarto“ bedeutet das Zimmer oder das Viertel – die Speisekarte heißt „la carta“.",
      },
    ],
    memoryPair: {
      level: 1,
      frontMd: "la carta",
      backMd: "die Speisekarte / der Brief",
      mismatchRuleMd:
        "la carta ist die Speisekarte (oder der Brief), nicht el cuarto (Zimmer).",
    },
    clozePromptMd:
      "Ihr wollt die Gerichte ansehen: „¿Nos puede traer ___, por favor?“",
    expectedAnswer: "la carta",
    wordBank: ["la carta", "la cuenta", "el cuarto", "la mesa"],
  },
  {
    chunkId: "es_b1_071_indefinido_abschluss",
    conceptId: "es_c3_vergangenheit_beruf",
    moduleId: "es_pro_a1_b1",
    title: "Indefinido: abgeschlossenes Ereignis",
    explanationMd:
      "Das Pretérito Indefinido beschreibt einmalige, klar abgeschlossene Handlungen in der Vergangenheit (Signalwörter: ayer, el lunes pasado, en 2025).",
    contextMd:
      "Im Status-Update berichtest du: „Ayer firmamos el contrato con el cliente.“",
    exampleConnections: [
      {
        keyword: "Foto-Schnappschuss",
        bridgeMd:
          "Indefinido ist ein scharfer Schnappschuss mit Stempel: einmal passiert, fertig abgeschlossen.",
      },
      {
        keyword: "Haken auf der Checkliste",
        bridgeMd:
          "Jede abgehakte Meilenstein-Aufgabe von gestern steht im Indefinido (firmamos, envié).",
      },
    ],
    sensoryCues: [
      {
        channel: "movement",
        activePromptMd:
          "Zeichne einen klaren Haken in die Luft für „abgeschlossen“ und sage „ayer firmamos“.",
        commutePromptMd:
          "Stell dir vor, wie ein Stempel „ERLEDIGT“ auf das Dokument gedrückt wird.",
      },
      {
        channel: "visual",
        activePromptMd:
          "Sieh einen einzelnen markierten Punkt auf einer Zeitachse — kein langer Balken.",
        commutePromptMd:
          "Visualisiere einen klaren Punkt auf dem Kalender bei „gestern“.",
      },
      {
        channel: "sound",
        activePromptMd:
          "Höre das kurze Klicken eines Kugelschreibers nach der Unterschrift: „firmamos“.",
        commutePromptMd:
          "Verbinde Indefinido innerlich mit dem kurzen Klick eines fertigen Fotos.",
      },
    ],
    strictMinimalPairs: [
      {
        distractor: "firmábamos",
        whyWrongMd:
          "„firmábamos“ ist Imperfecto (Gewohnheit/Hintergrund). Mit „ayer“ (einmalig abgeschlossen) brauchst du Indefinido: „firmamos“.",
      },
    ],
    memoryPair: {
      level: 3,
      frontMd: "Ayer firmamos el contrato.",
      backMd: "Indefinido: abgeschlossenes Einzelereignis",
      mismatchRuleMd:
        "Mit „ayer“ (einmalig abgeschlossen) steht Indefinido, nicht Imperfecto.",
    },
    clozePromptMd:
      "Abgeschlossene Handlung gestern: „Ayer ___ el contrato.“ (firmar, nosotros)",
    expectedAnswer: "firmamos",
    wordBank: ["firmamos", "firmábamos", "firmaremos", "firmemos"],
    sorterCategory: "Indefinido",
    sorterExamples: [
      {
        id: "sort_1",
        textMd: "Ayer envié el informe final al equipo.",
        correctCategory: "Indefinido",
        whyWrongMd:
          "„Ayer“ markiert eine einmalig abgeschlossene Handlung → Indefinido.",
      },
      {
        id: "sort_2",
        textMd: "Antes trabajaba todos los lunes desde casa.",
        correctCategory: "Imperfecto",
        whyWrongMd:
          "„Antes“ + „todos los lunes“ beschreibt eine frühere Gewohnheit → Imperfecto.",
      },
      {
        id: "sort_3",
        textMd: "En 2025 abrimos nuestra oficina en Valencia.",
        correctCategory: "Indefinido",
        whyWrongMd:
          "Konkretes, abgeschlossenes Ereignis im Jahr 2025 → Indefinido.",
      },
      {
        id: "sort_4",
        textMd: "Mientras llovía, preparábamos la presentación.",
        correctCategory: "Imperfecto",
        whyWrongMd:
          "Parallele Hintergrundhandlung („mientras“) → Imperfecto.",
      },
    ],
  },
  {
    chunkId: "es_b1_072_imperfecto_gewohnheit",
    conceptId: "es_c3_vergangenheit_beruf",
    moduleId: "es_pro_a1_b1",
    title: "Imperfecto: Gewohnheit & Hintergrund",
    explanationMd:
      "Das Pretérito Imperfecto beschreibt frühere Routinen, Zustände oder Hintergrundhandlungen ohne Fokus auf Anfang oder Ende (Signalwörter: siempre, antes, mientras).",
    contextMd:
      "Du erzählst von deiner früheren Stelle: „Antes siempre desayunábamos juntos en la oficina.“",
    exampleConnections: [
      {
        keyword: "Film-Hintergrund / Schleife",
        bridgeMd:
          "Imperfecto läuft wie eine ruhige Filmsequenz im Hintergrund — wiederkehrend und offen.",
      },
      {
        keyword: "Endung -aba / -ía wie Fluss",
        bridgeMd:
          "Die weichen Endungen „-aba“ und „-ía“ klingen wie ein gleichmäßiger Ablauf.",
      },
    ],
    sensoryCues: [
      {
        channel: "movement",
        activePromptMd:
          "Ziehe eine langsame, waagerechte Linie mit der Hand — ein Zustand, der andauert.",
        commutePromptMd:
          "Stell dir eine durchgehende, ruhige Linie auf einer Zeitachse vor.",
      },
      {
        channel: "visual",
        activePromptMd:
          "Sieh eine wiederkehrende Montagsroutine mit Kaffeetassen im Besprechungsraum.",
        commutePromptMd:
          "Visualisiere das Wort „siempre“ als Endlosschleife im Hintergrund.",
      },
      {
        channel: "sound",
        activePromptMd:
          "Sprich weich und gedehnt: „trabajá-bamos“.",
        commutePromptMd:
          "Höre den ruhigen Rhythmus der „-aba“-Endung innerlich nach.",
      },
    ],
    strictMinimalPairs: [
      {
        distractor: "trabajé",
        whyWrongMd:
          "„trabajé“ ist Indefinido (einmalig). Bei „antes siempre“ (frühere Gewohnheit) steht Imperfecto: „trabajaba“.",
      },
    ],
    memoryPair: {
      level: 3,
      frontMd: "Antes siempre trabajaba aquí.",
      backMd: "Imperfecto: frühere Gewohnheit / Zustand",
      mismatchRuleMd:
        "„Antes siempre“ signalisiert eine wiederkehrende Gewohnheit → Imperfecto.",
    },
    clozePromptMd:
      "Frühere Gewohnheit: „Antes siempre ___ desde casa los viernes.“ (trabajar, yo)",
    expectedAnswer: "trabajaba",
    wordBank: ["trabajaba", "trabajé", "trabajo", "trabajaré"],
  },
  {
    chunkId: "es_a2_051_por_vs_para",
    conceptId: "es_c2_minimalpaare_essen",
    moduleId: "es_pro_a1_b1",
    title: "para (Ziel / Frist) vs. por (Grund / Weg)",
    explanationMd:
      "„para“ zeigt nach vorn auf Ziel, Empfänger oder Deadline („para el viernes“). „por“ blickt auf Ursache, Austausch oder Weg („gracias por“).",
    contextMd:
      "Im Projektchat nennst du die Abgabefrist: „Necesito el borrador para el jueves.“",
    exampleConnections: [
      {
        keyword: "Pfeil nach vorn = para",
        bridgeMd:
          "para ist ein Pfeil auf die Zielscheibe (Empfänger, Zweck, Deadline).",
      },
      {
        keyword: "Motor dahinter = por",
        bridgeMd:
          "por erklärt, warum etwas passiert oder wodurch es geschieht (Grund, Austausch).",
      },
    ],
    sensoryCues: [
      {
        channel: "movement",
        activePromptMd:
          "Zeige für „para“ klar nach vorn zum Ziel, für „por“ leicht zurück zur Ursache.",
        commutePromptMd:
          "Stell dir einen klaren Pfeil nach vorn auf ein Kalenderdatum vor: para.",
      },
      {
        channel: "visual",
        activePromptMd:
          "Sieh eine rote Markierung am Donnerstag im Kalender mit der Aufschrift „PARA“.",
        commutePromptMd:
          "Visualisiere ein Paket-Etikett mit „Para: Laura“ (Empfänger).",
      },
      {
        channel: "sound",
        activePromptMd:
          "Sprich kontrastreich: „Gracias POR tu ayuda — el informe es PARA el lunes.“",
        commutePromptMd:
          "Wiederhole innerlich das Paar „gracias por / listo para“.",
      },
    ],
    strictMinimalPairs: [
      {
        distractor: "por",
        whyWrongMd:
          "Für eine verbindliche Frist/Deadline („bis Donnerstag“) verlangt Spanisch „para“, nicht „por“.",
      },
    ],
    memoryPair: {
      level: 3,
      frontMd: "para el jueves",
      backMd: "Deadline / Ziel (bis Donnerstag)",
      mismatchRuleMd:
        "Fristen und Empfänger stehen mit „para“; Gründe und Austausch mit „por“.",
    },
    clozePromptMd:
      "Deadline im Projekt: „El informe tiene que estar listo ___ el jueves.“",
    expectedAnswer: "para",
    wordBank: ["para", "por", "desde", "entre"],
  },
];

export const STUDY_NEWS_ITEMS: StudyNewsItem[] = [
  {
    newsId: "tip_spacing_sleep",
    category: "practice_tip",
    topicTag: "Spacing & Schlaf",
    title: "Warum 5 Minuten verteilt effektiver sind als 30 Minuten am Stück",
    summaryMd:
      "Verteiltes Abrufen mit kurzem Abstand (10 Min) und anschließender Schlafkonsolidierung stärkt Gedächtnisspuren messbar stärker als geblocktes Pauken (Cramming).",
    practiceTakeawayMd:
      "Nutze das 5-Minuten-Budget lieber an 4–5 Tagen pro Woche statt einmal lang am Wochenende — dein FSRS-6-Planer hält neue Karten bei hohem Backlog automatisch zurück.",
    evidenceLevel: "practice_guideline",
    evidenceLabel: "Praxis-Leitlinie",
    peerReviewed: false,
    citation: "Roediger & Karpicke (2006); Bjork & Bjork (2011)",
    sourceUrl: "https://doi.org/10.1111/j.1467-9280.2006.01693.x",
    publishedDate: "2026-01-15",
  },
  {
    newsId: "tip_error_culture",
    category: "practice_tip",
    topicTag: "Fehlerkultur",
    title: "Produktive Fehler statt Kompetenzillusion",
    summaryMd:
      "Wer erst selbst nachdenkt (Generation Effect) und die eigene Sicherheit vor dem Aufdecken einschätzt, baut Überschätzung ab und merkt sich Korrekturen nachhaltiger.",
    practiceTakeawayMd:
      "Wähle deine Konfidenz vor dem Prüfen ehrlich aus. Wenn eine Karte viermal im SRS scheitert, pausiert sie automatisch für eine ruhige Geschichte in der Leech-Werkstatt.",
    evidenceLevel: "practice_guideline",
    evidenceLabel: "Praxis-Leitlinie",
    peerReviewed: false,
    citation: "Slamecka & Graf (1978); Koriat & Dunlosky (2007)",
    sourceUrl: "https://doi.org/10.1037/0278-7393.4.6.592",
    publishedDate: "2026-02-02",
  },
  {
    newsId: "research_ronca_2026",
    category: "research",
    topicTag: "Bewegung & Fokus",
    title: "Ausdauertraining, BDNF-Anstieg & präfrontale Aufmerksamkeit",
    summaryMd:
      "In einer 12-wöchigen Interventionsstudie mit zuvor inaktiven Erwachsenen steigerte regelmäßiges Radtraining die akute BDNF-Ausschüttung und veränderte die Aktivität im präfrontalen Kortex bei Aufmerksamkeits- und Inhibitionsaufgaben.",
    practiceTakeawayMd:
      "Anti-Neuromythen-Einordnung: Die Studie maß exekutive Aufmerksamkeit und Inhibition – keinen direkten Langzeit-Vokabeltest. Kurze Bewegung unterstützt Fokus, ersetzt aber kein aktives Abrufen.",
    evidenceLevel: "human_rct",
    evidenceLabel: "Human-RCT",
    peerReviewed: true,
    citation:
      "Ronca et al. (2026), Brain Research, Vol. 1881, 150253",
    sourceUrl: "https://doi.org/10.1016/j.brainres.2026.150253",
    publishedDate: "2026-06-15",
  },
  {
    newsId: "research_wen_2026",
    category: "research",
    topicTag: "Schlaf & Plastizität",
    title: "Bewegung, Schlafmangel und hippokampale Plastizität im Nagetiermodell",
    summaryMd:
      "Eine präklinische Studie untersuchte bei Nagetieren, wie Schlafentzug kognitive Leistung und synaptische Plastizität im Hippocampus beeinträchtigt und wie Bewegung BDNF-Signalwege modulieren kann.",
    practiceTakeawayMd:
      "Anti-Neuromythen-Einordnung: Explizit präklinisches Tiermodell (Nagetiere). Mechanistisch wertvoll für das Verständnis von Schlaf & Plastizität, aber nicht 1:1 als klinische Human-Evidenz übertragbar.",
    evidenceLevel: "animal_preclinical",
    evidenceLabel: "Tiermodell / präklinisch",
    peerReviewed: true,
    citation: "Y. Wen et al. (2026), Sleep Medicine, Vol. 138",
    sourceUrl: "https://www.sciencedirect.com/journal/sleep-medicine/vol/138",
    publishedDate: "2026-02-20",
  },
];

export const BASE_SEED_UTC = 1798640000; // Deterministic anchor (Dec 2026)

export function createInitialProgressMap(
  nowUtc: number = BASE_SEED_UTC
): Record<string, UserProgressState> {
  const day = 86400;
  return {
    es_a1_042_el_pato: {
      chunkId: "es_a1_042_el_pato",
      paramSetId: "fsrs6_default_v1",
      lifecycleState: "IN_SRS",
      learningStepIndex: 1,
      fsrsStability: 4.2,
      fsrsDifficulty: 5.1,
      reps: 3,
      lapsesTotal: 1,
      lapsesSinceLeech: 1,
      lastReviewUtc: nowUtc - 5 * day,
      nextReviewUtc: nowUtc - 3600,
      needsRecheck: false,
      lastEventId: "seed_ev_1",
      updatedAtUtc: nowUtc - 5 * day,
    },
    es_a1_011_la_cuenta: {
      chunkId: "es_a1_011_la_cuenta",
      paramSetId: "fsrs6_default_v1",
      lifecycleState: "IN_SRS",
      learningStepIndex: 1,
      fsrsStability: 7.4,
      fsrsDifficulty: 3.8,
      reps: 4,
      lapsesTotal: 0,
      lapsesSinceLeech: 0,
      lastReviewUtc: nowUtc - 8 * day,
      nextReviewUtc: nowUtc - 7200,
      needsRecheck: false,
      lastEventId: "seed_ev_2",
      updatedAtUtc: nowUtc - 8 * day,
    },
    es_a1_012_el_plato: {
      chunkId: "es_a1_012_el_plato",
      paramSetId: "fsrs6_default_v1",
      lifecycleState: "IN_SRS",
      learningStepIndex: 1,
      fsrsStability: 6.1,
      fsrsDifficulty: 4.2,
      reps: 3,
      lapsesTotal: 0,
      lapsesSinceLeech: 0,
      lastReviewUtc: nowUtc - 7 * day,
      nextReviewUtc: nowUtc - 5400,
      needsRecheck: false,
      lastEventId: "seed_ev_3",
      updatedAtUtc: nowUtc - 7 * day,
    },
    es_a1_013_la_mesa: {
      chunkId: "es_a1_013_la_mesa",
      paramSetId: "fsrs6_default_v1",
      lifecycleState: "IN_SRS",
      learningStepIndex: 1,
      fsrsStability: 9.5,
      fsrsDifficulty: 3.2,
      reps: 5,
      lapsesTotal: 0,
      lapsesSinceLeech: 0,
      lastReviewUtc: nowUtc - 10 * day,
      nextReviewUtc: nowUtc - 4200,
      needsRecheck: false,
      lastEventId: "seed_ev_4",
      updatedAtUtc: nowUtc - 10 * day,
    },
    es_a1_043_el_vs_el: {
      chunkId: "es_a1_043_el_vs_el",
      paramSetId: "fsrs6_default_v1",
      lifecycleState: "IN_SRS",
      learningStepIndex: 1,
      fsrsStability: 3.8,
      fsrsDifficulty: 5.9,
      reps: 2,
      lapsesTotal: 1,
      lapsesSinceLeech: 1,
      lastReviewUtc: nowUtc - 4 * day,
      nextReviewUtc: nowUtc - 2400,
      needsRecheck: false,
      lastEventId: "seed_ev_5",
      updatedAtUtc: nowUtc - 4 * day,
    },
    es_a1_045_la_carta: {
      chunkId: "es_a1_045_la_carta",
      paramSetId: "fsrs6_default_v1",
      lifecycleState: "IN_SRS",
      learningStepIndex: 1,
      fsrsStability: 11.2,
      fsrsDifficulty: 3.1,
      reps: 4,
      lapsesTotal: 0,
      lapsesSinceLeech: 0,
      lastReviewUtc: nowUtc - 12 * day,
      nextReviewUtc: nowUtc - 1800,
      needsRecheck: false,
      lastEventId: "seed_ev_6",
      updatedAtUtc: nowUtc - 12 * day,
    },
    es_a1_044_ano_vs_anio: {
      chunkId: "es_a1_044_ano_vs_anio",
      paramSetId: "fsrs6_default_v1",
      lifecycleState: "LEECH_PAUSED",
      learningStepIndex: 1,
      fsrsStability: 1.4,
      fsrsDifficulty: 7.8,
      reps: 2,
      lapsesTotal: 4,
      lapsesSinceLeech: 4,
      lastReviewUtc: nowUtc - 2 * day,
      nextReviewUtc: null,
      needsRecheck: false,
      lastEventId: "seed_ev_7",
      updatedAtUtc: nowUtc - 2 * day,
    },
    es_b1_071_indefinido_abschluss: {
      chunkId: "es_b1_071_indefinido_abschluss",
      paramSetId: "fsrs6_default_v1",
      lifecycleState: "IN_SRS",
      learningStepIndex: 1,
      fsrsStability: 5.5,
      fsrsDifficulty: 5.4,
      reps: 2,
      lapsesTotal: 0,
      lapsesSinceLeech: 0,
      lastReviewUtc: nowUtc - 6 * day,
      nextReviewUtc: nowUtc - 1200,
      needsRecheck: false,
      lastEventId: "seed_ev_8",
      updatedAtUtc: nowUtc - 6 * day,
    },
    es_b1_072_imperfecto_gewohnheit: {
      chunkId: "es_b1_072_imperfecto_gewohnheit",
      paramSetId: "fsrs6_default_v1",
      lifecycleState: "INTRODUCED",
      learningStepIndex: 0,
      fsrsStability: 0,
      fsrsDifficulty: 5.0,
      reps: 0,
      lapsesTotal: 0,
      lapsesSinceLeech: 0,
      lastReviewUtc: null,
      nextReviewUtc: null,
      needsRecheck: false,
      lastEventId: null,
      updatedAtUtc: nowUtc - day,
    },
    es_a2_051_por_vs_para: {
      chunkId: "es_a2_051_por_vs_para",
      paramSetId: "fsrs6_default_v1",
      lifecycleState: "MASTERED",
      learningStepIndex: 1,
      fsrsStability: 28.4,
      fsrsDifficulty: 3.4,
      reps: 6,
      lapsesTotal: 0,
      lapsesSinceLeech: 0,
      lastReviewUtc: nowUtc - 10 * day,
      nextReviewUtc: nowUtc + 18 * day,
      needsRecheck: false,
      lastEventId: "seed_ev_9",
      updatedAtUtc: nowUtc - 10 * day,
    },
  };
}
