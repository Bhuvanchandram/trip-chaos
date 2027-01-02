export type GameCategory = 'social' | 'challenge' | 'mystery';

export interface GameDefinition {
  id: string;
  number: string;
  title: string;
  description: string;
  category: GameCategory;
  duration: string;
  players: string;
  accent: string;
}

export const games: GameDefinition[] = [
  { id: 'undercover', number: '01', title: 'Undercover', description: 'One of you has a different secret. Keep a straight face and find the imposter.', category: 'mystery', duration: '10 min', players: 'Any', accent: 'violet' },
  { id: 'most-likely', number: '02', title: 'Most Likely To', description: 'Point fingers, defend your honour, and find out what the group really thinks.', category: 'social', duration: '8 min', players: 'Any', accent: 'orange' },
  { id: 'truth-chaos', number: '03', title: 'Truth or Chaos', description: 'Pick your poison: an awkward truth or a ridiculous group challenge.', category: 'challenge', duration: '10 min', players: 'Any', accent: 'pink' },
  { id: 'friends-fight', number: '04', title: 'Friends Fight', description: 'Predict your friends’ answers. The most convincing guess takes the points.', category: 'social', duration: '8 min', players: 'Any', accent: 'blue' },
  { id: 'secret-mission', number: '05', title: 'Secret Mission', description: 'Get a hidden mission. Complete it without anyone catching on.', category: 'mystery', duration: 'All trip', players: 'Any', accent: 'green' },
  { id: 'chaos-wheel', number: '06', title: 'Chaos Wheel', description: 'Spin the wheel. Whatever it lands on, the whole crew is in.', category: 'challenge', duration: '5 min', players: 'Any', accent: 'yellow' },
  { id: 'cards-against-humanity', number: '07', title: 'Cards Against Humanity', description: 'Complete outrageous prompts with your funniest card. The judge picks the winner.', category: 'social', duration: '15 min+', players: 'Any', accent: 'pink' },
];

export const getGameById = (id: string): GameDefinition | undefined =>
  games.find((game) => game.id === id);
