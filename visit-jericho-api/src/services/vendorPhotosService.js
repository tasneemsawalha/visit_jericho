const path = require('path');
const multer = require('multer');
const supabase = require('../config/supabase');

const BUCKET_NAME = 'vendors';

const storage = multer.memoryStorage();

const upload = multer({
  storage,
  limits: { fileSize: 5 * 1024 * 1024, files: 1 },
  fileFilter: (_req, file, cb) => {
    if (/^image\/(jpeg|jpg|png|webp)$/i.test(file.mimetype)) {
      cb(null, true);
    } else {
      cb(new Error('Only JPEG, PNG, and WebP images are allowed'));
    }
  },
});

function safeExtension(file) {
  const originalExt = path.extname(file.originalname || '').toLowerCase();

  if (['.jpg', '.jpeg', '.png', '.webp'].includes(originalExt)) {
    return originalExt === '.jpeg' ? '.jpg' : originalExt;
  }

  switch ((file.mimetype || '').toLowerCase()) {
    case 'image/png':
      return '.png';
    case 'image/webp':
      return '.webp';
    default:
      return '.jpg';
  }
}

function createStoragePath(file, shopId) {
  const ext = safeExtension(file);
  const safeShopId = String(shopId || 'shop')
    .trim()
    .replace(/[^a-zA-Z0-9_-]+/g, '-');

  return `shops/${safeShopId}/${Date.now()}-${Math.random()
    .toString(36)
    .slice(2, 10)}${ext}`;
}

async function uploadVendorImageToSupabase(file, shopId) {
  if (!file?.buffer) {
    throw new Error('Vendor image buffer is missing');
  }

  const storagePath = createStoragePath(file, shopId);

  const { error: uploadError } = await supabase.storage
    .from(BUCKET_NAME)
    .upload(storagePath, file.buffer, {
      contentType: file.mimetype || 'image/jpeg',
      cacheControl: '3600',
      upsert: false,
    });

  if (uploadError) {
    throw new Error(
      `Could not upload vendor image to Supabase: ${uploadError.message}`,
    );
  }

  const { data } = supabase.storage
    .from(BUCKET_NAME)
    .getPublicUrl(storagePath);

  const publicUrl = data?.publicUrl;

  if (!publicUrl) {
    await supabase.storage.from(BUCKET_NAME).remove([storagePath]);
    throw new Error('Could not create a public vendor image URL');
  }

  return {
    url: publicUrl,
    storagePath,
  };
}

module.exports = {
  upload,
  uploadVendorImageToSupabase,
};
