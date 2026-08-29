const express = require('express');
const { requireAuth } = require('../middleware/adminAuth');
const { getPublicConfig } = require('../services/sambanovaService');
const {
  listSessions,
  getSessionMessages,
  deleteSession,
  sendMessage,
  getSuggestions,
} = require('../services/aiChatService');
const { planAssist } = require('../services/aiPlanAssistService');
const {
  normalizeLocale,
  loadDestinationInfo,
} = require('../services/chatContextService');
const fetch = (...args) => import('node-fetch').then(({ default: f }) => f(...args));

const SUPABASE_URL = process.env.SUPABASE_URL;
const SUPABASE_ANON_KEY = process.env.SUPABASE_ANON_KEY;

async function loadUserData(auth) {
  const userResp = await fetch(`${SUPABASE_URL}/auth/v1/user`, {
    headers: {
      apikey: SUPABASE_ANON_KEY,
      Authorization: auth,
    },
  });
  const userData = await userResp.json();
  if (!userResp.ok || !userData?.id) return null;
  return userData;
}

const router = express.Router();

router.get('/config', (req, res) => {
  res.status(200).json({ config: getPublicConfig() });
});

router.use(requireAuth);

router.get(
  '/suggestions',
  async (req, res) => {
    try {
      const role =
        (
          req.profile?.role ||
          'visitor'
        ).toString();

      const locale =
        normalizeLocale(
          req.query.locale
        );

      const destinationSlug =
        req.profile?.destination_slug ||
        'jericho-palestine';

      const destination =
        await loadDestinationInfo(
          req.supabaseAdmin,
          destinationSlug
        );

      return res
        .status(200)
        .json({
          suggestions:
            getSuggestions(
              role,
              locale,
              destination.nameEn,
              destination.nameAr
            ),

          destination: {
            slug:
              destination.slug,

            nameEn:
              destination.nameEn,

            nameAr:
              destination.nameAr,
          },
        });
    } catch (err) {
      return res
        .status(500)
        .json({
          error:
            err?.message ||
            String(err),
        });
    }
  }
);

router.get('/sessions', async (req, res) => {
  try {
    const sessions = await listSessions(req.supabaseAdmin, req.profile.id);
    return res.status(200).json({ sessions });
  } catch (err) {
    return res.status(500).json({ error: String(err) });
  }
});

router.get('/sessions/:id/messages', async (req, res) => {
  try {
    const result = await getSessionMessages(
      req.supabaseAdmin,
      req.profile.id,
      req.params.id
    );
    return res.status(200).json(result);
  } catch (err) {
    const status = err.status || 500;
    return res.status(status).json({ error: err.message || String(err) });
  }
});

router.delete('/sessions/:id', async (req, res) => {
  try {
    const result = await deleteSession(req.supabaseAdmin, req.profile.id, req.params.id);
    return res.status(200).json(result);
  } catch (err) {
    const status = err.status || 500;
    return res.status(status).json({ error: err.message || String(err) });
  }
});

router.post('/message', async (req, res) => {
  try {
    const result = await sendMessage(req.supabaseAdmin, req.profile, req.body || {});
    return res.status(200).json(result);
  } catch (err) {
    const status = err.status || 500;
    return res.status(status).json({ error: err.message || String(err) });
  }
});

router.post('/plan-assist', async (req, res) => {
  try {
    const userData = await loadUserData(req.headers.authorization);
    if (!userData) {
      return res.status(401).json({ error: 'unauthorized' });
    }
    const result = await planAssist(req.supabaseAdmin, req.profile, userData, req.body || {});
    return res.status(200).json(result);
  } catch (err) {
    const status = err.status || 500;
    return res.status(status).json({ error: err.message || String(err) });
  }
});

module.exports = router;
