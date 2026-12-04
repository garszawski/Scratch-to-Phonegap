// Gilles' trainingsschema (overgenomen uit de gym-app): 4 trainingen per week.
// day: 0 = zondag … 6 = zaterdag (zelfde als JavaScript). Mobiliteit telt niet mee voor het niveau-systeem.

export const SCHEMA_ID = 'jims1';

export const SCHEMA_EXERCISES = [
  // Warming-up / cooldown (mobiliteit)
  { id: 'band-pull-apart', name: 'Banded pull aparts', muscle: 'Mobiliteit', type: 'reps', mobility: true },
  { id: 'band-shoulder-rot', name: 'Banded shoulder rotations', muscle: 'Mobiliteit', type: 'reps', mobility: true },
  { id: 'shoulder-endo', name: 'Shoulder endorotation', muscle: 'Mobiliteit', type: 'reps', mobility: true },
  { id: 'shoulder-exo', name: 'Shoulder exorotation', muscle: 'Mobiliteit', type: 'reps', mobility: true },
  { id: 'hip-9090', name: '90/90 heupmobiliteit', muscle: 'Mobiliteit', type: 'time', mobility: true },
  { id: 'leg-swing-side', name: 'Zijwaartse beenzwaai', muscle: 'Mobiliteit', type: 'reps', mobility: true },
  { id: 'leg-swing-front', name: 'Voorwaartse beenzwaai', muscle: 'Mobiliteit', type: 'reps', mobility: true },
  { id: 'bw-squat', name: 'Squats (lichaamsgewicht)', muscle: 'Mobiliteit', type: 'reps', mobility: true },
  { id: 'child-pose', name: 'Child pose', muscle: 'Mobiliteit', type: 'time', mobility: true },
  { id: 'worlds-greatest', name: "World's greatest stretch", muscle: 'Mobiliteit', type: 'reps', mobility: true },
  { id: 'thoracic-twist', name: 'Thoracic twist on your side', muscle: 'Mobiliteit', type: 'reps', mobility: true },
  { id: 'samson-stretch', name: 'Samson stretch', muscle: 'Mobiliteit', type: 'time', mobility: true },
  { id: 'cobra', name: 'Dynamic child pose – cobra', muscle: 'Mobiliteit', type: 'reps', mobility: true },
  // Kracht
  { id: 'push-press', name: 'Push press (barbell)', muscle: 'Schouders', type: 'weight' },
  { id: 'bb-row-supinated', name: 'Bent-over row (supinated grip)', muscle: 'Rug', type: 'weight' },
  { id: 'assisted-dip', name: 'Dips ondersteund (machine)', muscle: 'Triceps', type: 'weight' },
  { id: 'hack-squat', name: 'Hack squat machine', muscle: 'Benen', type: 'weight' },
  { id: 'incline-side-raise', name: 'Side raises op incline bankje (dumbbells)', muscle: 'Schouders', type: 'weight' },
  { id: 'butterfly', name: 'Butterfly machine', muscle: 'Borst', type: 'weight' },
  { id: 'dead-bug', name: 'Dead bug', muscle: 'Buik', type: 'reps' },
  { id: 'cable-crunch', name: 'Kabelstation crunch', muscle: 'Buik', type: 'weight' },
  { id: 'pallof-press', name: 'Kabelstation Pallof press', muscle: 'Buik', type: 'weight' },
  { id: 'incline-chest-machine', name: 'Bankdrukken incline machine', muscle: 'Borst', type: 'weight' },
  { id: 'assisted-pullup', name: 'Supported pull-up (machine)', muscle: 'Rug', type: 'weight' },
  { id: 'chest-supported-row', name: 'Chest supported row', muscle: 'Rug', type: 'weight' },
  { id: 'ez-curl', name: "Bicepscurl rotated curlstang", muscle: 'Biceps', type: 'weight' },
];

const t = (exId, sets, reps) => ({ exId, sets, reps });
const shoulderWarmup = [t('band-pull-apart', 1, 15), t('band-shoulder-rot', 1, 10), t('shoulder-endo', 1, 12), t('shoulder-exo', 1, 12)];
const upperCooldown = [t('child-pose', 1, 30), t('worlds-greatest', 1, 5), t('thoracic-twist', 1, 8)];

export const SCHEMA_TEMPLATES = [
  {
    id: 'jims-c1', name: 'Compounds 1', day: 1,
    exercises: [...shoulderWarmup, t('db-bench', 3, 10), t('pullup', 4, 10), t('push-press', 3, 8), t('bb-row-supinated', 3, 8), t('assisted-dip', 3, 10), ...upperCooldown],
  },
  {
    id: 'jims-legs', name: 'Legs', day: 2,
    exercises: [t('hip-9090', 1, 30), t('leg-swing-side', 1, 10), t('leg-swing-front', 1, 10), t('bw-squat', 1, 10),
      t('squat', 4, 10), t('rdl', 3, 8), t('split-squat', 3, 8), t('leg-ext', 4, 10), t('leg-curl', 3, 10), t('hack-squat', 3, 15),
      t('samson-stretch', 1, 30), t('cobra', 1, 8)],
  },
  {
    id: 'jims-sa', name: 'Shoulders & Arms', day: 4,
    exercises: [...shoulderWarmup, t('push-press', 4, 10), t('db-shoulder', 3, 10), t('incline-side-raise', 3, 10), t('butterfly', 3, 10),
      t('dead-bug', 3, 10), t('cable-crunch', 3, 10), t('pallof-press', 3, 10)],
  },
  {
    id: 'jims-c2', name: 'Compounds 2', day: 5,
    exercises: [...shoulderWarmup, t('incline-chest-machine', 3, 10), t('assisted-pullup', 4, 10), t('chest-supported-row', 3, 10),
      t('assisted-dip', 3, 10), t('ez-curl', 3, 10), t('pushdown', 3, 10), t('hammer-curl', 3, 10), t('oh-ext', 3, 12), ...upperCooldown],
  },
];

export const SCHEMA_GYM_DAYS = [1, 2, 4, 5];
export const DAY_SHORT = ['Zo', 'Ma', 'Di', 'Wo', 'Do', 'Vr', 'Za'];

/** Voegt het schema één keer toe aan bestaande gegevens (bestaande schema's blijven staan). */
export function importSchema(data) {
  data.imports = Array.isArray(data.imports) ? data.imports : [];
  if (data.imports.includes(SCHEMA_ID)) return data;
  const ids = new Set((data.templates || []).map((x) => x.id));
  const mine = SCHEMA_TEMPLATES.filter((x) => !ids.has(x.id)).map((x) => JSON.parse(JSON.stringify(x)));
  data.templates = [...mine, ...(data.templates || [])];
  if (data.profile && (!Array.isArray(data.profile.gymDays) || !data.profile.gymDays.length)) {
    data.profile.gymDays = [...SCHEMA_GYM_DAYS];
  }
  data.imports.push(SCHEMA_ID);
  return data;
}
