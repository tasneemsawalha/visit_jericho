const path = require('path');
const multer = require('multer');
const supabase = require('../config/supabase');

const BUCKET_NAME = 'landmark-current-images';

const storage = multer.memoryStorage();

const upload = multer({
  storage,
  limits: { fileSize: 8 * 1024 * 1024, files: 6 },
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

function createStoragePath(file) {
  const ext = safeExtension(file);
  const randomPart = Math.random().toString(36).slice(2, 10);
  return `landmarks/${Date.now()}-${randomPart}${ext}`;
}

async function uploadFileToSupabase(file) {
  if (!file?.buffer) {
    throw new Error('Image file buffer is missing');
  }

  const storagePath = createStoragePath(file);

  const { error: uploadError } = await supabase.storage
    .from(BUCKET_NAME)
    .upload(storagePath, file.buffer, {
      contentType: file.mimetype || 'image/jpeg',
      cacheControl: '3600',
      upsert: false,
    });

  if (uploadError) {
    throw new Error(`Could not upload image to Supabase: ${uploadError.message}`);
  }

  const { data } = supabase.storage
    .from(BUCKET_NAME)
    .getPublicUrl(storagePath);

  const publicUrl = data?.publicUrl;

  if (!publicUrl) {
    await supabase.storage.from(BUCKET_NAME).remove([storagePath]);
    throw new Error('Could not create a public URL for the uploaded image');
  }

  return { url: publicUrl, storagePath };
}

async function uploadFilesToSupabase(files = []) {
  const uploaded = [];

  try {
    for (const file of files) {
      uploaded.push(await uploadFileToSupabase(file));
    }
    return uploaded;
  } catch (error) {
    if (uploaded.length) {
      await supabase.storage
        .from(BUCKET_NAME)
        .remove(uploaded.map((item) => item.storagePath));
    }
    throw error;
  }
}

module.exports = {
  upload,
  uploadFileToSupabase,
  uploadFilesToSupabase,
};
