const crypto = require('crypto');
const path = require('path');
const multer = require('multer');

const supabase = require('../config/supabase');

const BUCKET_NAME =
  'vendor-verification-documents';

const MAX_FILE_SIZE =
  5 * 1024 * 1024;

const ALLOWED_MIME_TYPES = new Set([
  'image/jpeg',
  'image/png',
  'image/webp',
  'application/pdf',
]);

const storage = multer.memoryStorage();

/*
 * Multer middleware used by the vendor
 * verification documents endpoint.
 *
 * Expected fields:
 * - identityDocument
 * - businessLicense
 */
const uploadVendorVerificationDocuments =
  multer({
    storage,

    limits: {
      fileSize: MAX_FILE_SIZE,
      files: 2,
    },

    fileFilter: (_req, file, callback) => {
      const mimeType = String(
        file?.mimetype || '',
      ).toLowerCase();

      if (!ALLOWED_MIME_TYPES.has(mimeType)) {
        return callback(
          new Error(
            'Only JPEG, PNG, WebP, and PDF files are allowed',
          ),
        );
      }

      return callback(null, true);
    },
  }).fields([
    {
      name: 'identityDocument',
      maxCount: 1,
    },
    {
      name: 'businessLicense',
      maxCount: 1,
    },
  ]);

function extensionForFile(file) {
  const mimeType = String(
    file?.mimetype || '',
  ).toLowerCase();

  switch (mimeType) {
    case 'image/png':
      return '.png';

    case 'image/webp':
      return '.webp';

    case 'application/pdf':
      return '.pdf';

    case 'image/jpeg':
    default:
      return '.jpg';
  }
}

function hasExpectedSignature(file) {
  const buffer = file?.buffer;

  if (
    !Buffer.isBuffer(buffer) ||
    buffer.length < 4
  ) {
    return false;
  }

  const mimeType = String(
    file.mimetype || '',
  ).toLowerCase();

  if (mimeType === 'image/jpeg') {
    return (
      buffer[0] === 0xff &&
      buffer[1] === 0xd8 &&
      buffer[2] === 0xff
    );
  }

  if (mimeType === 'image/png') {
    return (
      buffer[0] === 0x89 &&
      buffer[1] === 0x50 &&
      buffer[2] === 0x4e &&
      buffer[3] === 0x47
    );
  }

  if (mimeType === 'image/webp') {
    return (
      buffer.length >= 12 &&
      buffer.subarray(0, 4).toString() ===
        'RIFF' &&
      buffer.subarray(8, 12).toString() ===
        'WEBP'
    );
  }

  if (mimeType === 'application/pdf') {
    return (
      buffer
        .subarray(0, 5)
        .toString() === '%PDF-'
    );
  }

  return false;
}

function sanitizeShopId(shopId) {
  const value = String(
    shopId || '',
  ).trim();

  if (!value) {
    throw new Error(
      'Shop ID is required for document upload',
    );
  }

  return value.replace(
    /[^a-zA-Z0-9_-]/g,
    '-',
  );
}

function createStoragePath(
  file,
  shopId,
  documentType,
) {
  const safeShopId =
    sanitizeShopId(shopId);

  const folder =
    documentType === 'identity'
      ? 'identity'
      : 'license';

  const extension =
    extensionForFile(file);

  const uniqueName =
    `${Date.now()}-${crypto.randomUUID()}`;

  return (
    `${safeShopId}/` +
    `${folder}/` +
    `${uniqueName}${extension}`
  );
}

async function uploadPrivateDocument({
  file,
  shopId,
  documentType,
}) {
  if (!file?.buffer) {
    throw new Error(
      'Document file is missing',
    );
  }

  if (!hasExpectedSignature(file)) {
    throw new Error(
      'The uploaded file content does not match its declared type',
    );
  }

  const storagePath =
    createStoragePath(
      file,
      shopId,
      documentType,
    );

  const {
    error: uploadError,
  } = await supabase.storage
    .from(BUCKET_NAME)
    .upload(
      storagePath,
      file.buffer,
      {
        contentType:
          file.mimetype ||
          'application/octet-stream',

        cacheControl: '3600',
        upsert: false,
      },
    );

  if (uploadError) {
    throw new Error(
      `Could not upload vendor verification document: ${uploadError.message}`,
    );
  }

  /*
   * We return only the private storage path.
   * We do NOT create or store a public URL.
   */
  return {
    storagePath,
  };
}

async function removePrivateDocuments(
  storagePaths,
) {
  const paths = (
    Array.isArray(storagePaths)
      ? storagePaths
      : [storagePaths]
  ).filter(Boolean);

  if (paths.length === 0) {
    return;
  }

  const {
    error,
  } = await supabase.storage
    .from(BUCKET_NAME)
    .remove(paths);

  if (error) {
    throw new Error(
      `Could not remove old vendor verification document: ${error.message}`,
    );
  }
}

async function createSignedDocumentUrl(
  storagePath,
  expiresInSeconds = 300,
) {
  if (!storagePath) {
    return null;
  }

  const {
    data,
    error,
  } = await supabase.storage
    .from(BUCKET_NAME)
    .createSignedUrl(
      storagePath,
      expiresInSeconds,
    );

  if (error) {
    throw new Error(
      `Could not create a temporary document URL: ${error.message}`,
    );
  }

  return data?.signedUrl || null;
}

module.exports = {
  BUCKET_NAME,
  uploadVendorVerificationDocuments,
  uploadPrivateDocument,
  removePrivateDocuments,
  createSignedDocumentUrl,
};