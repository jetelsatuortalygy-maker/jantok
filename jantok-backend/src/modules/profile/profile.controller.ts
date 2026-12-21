import {
  Body,
  Controller,
  Delete,
  Get,
  Header,
  Patch,
  Post,
  StreamableFile,
  UploadedFile,
  UseInterceptors,
} from '@nestjs/common';
import { FileInterceptor } from '@nestjs/platform-express';
import { CurrentAuth, type AuthContext } from '../../common/auth-context.js';
import {
  PHOTO_LIMIT_BYTES,
  type UploadedPhoto,
} from '../../common/photo-storage.js';
import { UpdateProfileDto } from './profile.dto.js';
import { ProfileService } from './profile.service.js';

@Controller('profile')
export class ProfileController {
  constructor(private readonly profile: ProfileService) {}

  @Get() get(@CurrentAuth() auth: AuthContext) {
    return this.profile.get(auth.userId);
  }

  @Patch() update(
    @CurrentAuth() auth: AuthContext,
    @Body() dto: UpdateProfileDto,
  ) {
    return this.profile.update(auth.userId, dto);
  }

  @Post('avatar')
  @UseInterceptors(
    FileInterceptor('file', { limits: { fileSize: PHOTO_LIMIT_BYTES } }),
  )
  upload(
    @CurrentAuth() auth: AuthContext,
    @UploadedFile() file?: UploadedPhoto,
  ) {
    return this.profile.setAvatar(auth.userId, file);
  }

  @Delete('avatar') remove(@CurrentAuth() auth: AuthContext) {
    return this.profile.removeAvatar(auth.userId);
  }

  @Get('avatar')
  @Header('Cache-Control', 'private, no-store')
  async avatar(@CurrentAuth() auth: AuthContext) {
    const photo = await this.profile.avatar(auth.userId);
    return new StreamableFile(photo.body, { type: photo.contentType });
  }
}
