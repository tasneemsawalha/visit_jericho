const fetch = (...args) => import('node-fetch').then(({ default: f }) => f(...args));
const { createClient } = require('@supabase/supabase-js');

const SUPABASE_URL = process.env.SUPABASE_URL;
const SUPABASE_ANON_KEY = process.env.SUPABASE_ANON_KEY;
const SUPABASE_SERVICE_KEY = process.env.SUPABASE_SERVICE_KEY;

const supabaseAdmin = SUPABASE_SERVICE_KEY
  ? createClient(SUPABASE_URL || '', SUPABASE_SERVICE_KEY)
  : null;

async function loadProfileForUser(auth) {
  const userResp = await fetch(`${SUPABASE_URL}/auth/v1/user`, {
    headers: {
      apikey: SUPABASE_ANON_KEY,
      Authorization: auth,
    },
  });
  const userData = await userResp.json();
  if (!userResp.ok || !userData?.id || !supabaseAdmin) return null;

  const { data, error } = await supabaseAdmin
    .from('profiles')
    .select('id,auth_uid,email,full_name,phone,country,city,destination_slug,date_of_birth,role,avatar_url,created_at')
    .eq('auth_uid', userData.id)
    .maybeSingle();

  if (error) return null;
  return data || null;
}

async function requireAuth(req, res, next) {
  const auth = req.headers.authorization;
  if (!auth) return res.status(401).json({ error: 'missing authorization header' });
  if (!supabaseAdmin) return res.status(503).json({ error: 'auth service unavailable' });

  try {
    const profile = await loadProfileForUser(auth);
    if (!profile) return res.status(401).json({ error: 'unauthorized' });
    req.profile = profile;
    req.supabaseAdmin = supabaseAdmin;
    return next();
  } catch (err) {
    return res.status(500).json({ error: String(err) });
  }
}

async function requireAdmin(req, res, next) {
  const auth = req.headers.authorization;
  if (!auth) return res.status(401).json({ error: 'missing authorization header' });
  if (!supabaseAdmin) return res.status(503).json({ error: 'admin service unavailable' });

  try {
    const profile = await loadProfileForUser(auth);
    if (!profile) return res.status(401).json({ error: 'unauthorized' });
    if (profile.role !== 'admin') return res.status(403).json({ error: 'admin only' });
    req.adminProfile = profile;
    req.supabaseAdmin = supabaseAdmin;
    return next();
  } catch (err) {
    return res.status(500).json({ error: String(err) });
  }
}

module.exports = { requireAuth, requireAdmin, supabaseAdmin, loadProfileForUser };
