import { describe, expect, it } from 'vitest';
import { photoExtension } from './photo-storage.js';

const file = (mimetype: string, bytes: number[], size = 100) => ({
  buffer: Buffer.concat([Buffer.from(bytes), Buffer.alloc(20)]),
  mimetype,
  size,
  originalname: 'photo',
});

describe('photoExtension', () => {
  it('accepts a photo whose bytes match its type', () => {
    expect(photoExtension(file('image/jpeg', [0xff, 0xd8, 0xff]))).toBe('jpg');
  });
  it('rejects a missing file, a disguised file, another type and a large file', () => {
    expect(() => photoExtension()).toThrow('photo attachment is required');
    for (const bad of [
      file('image/png', [0xff, 0xd8, 0xff]),
      file('image/svg+xml', [0x3c, 0x73, 0x76, 0x67]),
      file('image/jpeg', [0xff, 0xd8, 0xff], 5_000_001),
    ])
      expect(() => photoExtension(bad)).toThrow('Only JPEG, PNG or WebP');
  });
});
