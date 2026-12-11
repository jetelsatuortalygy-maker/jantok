import { describe, expect, it } from 'vitest';
import { hashPassword, verifyPassword } from './password.js';

describe('password hashing', () => {
  it('accepts only the password used to create the hash', async () => {
    const stored = await hashPassword('Jantok123!');

    expect(stored).not.toContain('Jantok123!');
    await expect(verifyPassword('Jantok123!', stored)).resolves.toBe(true);
    await expect(verifyPassword('WrongPassword!', stored)).resolves.toBe(false);
  });

  it('rejects malformed hashes', async () => {
    await expect(verifyPassword('Jantok123!', 'invalid')).resolves.toBe(false);
  });
});
