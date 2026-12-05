// Standaard oefeningenbibliotheek.
// type: 'weight'  = gewicht × herhalingen
//       'reps'    = alleen herhalingen (lichaamsgewicht, optioneel extra kg)
//       'time'    = tijd in seconden (bv. plank)
//       'cardio'  = minuten + afstand (km)

import { SCHEMA_EXERCISES } from './myschema.js';

export const MUSCLES = ['Borst', 'Rug', 'Schouders', 'Biceps', 'Triceps', 'Benen', 'Billen', 'Buik', 'Cardio', 'Mobiliteit'];

const MUSCLE_EMOJI = { Borst: '🏋️', Rug: '🏋️', Schouders: '🏋️', Biceps: '💪', Triceps: '💪', Benen: '🦵', Billen: '🦵', Buik: '🔥', Cardio: '🏃' };
export const muscleEmoji = (muscle) => MUSCLE_EMOJI[muscle] || '🏋️';

export const EXERCISES = [
  // Borst
  { id: 'bench', name: 'Bankdrukken (barbell)', muscle: 'Borst', type: 'weight' },
  { id: 'db-bench', name: 'Bankdrukken (dumbbells)', muscle: 'Borst', type: 'weight' },
  { id: 'incline-bench', name: 'Schuin bankdrukken', muscle: 'Borst', type: 'weight' },
  { id: 'db-fly', name: 'Dumbbell flyes', muscle: 'Borst', type: 'weight' },
  { id: 'chest-press', name: 'Chest press (machine)', muscle: 'Borst', type: 'weight' },
  { id: 'cable-fly', name: 'Cable crossover', muscle: 'Borst', type: 'weight' },
  { id: 'pushup', name: 'Push-ups', muscle: 'Borst', type: 'reps' },

  // Rug
  { id: 'deadlift', name: 'Deadlift', muscle: 'Rug', type: 'weight' },
  { id: 'pullup', name: 'Optrekken (pull-ups)', muscle: 'Rug', type: 'reps' },
  { id: 'chinup', name: 'Chin-ups', muscle: 'Rug', type: 'reps' },
  { id: 'lat-pulldown', name: 'Lat pulldown', muscle: 'Rug', type: 'weight' },
  { id: 'bb-row', name: 'Roeien met barbell', muscle: 'Rug', type: 'weight' },
  { id: 'db-row', name: 'Roeien met dumbbell', muscle: 'Rug', type: 'weight' },
  { id: 'cable-row', name: 'Seated cable row', muscle: 'Rug', type: 'weight' },
  { id: 'back-ext', name: 'Back extension', muscle: 'Rug', type: 'reps' },

  // Schouders
  { id: 'ohp', name: 'Overhead press (barbell)', muscle: 'Schouders', type: 'weight' },
  { id: 'db-shoulder', name: 'Schouderdrukken (dumbbells)', muscle: 'Schouders', type: 'weight' },
  { id: 'lateral-raise', name: 'Zijwaarts heffen (lateral raise)', muscle: 'Schouders', type: 'weight' },
  { id: 'face-pull', name: 'Face pulls', muscle: 'Schouders', type: 'weight' },
  { id: 'rear-delt', name: 'Reverse fly', muscle: 'Schouders', type: 'weight' },

  // Armen
  { id: 'db-curl', name: 'Biceps curl (dumbbells)', muscle: 'Biceps', type: 'weight' },
  { id: 'bb-curl', name: 'Biceps curl (barbell)', muscle: 'Biceps', type: 'weight' },
  { id: 'hammer-curl', name: 'Hammer curl', muscle: 'Biceps', type: 'weight' },
  { id: 'pushdown', name: 'Triceps pushdown', muscle: 'Triceps', type: 'weight' },
  { id: 'oh-ext', name: 'Overhead triceps extension', muscle: 'Triceps', type: 'weight' },
  { id: 'skullcrusher', name: 'Skull crushers', muscle: 'Triceps', type: 'weight' },
  { id: 'dips', name: 'Dips', muscle: 'Triceps', type: 'reps' },

  // Benen & billen
  { id: 'squat', name: 'Squat (barbell)', muscle: 'Benen', type: 'weight' },
  { id: 'front-squat', name: 'Front squat', muscle: 'Benen', type: 'weight' },
  { id: 'goblet-squat', name: 'Goblet squat', muscle: 'Benen', type: 'weight' },
  { id: 'leg-press', name: 'Leg press', muscle: 'Benen', type: 'weight' },
  { id: 'lunge', name: 'Lunges', muscle: 'Benen', type: 'weight' },
  { id: 'split-squat', name: 'Bulgarian split squat', muscle: 'Benen', type: 'weight' },
  { id: 'leg-ext', name: 'Leg extension', muscle: 'Benen', type: 'weight' },
  { id: 'leg-curl', name: 'Leg curl', muscle: 'Benen', type: 'weight' },
  { id: 'rdl', name: 'Roemeense deadlift', muscle: 'Benen', type: 'weight' },
  { id: 'calf-raise', name: 'Kuitheffen', muscle: 'Benen', type: 'weight' },
  { id: 'hip-thrust', name: 'Hip thrust', muscle: 'Billen', type: 'weight' },
  { id: 'glute-bridge', name: 'Glute bridge', muscle: 'Billen', type: 'reps' },

  // Buik
  { id: 'plank', name: 'Plank', muscle: 'Buik', type: 'time' },
  { id: 'crunch', name: 'Crunches', muscle: 'Buik', type: 'reps' },
  { id: 'leg-raise', name: 'Hanging leg raise', muscle: 'Buik', type: 'reps' },
  { id: 'russian-twist', name: 'Russian twist', muscle: 'Buik', type: 'reps' },
  { id: 'ab-wheel', name: 'Ab wheel rollout', muscle: 'Buik', type: 'reps' },

  // Cardio
  { id: 'run', name: 'Hardlopen', muscle: 'Cardio', type: 'cardio' },
  { id: 'bike', name: 'Fietsen', muscle: 'Cardio', type: 'cardio' },
  { id: 'rower', name: 'Roeien (ergometer)', muscle: 'Cardio', type: 'cardio' },
  { id: 'walk', name: 'Wandelen', muscle: 'Cardio', type: 'cardio' },
  { id: 'swim', name: 'Zwemmen', muscle: 'Cardio', type: 'cardio' },
  { id: 'elliptical', name: 'Crosstrainer', muscle: 'Cardio', type: 'cardio' },
  { id: 'jump-rope', name: 'Touwtjespringen', muscle: 'Cardio', type: 'time' },
  ...SCHEMA_EXERCISES,
];

/** Startschema's die de gebruiker kan aanpassen of verwijderen. */
export const DEFAULT_TEMPLATES = [
  {
    id: 'tpl-fullbody-a',
    name: 'Full body A',
    exercises: [
      { exId: 'squat', sets: 3, reps: 8 },
      { exId: 'bench', sets: 3, reps: 8 },
      { exId: 'bb-row', sets: 3, reps: 10 },
      { exId: 'plank', sets: 3, reps: 45 },
    ],
  },
  {
    id: 'tpl-fullbody-b',
    name: 'Full body B',
    exercises: [
      { exId: 'deadlift', sets: 3, reps: 5 },
      { exId: 'ohp', sets: 3, reps: 8 },
      { exId: 'lat-pulldown', sets: 3, reps: 10 },
      { exId: 'lunge', sets: 3, reps: 10 },
    ],
  },
  {
    id: 'tpl-push',
    name: 'Push',
    exercises: [
      { exId: 'bench', sets: 4, reps: 8 },
      { exId: 'db-shoulder', sets: 3, reps: 10 },
      { exId: 'incline-bench', sets: 3, reps: 10 },
      { exId: 'lateral-raise', sets: 3, reps: 15 },
      { exId: 'pushdown', sets: 3, reps: 12 },
    ],
  },
  {
    id: 'tpl-pull',
    name: 'Pull',
    exercises: [
      { exId: 'pullup', sets: 3, reps: 8 },
      { exId: 'bb-row', sets: 3, reps: 8 },
      { exId: 'cable-row', sets: 3, reps: 12 },
      { exId: 'face-pull', sets: 3, reps: 15 },
      { exId: 'db-curl', sets: 3, reps: 12 },
    ],
  },
  {
    id: 'tpl-legs',
    name: 'Legs',
    exercises: [
      { exId: 'squat', sets: 4, reps: 6 },
      { exId: 'rdl', sets: 3, reps: 10 },
      { exId: 'leg-press', sets: 3, reps: 12 },
      { exId: 'leg-curl', sets: 3, reps: 12 },
      { exId: 'calf-raise', sets: 4, reps: 12 },
    ],
  },
];
