// Berekening van calorie- en macrodoelen.
//
// - Ruststofwisseling (BMR) via de Mifflin-St Jeor-formule.
// - Dagelijks verbruik (TDEE) = BMR × activiteitsfactor.
// - Doel: afvallen ≈ -550 kcal/dag (~0,5 kg/week), rustig afvallen -275,
//   aankomen/spieropbouw +250 (rustige "lean bulk").
// - Eiwit: 1,6 g/kg lichaamsgewicht (boven ~1,6 g/kg is er gemiddeld weinig extra
//   spiergroei, Morton e.a. 2018); bij afvallen 2,0 g/kg om spiermassa te behouden.
// - Vet: 27 % van de calorieën. Koolhydraten: de rest.

export const ACTIVITY_LEVELS = [
  { value: 1.2, label: 'Zittend', hint: 'Kantoorwerk, weinig beweging' },
  { value: 1.375, label: 'Licht actief', hint: '1–3× per week sporten' },
  { value: 1.55, label: 'Gemiddeld actief', hint: '3–5× per week sporten' },
  { value: 1.725, label: 'Zeer actief', hint: '6–7× per week sporten' },
  { value: 1.9, label: 'Extreem actief', hint: 'Zwaar fysiek werk + sporten' },
];

export const GOALS = [
  { value: 'lose', label: 'Afvallen', hint: '≈ 0,5 kg per week', delta: -550, proteinPerKg: 2.0 },
  { value: 'lose-slow', label: 'Rustig afvallen', hint: '≈ 0,25 kg per week', delta: -275, proteinPerKg: 2.0 },
  { value: 'maintain', label: 'Op gewicht blijven', hint: 'Fit worden, gewicht gelijk', delta: 0, proteinPerKg: 1.6 },
  { value: 'gain', label: 'Spiermassa opbouwen', hint: 'Lichte overschot', delta: 250, proteinPerKg: 1.6 },
];

export function age(profile) {
  return Math.max(14, new Date().getFullYear() - (profile.birthYear || 1995));
}

export function bmr(profile, weightKg) {
  const base = 10 * weightKg + 6.25 * profile.heightCm - 5 * age(profile);
  return profile.sex === 'v' ? base - 161 : base + 5;
}

export function tdee(profile, weightKg) {
  return bmr(profile, weightKg) * (profile.activity || 1.55);
}

export function computeTargets(profile, weightKg) {
  const goal = GOALS.find((g) => g.value === profile.goal) || GOALS[2];
  const maintenance = tdee(profile, weightKg);
  const floor = profile.sex === 'v' ? 1200 : 1500;
  let kcal = Math.max(floor, maintenance + goal.delta);
  kcal = Math.round(kcal / 10) * 10;

  const p = Math.round(weightKg * goal.proteinPerKg);
  const f = Math.round((kcal * 0.27) / 9);
  const c = Math.max(0, Math.round((kcal - p * 4 - f * 9) / 4));
  const waterMl = Math.round((weightKg * 35) / 250) * 250;

  return {
    kcal,
    p,
    c,
    f,
    waterMl: Math.min(4000, Math.max(1500, waterMl)),
    bmr: Math.round(bmr(profile, weightKg)),
    tdee: Math.round(maintenance),
  };
}

export function bmi(weightKg, heightCm) {
  const m = heightCm / 100;
  return weightKg / (m * m);
}
