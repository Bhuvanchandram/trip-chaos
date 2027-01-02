import { describe, expect, it } from 'vitest';
import { games } from './gameCatalog';
import { missionDeck, promptDeck, whiteCardDeck } from './gamePrompts';

describe('playable game content', () => {
  it('provides original prompts for every catalogue game', () => {
    for (const game of games) {
      expect(promptDeck[game.id]?.length, game.id).toBeGreaterThan(0);
      expect(promptDeck[game.id].every((prompt) => prompt.trim().length > 0)).toBe(true);
    }
  });

  it('provides enough unique original answer cards for a hand', () => {
    expect(whiteCardDeck.length).toBeGreaterThanOrEqual(20);
    expect(new Set(whiteCardDeck).size).toBe(whiteCardDeck.length);
  });

  it('provides private missions', () => {
    expect(missionDeck.length).toBeGreaterThanOrEqual(6);
    expect(missionDeck.every((mission) => mission.startsWith('Get ') || mission.startsWith('Make ') || mission.startsWith('Convince ') || mission.startsWith('Start '))).toBe(true);
  });
});
