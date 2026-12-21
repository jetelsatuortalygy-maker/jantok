import { UnprocessableEntityException } from '@nestjs/common';
import {
  DeleteObjectCommand,
  GetObjectCommand,
  PutObjectCommand,
  S3Client,
} from '@aws-sdk/client-s3';
import { randomUUID } from 'node:crypto';

export type UploadedPhoto = {
  buffer: Buffer;
  mimetype: string;
  size: number;
  originalname: string;
};

export const PHOTO_LIMIT_BYTES = 5_000_000;
const EXTENSIONS: Record<string, string> = {
  'image/jpeg': 'jpg',
  'image/png': 'png',
  'image/webp': 'webp',
};

function matchesSignature(contentType: string, value: Buffer) {
  if (contentType === 'image/jpeg')
    return value[0] === 0xff && value[1] === 0xd8 && value[2] === 0xff;
  if (contentType === 'image/png')
    return value
      .subarray(0, 8)
      .equals(Buffer.from([0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0x1a, 0x0a]));
  return (
    value.subarray(0, 4).toString('ascii') === 'RIFF' &&
    value.subarray(8, 12).toString('ascii') === 'WEBP'
  );
}

/** Checks the declared type against the file bytes and returns the extension. */
export function photoExtension(file?: UploadedPhoto) {
  if (!file)
    throw new UnprocessableEntityException({
      code: 'ATTACHMENT_REQUIRED',
      message: 'A photo attachment is required',
    });
  const extension = EXTENSIONS[file.mimetype];
  if (
    !extension ||
    file.size > PHOTO_LIMIT_BYTES ||
    file.size < 12 ||
    !matchesSignature(file.mimetype, file.buffer)
  )
    throw new UnprocessableEntityException({
      code: 'ATTACHMENT_INVALID',
      message: 'Only JPEG, PNG or WebP photos up to 5 MB are accepted',
    });
  return extension;
}

async function withStorage<T>(action: (client: S3Client) => Promise<T>) {
  const endpoint = process.env.S3_ENDPOINT;
  const accessKeyId = process.env.S3_ACCESS_KEY_ID;
  const secretAccessKey = process.env.S3_SECRET_ACCESS_KEY;
  if (!endpoint || !accessKeyId || !secretAccessKey || !process.env.S3_BUCKET)
    throw new UnprocessableEntityException({
      code: 'ATTACHMENT_STORAGE_UNAVAILABLE',
      message: 'Photo storage is not configured',
    });
  const client = new S3Client({
    endpoint,
    region: process.env.S3_REGION ?? 'us-east-1',
    forcePathStyle: true,
    credentials: { accessKeyId, secretAccessKey },
  });
  try {
    return await action(client);
  } finally {
    client.destroy();
  }
}

export async function storePhoto(
  folder: string,
  ownerId: string,
  file?: UploadedPhoto,
) {
  const extension = photoExtension(file);
  const photo = file!;
  const objectKey = `${folder}/${ownerId}/${randomUUID()}.${extension}`;
  await withStorage((client) =>
    client.send(
      new PutObjectCommand({
        Bucket: process.env.S3_BUCKET!,
        Key: objectKey,
        Body: photo.buffer,
        ContentType: photo.mimetype,
        ContentLength: photo.size,
        Metadata: { owner: ownerId },
      }),
    ),
  );
  return objectKey;
}

export function readPhoto(objectKey: string) {
  return withStorage(async (client) => {
    const object = await client.send(
      new GetObjectCommand({ Bucket: process.env.S3_BUCKET!, Key: objectKey }),
    );
    return {
      contentType: object.ContentType ?? 'application/octet-stream',
      body: Buffer.from(await object.Body!.transformToByteArray()),
    };
  });
}

export function deletePhoto(objectKey: string) {
  return withStorage((client) =>
    client.send(
      new DeleteObjectCommand({
        Bucket: process.env.S3_BUCKET!,
        Key: objectKey,
      }),
    ),
  );
}
