import { describe, expect, it } from 'vitest';
import { games, getGameById } from './gameCatalog';

describe('game catalog', () => {
  it('contains seven unique games for the v1 launch', () => {
    expect(games).toHaveLength(7);
    expect(new Set(games.map((game) => game.id)).size).toBe(7);
  });

  it('supports lookup by game id', () => {
    expect(getGameById('undercover')?.title).toBe('Undercover');
    expect(getGameById('cards-against-humanity')?.title).toBe('Cards Against Humanity');
    expect(getGameById('unknown')).toBeUndefined();
  });

  it('allows any player count for every game', () => {
    expect(games.every((game) => game.players === 'Any')).toBe(true);
  });
});
