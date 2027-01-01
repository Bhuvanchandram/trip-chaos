import { describe, expect, it } from 'vitest';
import { games, getGameById } from './gameCatalog';

describe('game catalog', () => {
  it('contains six unique games for the v1 launch', () => {
    expect(games).toHaveLength(6);
    expect(new Set(games.map((game) => game.id)).size).toBe(6);
  });

  it('supports lookup by game id', () => {
    expect(getGameById('undercover')?.title).toBe('Undercover');
    expect(getGameById('unknown')).toBeUndefined();
  });

  it('defines a valid player range for every game', () => {
    expect(games.every((game) => game.players === '4–6')).toBe(true);
  });
});