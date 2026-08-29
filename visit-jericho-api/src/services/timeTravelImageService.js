const OpenAI = require('openai');

const supabase = require('../config/supabase');

const openai = new OpenAI({
  apiKey: process.env.OPENAI_API_KEY,
});

const BUCKET_NAME = 'time-travel-images';

function sanitizeFileName(value) {
  return String(value || 'landmark')
    .toLowerCase()
    .trim()
    .replace(/[^a-z0-9-_]+/g, '-')
    .replace(/-+/g, '-')
    .replace(/^-|-$/g, '');
}

function buildHistoricalPrompt({
  landmarkName,
  periodLabel,
  historicalContext,
}) {
  return `
Create a realistic educational historical reconstruction of
"${landmarkName}" in its destination city during the "${periodLabel}".

Historical context:
${historicalContext}

Requirements:
- Produce a wide landscape image suitable for a mobile before-and-after comparison.
- Use historically plausible architecture, construction materials, vegetation, clothing, and lighting.
- Preserve the archaeological identity of the landmark.
- Match the documented landscape, architecture, and environment of the landmark's destination where appropriate.
- Do not include modern buildings, cars, electricity poles, modern signs, logos, watermarks, or captions.
- Do not add fantasy structures.
- The result must be an interpretive educational reconstruction, not a claim of an authenticated historical photograph.
`.trim();
}

async function findExistingImage({
  landmarkSlug,
  periodLabel,
}) {
  const { data, error } = await supabase
    .from('landmark_time_travel_images')
    .select('*')
    .eq('landmark_slug', landmarkSlug)
    .eq('period_label', periodLabel)
    .maybeSingle();

  if (error) {
    throw new Error(
      `Failed to search for an existing image: ${error.message}`
    );
  }

  return data;
}

async function generateImage({
  landmarkName,
  periodLabel,
  historicalContext,
}) {
  if (!process.env.OPENAI_API_KEY) {
    throw new Error(
      'OPENAI_API_KEY is missing from the backend .env file.'
    );
  }

  const prompt = buildHistoricalPrompt({
    landmarkName,
    periodLabel,
    historicalContext,
  });

  const response = await openai.images.generate({
    model:
      process.env.OPENAI_IMAGE_MODEL ||
      'gpt-image-1',
    prompt,
    size: '1536x1024',
    quality: 'medium',
  });

  const generatedImage = response.data?.[0];

  if (!generatedImage?.b64_json) {
    throw new Error(
      'OpenAI did not return image data.'
    );
  }

  return {
    buffer: Buffer.from(
      generatedImage.b64_json,
      'base64'
    ),
    prompt,
  };
}

async function uploadImage({
  landmarkSlug,
  periodLabel,
  imageBuffer,
}) {
  const safeSlug = sanitizeFileName(landmarkSlug);
  const safePeriod = sanitizeFileName(periodLabel);

  const storagePath =
    `${safeSlug}/${safePeriod}.png`;

  const { error: uploadError } =
    await supabase.storage
      .from(BUCKET_NAME)
      .upload(
        storagePath,
        imageBuffer,
        {
          contentType: 'image/png',
          cacheControl: '3600',
          upsert: true,
        }
      );

  if (uploadError) {
    throw new Error(
      `Failed to upload the generated image: ${uploadError.message}`
    );
  }

  const { data } = supabase.storage
    .from(BUCKET_NAME)
    .getPublicUrl(storagePath);

  if (!data?.publicUrl) {
    throw new Error(
      'Supabase did not return a public URL.'
    );
  }

  return data.publicUrl;
}

async function saveImageRecord({
  landmarkSlug,
  landmarkName,
  periodLabel,
  imageUrl,
  prompt,
}) {
  const { data, error } = await supabase
    .from('landmark_time_travel_images')
    .insert({
      landmark_slug: landmarkSlug,
      landmark_name: landmarkName,
      period_label: periodLabel,
      image_url: imageUrl,
      prompt,
    })
    .select()
    .single();

  if (error) {
    throw new Error(
      `Failed to save the image record: ${error.message}`
    );
  }

  return data;
}

async function getOrGenerateTimeTravelImage({
  landmarkSlug,
  landmarkName,
  periodLabel,
  historicalContext,
}) {
  if (
    !landmarkSlug ||
    !landmarkName ||
    !periodLabel ||
    !historicalContext
  ) {
    throw new Error(
      'landmarkSlug, landmarkName, periodLabel, and historicalContext are required.'
    );
  }

  const existingImage = await findExistingImage({
    landmarkSlug,
    periodLabel,
  });

  if (existingImage) {
    return {
      source: 'cache',
      image: existingImage,
    };
  }

  const generated = await generateImage({
    landmarkName,
    periodLabel,
    historicalContext,
  });

  const imageUrl = await uploadImage({
    landmarkSlug,
    periodLabel,
    imageBuffer: generated.buffer,
  });

  const savedImage = await saveImageRecord({
    landmarkSlug,
    landmarkName,
    periodLabel,
    imageUrl,
    prompt: generated.prompt,
  });

  return {
    source: 'generated',
    image: savedImage,
  };
}

module.exports = {
  getOrGenerateTimeTravelImage,
};