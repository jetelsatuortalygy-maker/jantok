import { Controller, Get, Header, Query } from '@nestjs/common';
import { Public } from '../../common/auth-context.js';
import { PublicCatalogService } from './public-catalog.service.js';

@Controller('public')
export class PublicCatalogController {
  constructor(private readonly catalog: PublicCatalogService) {}

  @Public()
  @Get('catalog')
  @Header('Cache-Control', 'public, max-age=300')
  get(@Query('locale') locale?: string) {
    return this.catalog.catalog(locale);
  }
}
