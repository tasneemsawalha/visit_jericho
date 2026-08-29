const express = require('express');
const { requireAuth } = require('../middleware/adminAuth');
const {
  startSupportConversation,
  listSupportConversations,
  listSupportMessages,
  sendSupportMessage,
  markSupportConversationRead,
} = require('../services/supportChatService');

const router = express.Router();

function roleAllowed(profile) {
  return ['visitor', 'student', 'family', 'admin'].includes(
    String(profile?.role || '').toLowerCase()
  );
}

router.use(requireAuth);
router.use((req, res, next) => {
  if (!roleAllowed(req.profile)) {
    return res.status(403).json({ error: 'Support chat is unavailable for this account.' });
  }
  return next();
});

router.post('/conversation', async (req, res) => {
  try {
    const result = await startSupportConversation(req.supabaseAdmin, req.profile);
    if (result.error) return res.status(400).json(result);
    return res.status(200).json(result);
  } catch (err) {
    return res.status(500).json({ error: String(err.message || err) });
  }
});

router.get('/conversations', async (req, res) => {
  try {
    const conversations = await listSupportConversations(req.supabaseAdmin, req.profile);
    return res.status(200).json({ conversations });
  } catch (err) {
    return res.status(500).json({ error: String(err.message || err) });
  }
});

router.get('/conversations/:id/messages', async (req, res) => {
  try {
    const result = await listSupportMessages(
      req.supabaseAdmin,
      req.params.id,
      req.profile
    );
    if (result.error) return res.status(404).json(result);
    return res.status(200).json(result);
  } catch (err) {
    return res.status(500).json({ error: String(err.message || err) });
  }
});

router.post('/conversations/:id/messages', async (req, res) => {
  try {
    const result = await sendSupportMessage(
      req.supabaseAdmin,
      req.params.id,
      req.profile,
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
    const result = await markSupportConversationRead(
      req.supabaseAdmin,
      req.params.id,
      req.profile
    );
    if (result.error) return res.status(404).json(result);
    return res.status(200).json(result);
  } catch (err) {
    return res.status(500).json({ error: String(err.message || err) });
  }
});

module.exports = router;
