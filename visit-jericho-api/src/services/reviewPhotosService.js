const crypto = require('crypto');
const path = require('path');
const multer = require('multer');

const REVIEWS_BUCKET =
  process.env.SUPABASE_REVIEWS_BUCKET || 'reviews';

const allowedMimeTypes = new Set([
  'image/jpeg',
  'image/jpg',
  'image/png',
  'image/webp',
]);

// نخزن الصورة مؤقتًا في الذاكرة، وليس داخل uploads على اللابتوب.
const upload = multer({
  storage: multer.memoryStorage(),

  limits: {
    fileSize: 5 * 1024 * 1024,
    files: 3,
  },

  fileFilter: (_req, file, cb) => {
    if (allowedMimeTypes.has(file.mimetype)) {
      cb(null, true);
      return;
    }

    cb(
      new Error(
        'Only JPEG, PNG, and WebP images are allowed',
      ),
    );
  },
});

function getImageExtension(file) {
  const originalExtension = path
    .extname(file.originalname || '')
    .toLowerCase();

  if (
    ['.jpg', '.jpeg', '.png', '.webp'].includes(
      originalExtension,
    )
  ) {
    return originalExtension;
  }

  if (file.mimetype === 'image/png') {
    return '.png';
  }

  if (file.mimetype === 'image/webp') {
    return '.webp';
  }

  return '.jpg';
}

async function uploadReviewPhoto(
  supabaseAdmin,
  file,
) {
  if (!supabaseAdmin) {
    throw new Error(
      'Supabase service is unavailable',
    );
  }

  if (!file?.buffer) {
    throw new Error(
      'Review image file is missing',
    );
  }

  const extension = getImageExtension(file);

  const fileName =
    `${Date.now()}-` +
    `${crypto.randomBytes(12).toString('hex')}` +
    `${extension}`;

  // الصورة ستظهر داخل Bucket reviews في مجلد photos.
  const objectPath = `photos/${fileName}`;

  const { error: uploadError } =
    await supabaseAdmin.storage
      .from(REVIEWS_BUCKET)
      .upload(objectPath, file.buffer, {
        contentType: file.mimetype,
        cacheControl: '3600',
        upsert: false,
      });

  if (uploadError) {
    throw new Error(
      `Could not upload review photo: ${uploadError.message}`,
    );
  }

  const { data } = supabaseAdmin.storage
    .from(REVIEWS_BUCKET)
    .getPublicUrl(objectPath);

  if (!data?.publicUrl) {
    throw new Error(
      'Could not create review photo URL',
    );
  }

  return data.publicUrl;
}

async function publicPhotoUrls(
  supabaseAdmin,
  files = [],
) {
  const urls = [];

  for (const file of files) {
    const url = await uploadReviewPhoto(
      supabaseAdmin,
      file,
    );

    urls.push(url);
  }

  return urls;
}

function normalizePhotoUrls(body = {}) {
  const raw =
    body.photoUrls ?? body.photo_urls;

  if (!raw) {
    return [];
  }

  if (Array.isArray(raw)) {
    return raw
      .map((url) => String(url).trim())
      .filter(Boolean)
      .slice(0, 3);
  }

  if (typeof raw === 'string') {
    try {
      const parsed = JSON.parse(raw);

      if (Array.isArray(parsed)) {
        return parsed
          .map((url) => String(url).trim())
          .filter(Boolean)
          .slice(0, 3);
      }
    } catch (_) {
      return raw
        .split(',')
        .map((url) => url.trim())
        .filter(Boolean)
        .slice(0, 3);
    }
  }

  return [];
}

module.exports = {
  upload,
  publicPhotoUrls,
  normalizePhotoUrls,
};