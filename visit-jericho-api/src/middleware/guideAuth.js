const { loadProfileForUser, supabaseAdmin } = require('./adminAuth');

async function requireGuide(req, res, next) {
  const auth = req.headers.authorization;
  if (!auth) return res.status(401).json({ error: 'missing authorization header' });
  if (!supabaseAdmin) return res.status(503).json({ error: 'auth service unavailable' });

  try {
    const profile = await loadProfileForUser(auth);
    if (!profile) return res.status(401).json({ error: 'unauthorized' });
    if (profile.role !== 'guide') {
      return res.status(403).json({ error: 'guide only' });
    }
    req.profile = profile;
    req.supabaseAdmin = supabaseAdmin;
    return next();
  } catch (err) {
    return res.status(500).json({ error: String(err) });
  }
}

module.exports = { requireGuide };
