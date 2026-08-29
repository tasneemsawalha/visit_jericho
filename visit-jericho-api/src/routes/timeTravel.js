const express = require('express');

const {
  getOrGenerateTimeTravelImage,
} = require('../services/timeTravelImageService');

const router = express.Router();

/**
 * POST /time-travel
 *
 * يبحث أولًا عن صورة محفوظة.
 * إذا لم يجدها، يولد صورة جديدة ويحفظها في Supabase.
 */
router.post('/', async (req, res) => {
  try {
    const {
      landmarkSlug,
      landmarkName,
      periodLabel,
      historicalContext,
    } = req.body || {};

    if (!landmarkSlug) {
      return res.status(400).json({
        success: false,
        error: 'landmarkSlug is required.',
      });
    }

    if (!landmarkName) {
      return res.status(400).json({
        success: false,
        error: 'landmarkName is required.',
      });
    }

    if (!periodLabel) {
      return res.status(400).json({
        success: false,
        error: 'periodLabel is required.',
      });
    }

    if (!historicalContext) {
      return res.status(400).json({
        success: false,
        error: 'historicalContext is required.',
      });
    }

    const result = await getOrGenerateTimeTravelImage({
      landmarkSlug: String(landmarkSlug).trim(),
      landmarkName: String(landmarkName).trim(),
      periodLabel: String(periodLabel).trim(),
      historicalContext: String(historicalContext).trim(),
    });

    const image = result.image;

    return res.status(result.source === 'generated' ? 201 : 200).json({
      success: true,
      source: result.source,

      timeTravel: {
        id: image.id,
        landmarkSlug: image.landmark_slug,
        landmarkName: image.landmark_name,
        periodLabel: image.period_label,
        imageUrl: image.image_url,
        createdAt: image.created_at,

        disclaimer:
          'AI-generated educational reconstruction based on available historical information. It is not an authenticated historical photograph.',

        disclaimerAr:
          'إعادة تصور تعليمية مولدة بالذكاء الاصطناعي استنادًا إلى المعلومات التاريخية المتاحة، وليست صورة تاريخية موثقة.',
      },
    });
  } catch (error) {
    console.error('Time Travel error:', error);

    return res.status(500).json({
      success: false,
      error:
        error?.message ||
        'Could not generate the historical reconstruction.',
    });
  }
});

/**
 * GET /time-travel/:landmarkSlug
 *
 * يجلب صورة محفوظة فقط، بدون توليد صورة جديدة.
 *
 * مثال:
 * /time-travel/hisham-palace?periodLabel=Umayyad%20period
 */
router.get('/:landmarkSlug', async (req, res) => {
  try {
    const supabase = require('../config/supabase');

    const landmarkSlug = String(
      req.params.landmarkSlug || ''
    ).trim();

    const periodLabel = String(
      req.query.periodLabel || 'Umayyad period'
    ).trim();

    const { data, error } = await supabase
      .from('landmark_time_travel_images')
      .select('*')
      .eq('landmark_slug', landmarkSlug)
      .eq('period_label', periodLabel)
      .maybeSingle();

    if (error) {
      throw new Error(error.message);
    }

    if (!data) {
      return res.status(404).json({
        success: false,
        exists: false,
        error: 'No saved Time Travel image was found.',
      });
    }

    return res.status(200).json({
      success: true,
      exists: true,

      timeTravel: {
        id: data.id,
        landmarkSlug: data.landmark_slug,
        landmarkName: data.landmark_name,
        periodLabel: data.period_label,
        imageUrl: data.image_url,
        createdAt: data.created_at,
      },
    });
  } catch (error) {
    console.error('Read Time Travel image error:', error);

    return res.status(500).json({
      success: false,
      error:
        error?.message ||
        'Could not load the Time Travel image.',
    });
  }
});

module.exports = router;