// Basisproducten met gemiddelde voedingswaarden per 100 g (of 100 ml).
// Waarden zijn afgerond en gebaseerd op gangbare etiketten / voedingstabellen.
// Koolhydraten volgens Europese etiketten (zonder vezels).
// Voor merkproducten gebruik je de zoekfunctie of de barcodescanner (Open Food Facts).
//
// Formaat: [id, naam, emoji, kcal, eiwit, koolhydraten, vet, portie-label, portie-gram]

const RAW = [
  // Ontbijt & brood
  ['havermout', 'Havermout', '🥣', 375, 13, 60, 7, '1 portie', 40],
  ['muesli', 'Muesli', '🥣', 365, 10, 62, 6, '1 portie', 45],
  ['cornflakes', 'Cornflakes', '🥣', 380, 7, 84, 0.9, '1 portie', 30],
  ['volkorenbrood', 'Volkorenbrood', '🍞', 225, 10, 37, 3, '1 snee', 35],
  ['bruinbrood', 'Bruinbrood', '🍞', 235, 9.5, 40, 3, '1 snee', 35],
  ['witbrood', 'Witbrood', '🍞', 250, 8.5, 47, 2.5, '1 snee', 35],
  ['rijstwafel', 'Rijstwafel', '🍘', 380, 8, 80, 2.8, '1 stuk', 8],
  ['ei', 'Ei (gekookt)', '🥚', 145, 12.5, 0.7, 10, '1 ei', 55],
  ['pindakaas', 'Pindakaas', '🥜', 620, 25, 13, 50, '1 eetlepel', 15],
  ['jam', 'Jam', '🍓', 250, 0.4, 60, 0.1, '1 portie', 15],
  ['honing', 'Honing', '🍯', 304, 0.3, 82, 0, '1 theelepel', 7],
  ['hagelslag', 'Hagelslag (puur)', '🍫', 470, 5, 70, 19, '1 portie', 15],

  // Zuivel
  ['halfvolle-melk', 'Halfvolle melk', '🥛', 46, 3.5, 4.8, 1.5, '1 glas', 200],
  ['magere-kwark', 'Magere kwark', '🥛', 57, 10, 3.6, 0.2, '1 portie', 150],
  ['skyr', 'Skyr naturel', '🥛', 63, 11, 4, 0.2, '1 portie', 150],
  ['yoghurt', 'Halfvolle yoghurt', '🥛', 47, 4, 4.5, 1.5, '1 schaaltje', 150],
  ['kaas-48', 'Kaas jong belegen 48+', '🧀', 360, 24, 0, 29, '1 plak', 20],
  ['kaas-30', 'Kaas 30+', '🧀', 275, 30, 0, 17, '1 plak', 20],

  // Vlees, vis & vega
  ['kipfilet-rauw', 'Kipfilet (rauw)', '🍗', 110, 23.5, 0, 1.5, '1 filet', 150],
  ['kipfilet-bereid', 'Kipfilet (gebakken)', '🍗', 160, 30, 0, 4, '1 portie', 120],
  ['gehakt-mager', 'Rundergehakt mager (rauw)', '🥩', 180, 20, 0, 11, '1 portie', 125],
  ['gehakt-hoh', 'Half-om-half gehakt (rauw)', '🥩', 240, 18, 0, 19, '1 portie', 125],
  ['zalm', 'Zalm (rauw)', '🐟', 205, 20, 0, 13.5, '1 moot', 125],
  ['tonijn', 'Tonijn in water (uitgelekt)', '🐟', 110, 25, 0, 1, '1 blikje', 120],
  ['ham', 'Achterham (beleg)', '🥓', 110, 19, 1, 3.5, '1 plak', 15],
  ['kipbeleg', 'Kipfilet (beleg)', '🍗', 100, 21, 1, 1.5, '1 plak', 15],
  ['tofu', 'Tofu naturel', '🧈', 120, 12.5, 1.5, 7, '1 portie', 100],
  ['kidneybonen', 'Kidneybonen (uitgelekt)', '🫘', 100, 7, 13, 0.5, '1 portie', 100],
  ['linzen', 'Linzen (gekookt)', '🫘', 105, 9, 12, 0.4, '1 portie', 100],
  ['whey', 'Whey proteïne', '💪', 380, 75, 8, 6, '1 schep', 30],

  // Koolhydraten
  ['rijst-wit', 'Witte rijst (gekookt)', '🍚', 130, 2.7, 28, 0.3, '1 portie', 180],
  ['rijst-zv', 'Zilvervliesrijst (gekookt)', '🍚', 120, 2.7, 25, 1, '1 portie', 180],
  ['pasta', 'Pasta (gekookt)', '🍝', 155, 5.5, 30, 0.9, '1 portie', 200],
  ['pasta-vk', 'Volkorenpasta (gekookt)', '🍝', 150, 6, 29, 1.7, '1 portie', 200],
  ['aardappel', 'Aardappelen (gekookt)', '🥔', 85, 2, 19, 0.1, '1 portie', 200],
  ['zoete-aardappel', 'Zoete aardappel (gekookt)', '🍠', 80, 1.5, 18, 0.1, '1 portie', 200],
  ['friet', 'Friet', '🍟', 300, 3.5, 38, 15, '1 portie', 150],
  ['pizza', 'Pizza margherita', '🍕', 250, 10, 30, 9, '½ pizza', 175],

  // Groente & fruit
  ['banaan', 'Banaan', '🍌', 89, 1.1, 21, 0.3, '1 stuk', 120],
  ['appel', 'Appel', '🍎', 52, 0.3, 12, 0.2, '1 stuk', 150],
  ['sinaasappel', 'Sinaasappel', '🍊', 47, 0.9, 10, 0.1, '1 stuk', 130],
  ['blauwe-bessen', 'Blauwe bessen', '🫐', 57, 0.7, 12, 0.3, '1 bakje', 125],
  ['aardbeien', 'Aardbeien', '🍓', 32, 0.7, 6, 0.3, '1 portie', 150],
  ['avocado', 'Avocado', '🥑', 160, 2, 2, 15, '½ avocado', 70],
  ['broccoli', 'Broccoli (gekookt)', '🥦', 35, 2.4, 4, 0.4, '1 portie', 150],
  ['spinazie', 'Spinazie', '🥬', 23, 2.9, 1.4, 0.4, '1 portie', 150],
  ['tomaat', 'Tomaat', '🍅', 18, 0.9, 2.6, 0.2, '1 stuk', 100],
  ['komkommer', 'Komkommer', '🥒', 15, 0.7, 2.6, 0.1, '½ komkommer', 150],
  ['paprika', 'Paprika', '🫑', 31, 1, 5, 0.3, '1 stuk', 150],
  ['wortel', 'Wortel', '🥕', 41, 0.9, 7, 0.2, '1 portie', 100],

  // Noten, vetten & sauzen
  ['amandelen', 'Amandelen', '🌰', 600, 21, 7, 52, '1 handje', 25],
  ['walnoten', 'Walnoten', '🌰', 680, 15, 7, 65, '1 handje', 25],
  ['olijfolie', 'Olijfolie', '🫒', 884, 0, 0, 100, '1 eetlepel', 13],
  ['roomboter', 'Roomboter', '🧈', 740, 0.6, 0.6, 82, '1 portie', 10],
  ['mayonaise', 'Mayonaise', '🥫', 720, 1, 1.5, 79, '1 eetlepel', 15],

  // Snacks & drinken
  ['pure-chocolade', 'Pure chocolade 70%', '🍫', 580, 8, 34, 42, '2 blokjes', 20],
  ['chips', 'Chips naturel', '🥔', 540, 6, 50, 34, '1 handje', 25],
  ['cola', 'Cola', '🥤', 42, 0, 10.6, 0, '1 blikje', 330],
  ['cola-zero', 'Cola zero', '🥤', 0.3, 0, 0, 0, '1 blikje', 330],
  ['jus', 'Sinaasappelsap', '🧃', 45, 0.7, 10, 0.2, '1 glas', 200],
  ['bier', 'Bier (pils)', '🍺', 41, 0.4, 3, 0, '1 glas', 250],
  ['wijn', 'Wijn (rood)', '🍷', 85, 0.1, 2.6, 0, '1 glas', 125],
];

export const BASE_FOODS = RAW.map(([id, name, emoji, kcal, p, c, f, servingLabel, servingG]) => ({
  id: 'basis:' + id,
  name,
  emoji,
  per100: { kcal, p, c, f },
  serving: { label: servingLabel, g: servingG },
  source: 'basis',
}));
