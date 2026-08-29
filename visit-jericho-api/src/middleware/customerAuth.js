const {
  loadProfileForUser,
  supabaseAdmin,
} = require('./adminAuth');

const CUSTOMER_ROLES = new Set([
  'visitor',
  'student',
  'family',
]);

async function requireCustomer(
  req,
  res,
  next
) {
  const authorization =
    req.headers.authorization;

  if (!authorization) {
    return res.status(401).json({
      error:
        'Authorization header is required',
    });
  }

  try {
    const profile =
      await loadProfileForUser(
        authorization
      );

    if (!profile) {
      return res.status(401).json({
        error: 'Invalid authentication token',
      });
    }

    const role = String(
      profile.role || 'visitor'
    )
      .trim()
      .toLowerCase();

    if (!CUSTOMER_ROLES.has(role)) {
      return res.status(403).json({
        error:
          'Customer account is required',
      });
    }

    req.profile = profile;
    req.supabaseAdmin = supabaseAdmin;

    return next();
  } catch (error) {
    console.error(
      'Customer authentication error:',
      error
    );

    return res.status(401).json({
      error: 'Authentication failed',
    });
  }
}

module.exports = {
  requireCustomer,
};