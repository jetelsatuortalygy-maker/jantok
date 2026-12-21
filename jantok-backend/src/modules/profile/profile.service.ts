import { Injectable, Logger, NotFoundException } from '@nestjs/common';
import {
  deletePhoto,
  readPhoto,
  storePhoto,
  type UploadedPhoto,
} from '../../common/photo-storage.js';
import { PrismaService } from '../../database/prisma.service.js';
import type { UpdateProfileDto } from './profile.dto.js';

const fields = {
  firstName: true,
  lastName: true,
  phone: true,
  locale: true,
  avatarKey: true,
} as const;

type ProfileRow = {
  firstName: string;
  lastName: string;
  phone: string;
  locale: string;
  avatarKey: string | null;
};

/** The storage key stays private; its last part only marks the photo version. */
const present = ({ avatarKey, ...profile }: ProfileRow) => ({
  ...profile,
  avatarVersion: avatarKey?.split('/').at(-1)?.split('.')[0] ?? null,
});

@Injectable()
export class ProfileService {
  private readonly logger = new Logger(ProfileService.name);
  constructor(private readonly prisma: PrismaService) {}

  private async row(userId: string) {
    const user = await this.prisma.user.findFirst({
      where: { id: userId, deletedAt: null },
      select: fields,
    });
    if (!user) throw new NotFoundException('User not found');
    return user;
  }

  async get(userId: string) {
    return present(await this.row(userId));
  }

  async update(userId: string, dto: UpdateProfileDto) {
    await this.row(userId);
    return present(
      await this.prisma.user.update({
        where: { id: userId },
        data: {
          firstName: dto.firstName?.trim() || undefined,
          lastName: dto.lastName?.trim() || undefined,
          locale: dto.locale,
        },
        select: fields,
      }),
    );
  }

  async setAvatar(userId: string, file?: UploadedPhoto) {
    const previous = (await this.row(userId)).avatarKey;
    const avatarKey = await storePhoto('avatars', userId, file);
    const user = await this.prisma.user.update({
      where: { id: userId },
      data: { avatarKey },
      select: fields,
    });
    await this.discard(previous);
    return present(user);
  }

  async removeAvatar(userId: string) {
    const previous = (await this.row(userId)).avatarKey;
    const user = await this.prisma.user.update({
      where: { id: userId },
      data: { avatarKey: null },
      select: fields,
    });
    await this.discard(previous);
    return present(user);
  }

  async avatar(userId: string) {
    const { avatarKey } = await this.row(userId);
    if (!avatarKey)
      throw new NotFoundException({
        code: 'AVATAR_NOT_FOUND',
        message: 'Profile photo is not set',
      });
    return readPhoto(avatarKey);
  }

  /** The profile no longer points to the old file, so a failed delete is not fatal. */
  private async discard(objectKey: string | null) {
    if (!objectKey) return;
    try {
      await deletePhoto(objectKey);
    } catch (error) {
      this.logger.warn(
        `Old profile photo was not deleted: ${(error as Error).message}`,
      );
    }
  }
}
