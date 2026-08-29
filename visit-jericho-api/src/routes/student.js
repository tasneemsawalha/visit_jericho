const express = require('express');
const { requireStudent } = require('../middleware/studentAuth');
const {
  getQuizForLandmarkSlug,
  submitQuizAnswer,
  getStudentStats,
  getLeaderboard,
} = require('../services/quizService');

const router = express.Router();

router.get('/quiz/landmark/:slug', requireStudent, async (req, res) => {
  try {
    const result = await getQuizForLandmarkSlug(
      req.supabaseAdmin,
      req.profile.id,
      req.params.slug
    );
    if (result.error) return res.status(404).json({ error: result.error });
    return res.status(200).json(result);
  } catch (err) {
    return res.status(500).json({ error: String(err) });
  }
});

router.post('/quiz/attempt', requireStudent, async (req, res) => {
  try {
    const questionId = req.body?.questionId ?? req.body?.question_id;
    const selectedOption = req.body?.selectedOption ?? req.body?.selected_option;
    if (!questionId) return res.status(400).json({ error: 'questionId required' });

    const result = await submitQuizAnswer(req.supabaseAdmin, req.profile.id, {
      questionId,
      selectedOption,
    });
    if (result.error) return res.status(400).json({ error: result.error });
    return res.status(200).json(result);
  } catch (err) {
    return res.status(500).json({ error: String(err) });
  }
});

router.get('/learning/stats', requireStudent, async (req, res) => {
  try {
    const stats = await getStudentStats(req.supabaseAdmin, req.profile.id);
    if (!stats) return res.status(404).json({ error: 'Student profile not found' });
    return res.status(200).json({ stats });
  } catch (err) {
    return res.status(500).json({ error: String(err) });
  }
});

router.get('/learning/leaderboard', requireStudent, async (req, res) => {
  try {
    const limit = Number(req.query.limit) || 20;
    const leaderboard = await getLeaderboard(req.supabaseAdmin, { limit });
    const myStats = await getStudentStats(req.supabaseAdmin, req.profile.id);
    return res.status(200).json({ leaderboard, myStats });
  } catch (err) {
    return res.status(500).json({ error: String(err) });
  }
});

module.exports = router;
