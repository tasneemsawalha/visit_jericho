const express = require('express');
const { requireAuth } = require('../middleware/adminAuth');
const { getJerichoWeather } = require('../services/weatherService');

const router = express.Router();

router.use(requireAuth);

router.get('/jericho', async (req, res) => {
  try {
    const slug = req.profile?.destination_slug || 'jericho-palestine';

    const { data: destination, error } = await req.supabaseAdmin
      .from('destinations')
      .select('slug,title_en,title_ar,center_latitude,center_longitude,is_active')
      .eq('slug', slug)
      .maybeSingle();

    if (error) throw error;

    const weather = await getJerichoWeather({
      city: destination?.title_en || req.profile?.city || 'Jericho',
      cityAr: destination?.title_ar || destination?.title_en || req.profile?.city || 'أريحا',
      lat: destination?.center_latitude,
      lng: destination?.center_longitude,
    });

    return res.status(200).json({ weather });
  } catch (err) {
    const status = err.status || 500;
    return res.status(status).json({ error: err.message || String(err) });
  }
});

module.exports = router;
