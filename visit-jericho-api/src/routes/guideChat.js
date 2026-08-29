const express = require('express');
const { requireAuth } = require('../middleware/adminAuth');
const {
  startConversation,
  listConversations,
  listMessages,
  sendMessage,
  markConversationRead,
} = require('../services/guideChatService');

const router = express.Router();

function chatRoleAllowed(profile) {
  return ['visitor', 'student', 'family', 'guide'].includes(
    String(profile?.role || '').toLowerCase()
  );
}

router.use(requireAuth);
router.use((req, res, next) => {
  if (!chatRoleAllowed(req.profile)) {
    return res.status(403).json({ error: 'Guide chat is unavailable for this account.' });
  }
  return next();
});

router.post('/conversations', async (req, res) => {
  try {
    const result = await startConversation(
      req.supabaseAdmin,
      req.profile,
      req.body || {}
    );
    if (result.error) return res.status(400).json(result);
    return res.status(200).json(result);
  } catch (err) {
    return res.status(500).json({ error: String(err.message || err) });
  }
});

router.get('/conversations', async (req, res) => {
  try {
    const conversations = await listConversations(
      req.supabaseAdmin,
      req.profile
    );
    return res.status(200).json({ conversations });
  } catch (err) {
    return res.status(500).json({ error: String(err.message || err) });
  }
});

router.get('/conversations/:id/messages', async (req, res) => {
  try {
    const result = await listMessages(
      req.supabaseAdmin,
      req.params.id,
      req.profile.id
    );
    if (result.error) return res.status(404).json(result);
    return res.status(200).json({ ...result, current_profile_id: req.profile.id });
  } catch (err) {
    return res.status(500).json({ error: String(err.message || err) });
  }
});

router.post('/conversations/:id/messages', async (req, res) => {
  try {
    const result = await sendMessage(
      req.supabaseAdmin,
      req.params.id,
      req.profile.id,
      req.body || {}
    );
    if (result.error) return res.status(400).json(result);
    return res.status(201).json(result);
  } catch (err) {
    return res.status(500).json({ error: String(err.message || err) });
  }
});

router.post('/conversations/:id/read', async (req, res) => {
  try {
    const result = await markConversationRead(
      req.supabaseAdmin,
      req.params.id,
      req.profile.id
    );
    if (result.error) return res.status(404).json(result);
    return res.status(200).json(result);
  } catch (err) {
    return res.status(500).json({ error: String(err.message || err) });
  }
});

module.exports = router;
