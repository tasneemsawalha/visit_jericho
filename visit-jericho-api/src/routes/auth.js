const multer = require('multer');
const signupUpload = multer({
  storage: multer.memoryStorage(),
  limits: {
    fileSize: 5 * 1024 * 1024,
  },
});

const express = require('express');


const {
  sendPushToAdmins,
} = require('../services/pushNotificationService');
const router = express.Router();
const fetch = (...args) => import('node-fetch').then(({default: f})=>f(...args));
const { createClient } = require('@supabase/supabase-js');
const { buildVisitPlan, parseInterests } = require('../services/visitPlanService');
const { getVisitHubStats, getLandmarkBySlug } = require('../services/visitHubStatsService');
const { listTripPlans, saveTripPlan, deleteTripPlan } = require('../services/tripPlansService');
const { upload, publicPhotoUrls, normalizePhotoUrls } = require('../services/reviewPhotosService');
const {
  upload: avatarUpload,
  uploadAvatarToSupabase,
} = require('../services/profileAvatarService');
const { createShopForOwner, loadPublicVendorShops, getPublicShopDetails } = require('../services/vendorShopsService');

const SUPABASE_URL = process.env.SUPABASE_URL;
const SUPABASE_ANON_KEY = process.env.SUPABASE_ANON_KEY;
const SUPABASE_SERVICE_KEY = process.env.SUPABASE_SERVICE_KEY;
const APP_URL = process.env.APP_URL || 'http://localhost:3000';
const RECOVERY_REDIRECT_URL = `${APP_URL.replace(/\/$/, '')}/auth/recover`;
const SUPABASE_ORIGIN = (() => {
  try {
    return new URL(SUPABASE_URL || '').origin;
  } catch (_) {
    return '';
  }
})();
const supabaseAuth = createClient(SUPABASE_URL || '', SUPABASE_ANON_KEY || '');
const supabaseAdmin = SUPABASE_SERVICE_KEY
  ? createClient(SUPABASE_URL || '', SUPABASE_SERVICE_KEY)
  : null;
const ALLOWED_SIGNUP_ROLES = new Set(['visitor', 'student', 'family', 'vendor']);
const VENDOR_COMMISSION_RATE = 0.10;

// Public list used by the sign-up form. Only active destinations are exposed.
router.get('/destinations', async (_req, res) => {
  if (!supabaseAdmin) {
    return res.status(503).json({ error: 'destination service unavailable' });
  }

  try {
    const { data, error } = await supabaseAdmin
      .from('destinations')
      .select(
        'slug,title_en,title_ar,city,city_ar,country,country_ar,image_url,center_latitude,center_longitude,default_zoom,is_active'
      )
      .eq('is_active', true)
      .order('title_en');

    if (error) {
      return res.status(400).json({ error: error.message });
    }

    return res.status(200).json({ destinations: data || [] });
  } catch (error) {
    return res.status(500).json({ error: error?.message || String(error) });
  }
});
router.post(
  '/signup',
  signupUpload.single('certificate'),
  async (req, res) => {
    const body = req.body || {};
    const profile =
      typeof body.profile === 'object' && body.profile ? body.profile : {};

    const readField = (...keys) => {
      for (const key of keys) {
        const value = body[key] ?? profile[key];
        if (value !== undefined && value !== null) {
          return String(value).trim();
        }
      }
      return '';
    };

    const readBoolean = (...keys) => {
  const value = readField(...keys)
    .toLowerCase();

  return [
    'true',
    '1',
    'yes',
    'on',
  ].includes(value);
};

    const normalizeDate = (value) => {
      const valueText = String(value || '').trim();
      if (!valueText) return null;
      return /^\d{4}-\d{2}-\d{2}$/.test(valueText)
        ? valueText
        : null;
    };

    const email = readField('email');
    const password = readField('password');
    const fullName = readField('fullName', 'full_name');
    const requestedRole = readField(
      'requestedRole',
      'requested_role'
    ).toLowerCase();
    const submittedRole = readField('role').toLowerCase();
    const phone = readField('phone');
    const country = readField('country');
    const submittedCity = readField('city');
    const destinationSlug = readField(
      'destinationSlug',
      'destination_slug'
    );
    const dateOfBirth = normalizeDate(
      readField('dateOfBirth', 'date_of_birth')
    );

    const vendorCommissionAccepted =
  readBoolean(
    'vendorCommissionAccepted',
    'vendor_commission_accepted'
  );

    if (!email || !password) {
      return res.status(400).json({
        error: 'email and password required',
      });
    }

    if (!destinationSlug) {
      return res.status(400).json({
        error: 'destination is required',
        code: 'destination_required',
      });
    }

    if (!supabaseAdmin) {
      return res.status(503).json({
        error: 'destination service unavailable',
      });
    }

    const { data: destination, error: destinationError } =
      await supabaseAdmin
        .from('destinations')
        .select('slug,city,title_en,country,is_active')
        .eq('slug', destinationSlug)
        .eq('is_active', true)
        .maybeSingle();

    if (destinationError) {
      return res.status(400).json({
        error: destinationError.message,
        code: 'destination_lookup_failed',
      });
    }

    if (!destination) {
      return res.status(400).json({
        error: 'selected destination is not available',
        code: 'invalid_destination',
      });
    }

    const city = String(
      destination.city || destination.title_en || submittedCity || ''
    ).trim();
    const destinationCountry = String(
      destination.country || country || 'Palestine'
    ).trim();

    const safeRole = ALLOWED_SIGNUP_ROLES.has(submittedRole)
      ? submittedRole
      : 'visitor';

    const isGuideApplication = requestedRole === 'guide';

    if (
  safeRole === 'vendor' &&
  !vendorCommissionAccepted
) {
  return res.status(400).json({
    error:
      'Vendor commission agreement is required',
    code:
      'vendor_commission_not_accepted',
  });
}

    if (isGuideApplication && !req.file) {
      return res.status(400).json({
        error: 'guide certificate is required',
      });
    }

    try {
      const signupResp = await fetch(
        `${SUPABASE_URL}/auth/v1/signup`,
        {
          method: 'POST',
          headers: {
            'Content-Type': 'application/json',
            apikey: SUPABASE_ANON_KEY,
            Authorization: `Bearer ${SUPABASE_ANON_KEY}`,
          },
          body: JSON.stringify({
            email,
            password,
            data: {
              full_name: fullName || '',
              role: safeRole,
              requested_role: isGuideApplication
                ? 'guide'
                : null,
              phone: phone || null,
              country: destinationCountry || null,
              city: city || null,
              destination_slug: destination.slug,
              date_of_birth: dateOfBirth,
            },
          }),
        }
      );

      const signupData = await signupResp.json();

      if (!signupResp.ok) {
        return res.status(signupResp.status).json(signupData);
      }

      const user =
        signupData?.user ||
        (signupData?.id ? signupData : null);

      if (!user?.id) {
        console.error(
          'Supabase signup response did not include a user id:',
          signupData
        );
        return res.status(502).json({
          error:
            'Account was created, but the server could not read the new user information. Try signing in after confirming the email.',
          code: 'signup_user_missing',
        });
      }

      if (!supabaseAdmin) {
        return res.status(signupResp.status).json(signupData);
      }

      const userMeta = user.user_metadata || {};

      const { error: profileError } = await supabaseAdmin
        .from('profiles')
        .upsert(
          [
            {
              auth_uid: user.id,
              email: user.email || email,
              full_name: fullName || userMeta.full_name || '',
              role: safeRole,
              phone: phone || userMeta.phone || null,
              country: destinationCountry || userMeta.country || null,
              city: city || userMeta.city || null,
              destination_slug: destination.slug,
              date_of_birth:
                dateOfBirth || userMeta.date_of_birth || null,
            },
          ],
          { onConflict: 'auth_uid' }
        );

      if (profileError) {
        console.error('Profile sync error:', profileError);
        return res.status(400).json({
          error: profileError.message,
          code: 'profile_sync_failed',
        });
      }

      const { data: profileRow, error: profileLoadError } =
        await supabaseAdmin
          .from('profiles')
          .select('id')
          .eq('auth_uid', user.id)
          .maybeSingle();

      if (profileLoadError || !profileRow?.id) {
        console.error(
          'Profile lookup error:',
          profileLoadError
        );
        return res.status(400).json({
          error:
            profileLoadError?.message ||
            'Profile was created but could not be loaded',
          code: 'profile_lookup_failed',
        });
      }

      if (safeRole === 'vendor') {
        try {
          const shopName = readField(
            'shopName',
            'shop_name',
            'name_en'
          );
          const shopType = readField(
            'shopType',
            'shop_type'
          );
          const shopDescription = readField(
            'shopDescription',
            'shop_description',
            'description_en'
          );

          if (shopName) {
  await createShopForOwner(
    supabaseAdmin,
    profileRow.id,
    {
      name_en: shopName,
      shop_type: shopType || 'other',
      city: city || 'Jericho',
      country: destinationCountry || 'Palestine',
      destination_slug: destination.slug,
      description_en: shopDescription,
    },
    {
      commissionTermsRate:
          VENDOR_COMMISSION_RATE,

      commissionTermsAcceptedAt:
          new Date().toISOString(),
    }
  );

  /*
   * Notify admins after the vendor
   * shop/application is created successfully.
   */
  try {
    const pushResult =
        await sendPushToAdmins(
      supabaseAdmin,
      {
        title: 'New Vendor Application 🏪',
        body:
            `${shopName} submitted a new vendor application.`,
        data: {
          type: 'new_vendor_application',
          applicantProfileId:
              profileRow.id,
        },
      },
    );

    console.log(
      'New vendor signup admin push result:',
      pushResult,
    );
  } catch (pushError) {
    /*
     * Push failure must not cancel
     * a successful vendor signup.
     */
    console.error(
      'New vendor signup admin push error:',
      pushError,
    );
  }
}
        } catch (shopError) {
          console.warn(
            'Vendor shop bootstrap warning:',
            shopError?.message || shopError
          );
        }
      }

      if (isGuideApplication) {
        const guideLanguages = readField(
          'guideLanguages',
          'guide_languages'
        );
        const guideExperienceYears = Number(
          readField(
            'guideExperienceYears',
            'guide_experience_years'
          ) || 0
        );
        const guideBio = readField(
          'guideBio',
          'guide_bio'
        );

        const originalName =
          req.file.originalname || 'certificate.jpg';
        const extension = originalName.includes('.')
          ? originalName.split('.').pop()
          : 'jpg';
        const storagePath =
          `${user.id}/${Date.now()}.${extension}`;

        const { error: uploadError } =
          await supabaseAdmin.storage
            .from('guide-certificates')
            .upload(storagePath, req.file.buffer, {
              contentType: req.file.mimetype,
              upsert: false,
            });

        if (uploadError) {
          console.error(
            'Guide certificate upload error:',
            uploadError
          );
          return res.status(400).json({
            error: uploadError.message,
            code: 'guide_certificate_upload_failed',
          });
        }

        const { data: publicUrlData } =
          supabaseAdmin.storage
            .from('guide-certificates')
            .getPublicUrl(storagePath);

        const certificateUrl =
          publicUrlData?.publicUrl || null;

        const { error: guideError } =
          await supabaseAdmin
            .from('guide_profiles')
            .upsert(
              {
                profile_id: profileRow.id,
                certificate_url: certificateUrl,
languages: guideLanguages
  ? guideLanguages
      .split(',')
      .map((language) => language.trim())
      .filter(Boolean)
  : [],                experience_years: Number.isFinite(
                  guideExperienceYears
                )
                  ? guideExperienceYears
                  : 0,
                bio: guideBio || null,
                application_status: 'pending',
                reviewed_at: null,
                reviewed_by: null,
                rejection_reason: null,
              },
              { onConflict: 'profile_id' }
            );

        if (guideError) {
          await supabaseAdmin.storage
            .from('guide-certificates')
            .remove([storagePath]);

          console.error(
            'Guide profile creation error:',
            guideError
          );
          return res.status(400).json({
            error: guideError.message,
            code: 'guide_profile_creation_failed',
          });
        }


try {
  const pushResult =
      await sendPushToAdmins(
    supabaseAdmin,
    {
      title: 'New Guide Application 🧑‍🏫',
      body: fullName
          ? `${fullName} submitted a new guide application.`
          : 'A new guide application is waiting for review.',
      data: {
        type: 'new_guide_application',
        applicantProfileId: profileRow.id,
      },
    },
  );

  console.log(
    'New guide signup admin push result:',
    pushResult,
  );
} catch (pushError) {
  /*
   * Push failure must not cancel
   * a successful signup/application.
   */
  console.error(
    'New guide signup admin push error:',
    pushError,
  );
}

      }

      return res.status(signupResp.status).json(signupData);
    } catch (error) {
      console.error('SIGNUP ERROR:', error);
      console.error(error?.stack);

      return res.status(500).json({
        error: error?.message || String(error),
      });
    }
  }
);

router.post('/signin', async (req, res) => {
  const { email, password } = req.body;
  if (!email || !password) return res.status(400).json({ error: 'email and password required' });
  try {
    const { data, error } = await supabaseAuth.auth.signInWithPassword({ email, password });
    if (error) {
      return res.status(400).json({ error: error.message, code: error.code || 'signin_failed' });
    }

    const user = data?.user;
    const emailConfirmedAt = user?.email_confirmed_at || user?.confirmed_at;
    if (!emailConfirmedAt) {
      return res.status(403).json({
        error: 'Email not confirmed. Please verify your email before signing in.',
        code: 'email_not_confirmed'
      });
    }

    return res.status(200).json(data);
  } catch (err) {
    res.status(500).json({ error: String(err) });
  }
});

router.post('/forgot-password', async (req, res) => {
  const { email } = req.body;
  if (!email) return res.status(400).json({ error: 'email required' });

  try {
    const { data, error } = await supabaseAuth.auth.resetPasswordForEmail(email, {
      redirectTo: RECOVERY_REDIRECT_URL,
    });
    if (error) {
      return res.status(400).json({
        error: error.message,
        code: error.code || 'reset_password_failed'
      });
    }

    return res.status(200).json({
      message: 'Password reset email sent successfully.',
      data
    });
  } catch (err) {
    return res.status(500).json({ error: String(err) });
  }
});

router.get('/recover', (req, res) => {
  const connectSrc = ["'self'", SUPABASE_ORIGIN].filter(Boolean).join(' ');
  res.setHeader(
    'Content-Security-Policy',
    [
      "default-src 'self'",
      "base-uri 'self'",
      "frame-ancestors 'none'",
      "form-action 'self'",
      "img-src 'self' data:",
      "font-src 'self' data:",
      "script-src 'self' 'unsafe-inline'",
      "style-src 'self' 'unsafe-inline'",
      `connect-src ${connectSrc}`,
    ].join('; ')
  );
  res.type('html').send(buildRecoveryPage());
});

router.get('/user', async (req, res) => {
  const auth = req.headers.authorization;
  if (!auth) return res.status(401).json({ error: 'missing authorization header' });
  try {
    const resp = await fetch(`${SUPABASE_URL}/auth/v1/user`, {
      headers: {
        'apikey': SUPABASE_ANON_KEY,
        'Authorization': auth
      }
    });
    const data = await resp.json();
    res.status(resp.status).json(data);
  } catch (err) {
    res.status(500).json({ error: String(err) });
  }
});

router.get('/profile', async (req, res) => {
  const auth = req.headers.authorization;
  if (!auth) return res.status(401).json({ error: 'missing authorization header' });

  try {
    const userResp = await fetch(`${SUPABASE_URL}/auth/v1/user`, {
      headers: {
        'apikey': SUPABASE_ANON_KEY,
        'Authorization': auth,
      },
    });

    const userData = await userResp.json();
    if (!userResp.ok || !userData?.id) {
      return res.status(userResp.status).json(userData);
    }

    let profile = null;
    if (supabaseAdmin) {
      const { data, error } = await supabaseAdmin
        .from('profiles')
        .select('auth_uid,email,full_name,phone,country,city,destination_slug,date_of_birth,role,avatar_url,created_at')
        .eq('auth_uid', userData.id)
        .maybeSingle();

      if (!error) {
        profile = data || null;
      }
    }

    return res.status(200).json({
      user: userData,
      profile,
    });
  } catch (err) {
    return res.status(500).json({ error: String(err) });
  }
});

router.patch('/profile', async (req, res) => {
  const auth = req.headers.authorization;
  if (!auth) return res.status(401).json({ error: 'missing authorization header' });
  if (!supabaseAdmin) return res.status(503).json({ error: 'profile service unavailable' });

  const body = req.body || {};
  const profile = typeof body.profile === 'object' && body.profile ? body.profile : body;
  const readField = (...keys) => {
    for (const key of keys) {
      const value = profile[key];
      if (value !== undefined && value !== null) {
        return String(value).trim();
      }
    }
    return '';
  };

  const normalizeDate = (value) => {
    if (!value) return null;
    const text = String(value).trim();
    if (!text) return null;
    return /^\d{4}-\d{2}-\d{2}$/.test(text) ? text : null;
  };

  const fullName = readField('fullName', 'full_name');
  const phone = readField('phone');
  const country = readField('country');
  const city = readField('city');
  const destinationSlug = readField('destinationSlug', 'destination_slug');
  const dateOfBirth = normalizeDate(readField('dateOfBirth', 'date_of_birth'));

  try {
    const userResp = await fetch(`${SUPABASE_URL}/auth/v1/user`, {
      headers: {
        'apikey': SUPABASE_ANON_KEY,
        'Authorization': auth,
      },
    });

    const userData = await userResp.json();
    if (!userResp.ok || !userData?.id) {
      return res.status(userResp.status).json(userData);
    }

    const { data, error } = await supabaseAdmin
      .from('profiles')
      .upsert([
        {
          auth_uid: userData.id,
          email: userData.email || '',
          full_name: fullName || userData.user_metadata?.full_name || '',
          phone: phone || null,
          country: country || null,
          city: city || null,
          ...(destinationSlug
            ? { destination_slug: destinationSlug }
            : {}),
          date_of_birth: dateOfBirth,
        },
      ], { onConflict: 'auth_uid' })
      .select('auth_uid,email,full_name,phone,country,city,destination_slug,date_of_birth,role,avatar_url,created_at')
      .maybeSingle();

    if (error) {
      return res.status(400).json({ error: error.message });
    }

    return res.status(200).json({
      message: 'Profile updated successfully.',
      profile: data || null,
    });
  } catch (err) {
    return res.status(500).json({ error: String(err) });
  }
});

router.post('/profile/avatar', avatarUpload.single('avatar'), async (req, res) => {
  const auth = req.headers.authorization;
  if (!auth) return res.status(401).json({ error: 'missing authorization header' });
  if (!supabaseAdmin) return res.status(503).json({ error: 'profile service unavailable' });
  if (!req.file) return res.status(400).json({ error: 'avatar image is required' });

  try {
    const userResp = await fetch(`${SUPABASE_URL}/auth/v1/user`, {
      headers: {
        apikey: SUPABASE_ANON_KEY,
        Authorization: auth,
      },
    });
    const userData = await userResp.json();
    if (!userResp.ok || !userData?.id) {
      return res.status(userResp.status).json(userData);
    }

    const uploadedAvatar = await uploadAvatarToSupabase(
      req.file,
      userData.id,
    );
    const avatarUrl = uploadedAvatar.url;

    const { data, error } = await supabaseAdmin
      .from('profiles')
      .upsert(
        [
          {
            auth_uid: userData.id,
            email: userData.email || '',
            avatar_url: avatarUrl,
          },
        ],
        { onConflict: 'auth_uid' }
      )
      .select('auth_uid,email,full_name,phone,country,city,destination_slug,date_of_birth,role,avatar_url,created_at')
      .maybeSingle();

    if (error) {
      await supabaseAdmin.storage
        .from('avatars')
        .remove([uploadedAvatar.storagePath]);

      return res.status(400).json({ error: error.message });
    }

    return res.status(200).json({
      message: 'Avatar updated successfully.',
      profile: data || null,
      avatarUrl,
    });
  } catch (err) {
    return res.status(500).json({ error: String(err) });
  }
});

router.patch('/password', async (req, res) => {
  const auth = req.headers.authorization;
  const password = String(req.body?.password || '').trim();

  if (!auth) return res.status(401).json({ error: 'missing authorization header' });
  if (!password) return res.status(400).json({ error: 'password required' });
  if (password.length < 8) {
    return res.status(400).json({ error: 'password must be at least 8 characters' });
  }

  try {
    const resp = await fetch(`${SUPABASE_URL}/auth/v1/user`, {
      method: 'PUT',
      headers: {
        'Content-Type': 'application/json',
        'apikey': SUPABASE_ANON_KEY,
        'Authorization': auth,
      },
      body: JSON.stringify({ password }),
    });

    const data = await resp.json();
    return res.status(resp.status).json(data);
  } catch (err) {
    return res.status(500).json({ error: String(err) });
  }
});

router.get('/vendor-shops', async (req, res) => {
  if (!supabaseAdmin) return res.status(503).json({ error: 'service unavailable' });
  try {
    const city = String(req.query.city || 'Jericho').trim() || 'Jericho';
    const shops = await loadPublicVendorShops(supabaseAdmin, city);
    return res.status(200).json({ shops });
  } catch (err) {
    return res.status(500).json({ error: String(err) });
  }
});

router.get('/vendor-shops/:id', async (req, res) => {
  if (!supabaseAdmin) return res.status(503).json({ error: 'service unavailable' });
  try {
    const details = await getPublicShopDetails(supabaseAdmin, req.params.id);
    if (!details) return res.status(404).json({ error: 'Shop not found' });
    return res.status(200).json(details);
  } catch (err) {
    return res.status(500).json({ error: String(err) });
  }
});

router.get('/visit-plan', async (req, res) => {
  const auth = req.headers.authorization;
  if (!auth) return res.status(401).json({ error: 'missing authorization header' });

  try {
    const userResp = await fetch(`${SUPABASE_URL}/auth/v1/user`, {
      headers: {
        'apikey': SUPABASE_ANON_KEY,
        'Authorization': auth,
      },
    });

    const userData = await userResp.json();
    if (!userResp.ok || !userData?.id) {
      return res.status(userResp.status).json(userData);
    }

    let profile = null;
    if (supabaseAdmin) {
      const { data, error } = await supabaseAdmin
        .from('profiles')
        .select('id,auth_uid,email,full_name,phone,country,city,destination_slug,date_of_birth,role,avatar_url,created_at')
        .eq('auth_uid', userData.id)
        .maybeSingle();

      if (!error) {
        profile = data || null;
      }
    }

    return res.status(200).json(
      await buildVisitPlan(supabaseAdmin, userData, profile, req.query)
    );
  } catch (err) {
    return res.status(500).json({ error: String(err) });
  }
});

router.get('/visit-hub-stats', async (req, res) => {
  const auth = req.headers.authorization;
  if (!auth) return res.status(401).json({ error: 'missing authorization header' });
  if (!supabaseAdmin) return res.status(503).json({ error: 'stats service unavailable' });

  try {
    const profile = await loadProfileForUser(auth);
    if (!profile) return res.status(401).json({ error: 'unauthorized' });

    const stats = await getVisitHubStats(supabaseAdmin, profile);
    return res.status(200).json({ stats });
  } catch (err) {
    return res.status(500).json({ error: String(err) });
  }
});

router.get('/interests', async (req, res) => {
  if (!supabaseAdmin) return res.status(503).json({ error: 'interests service unavailable' });
  try {
    const { data, error } = await supabaseAdmin
      .from('interests')
      .select('slug, title_en, title_ar, category')
      .order('title_en');
    if (error) return res.status(400).json({ error: error.message });
    return res.status(200).json({ interests: data || [] });
  } catch (err) {
    return res.status(500).json({ error: String(err) });
  }
});

router.get('/landmarks/search', async (req, res) => {
  if (!supabaseAdmin) return res.status(503).json({ error: 'landmark service unavailable' });

  const q = String(req.query.q || '').trim();
  if (q.length < 2) {
    return res.status(200).json({ landmarks: [] });
  }

  try {
    const profile = req.headers.authorization
      ? await loadProfileForUser(req.headers.authorization)
      : null;
    const destinationSlug = profile?.destination_slug ||
      String(req.query.destination_slug || 'jericho-palestine');
    const { data, error } = await supabaseAdmin
      .from('landmarks')
      .select('slug,title_en,title_ar,category,image_url,destination_slug')
      .eq('is_active', true)
      .eq('destination_slug', destinationSlug)
      .or(`slug.ilike.%${q}%,title_en.ilike.%${q}%,title_ar.ilike.%${q}%`)
      .order('priority_score', { ascending: false })
      .limit(12);

    if (error) return res.status(400).json({ error: error.message });
    return res.status(200).json({ landmarks: data || [] });
  } catch (err) {
    return res.status(500).json({ error: String(err) });
  }
});

router.get('/landmarks/:slug', async (req, res) => {
  if (!supabaseAdmin) return res.status(503).json({ error: 'landmark service unavailable' });

  try {
    const profile = req.headers.authorization
      ? await loadProfileForUser(req.headers.authorization)
      : null;
    const landmark = await getLandmarkBySlug(
      supabaseAdmin,
      req.params.slug,
      profile?.destination_slug || String(req.query.destination_slug || 'jericho-palestine')
    );
    if (!landmark) return res.status(404).json({ error: 'landmark not found' });
    return res.status(200).json({ landmark });
  } catch (err) {
    return res.status(500).json({ error: String(err) });
  }
});

router.get('/landmarks/:slug/reviews', async (req, res) => {
  if (!supabaseAdmin) return res.status(503).json({ error: 'reviews service unavailable' });
  try {
    const profile = req.headers.authorization
      ? await loadProfileForUser(req.headers.authorization)
      : null;
    const destinationSlug = profile?.destination_slug ||
      String(req.query.destination_slug || 'jericho-palestine');
    const { data: landmark } = await supabaseAdmin
      .from('landmarks')
      .select('id,destination_slug')
      .eq('slug', req.params.slug)
      .eq('destination_slug', destinationSlug)
      .maybeSingle();
    if (!landmark) return res.status(404).json({ error: 'landmark not found' });

    const { data, error } = await supabaseAdmin
      .from('reviews')
      .select(`
        id, rating, comment, photo_urls, created_at,
        profiles ( full_name )
      `)
      .eq('landmark_id', landmark.id)
      .order('created_at', { ascending: false })
      .limit(20);

    if (error) return res.status(400).json({ error: error.message });
    return res.status(200).json({
      reviews: (data || []).map((r) => ({
        id: r.id,
        rating: r.rating,
        comment: r.comment,
        photoUrls: Array.isArray(r.photo_urls) ? r.photo_urls : [],
        createdAt: r.created_at,
        authorName: r.profiles?.full_name || 'Visitor',
      })),
    });
  } catch (err) {
    return res.status(500).json({ error: String(err) });
  }
});

router.post('/landmarks/:slug/reviews', upload.array('photos', 3), async (req, res) => {
  const auth = req.headers.authorization;
  if (!auth) return res.status(401).json({ error: 'missing authorization header' });
  if (!supabaseAdmin) return res.status(503).json({ error: 'reviews service unavailable' });

  const rating = Number(req.body?.rating);
  const comment = String(req.body?.comment || '').trim();
  const bodyUrls = normalizePhotoUrls(req.body);

  if (!Number.isInteger(rating) || rating < 1 || rating > 5) {
    return res.status(400).json({ error: 'rating must be an integer between 1 and 5' });
  }

  try {
    const profile = await loadProfileForUser(auth);
    if (!profile) return res.status(401).json({ error: 'unauthorized' });

    const { data: landmark, error: landmarkError } = await supabaseAdmin
      .from('landmarks')
      .select('id,destination_slug')
      .eq('slug', req.params.slug)
      .eq('destination_slug', profile.destination_slug || 'jericho-palestine')
      .maybeSingle();

    if (landmarkError) {
      return res.status(400).json({ error: landmarkError.message });
    }

    if (!landmark) {
      return res.status(404).json({ error: 'landmark not found' });
    }

    const uploadedUrls = await publicPhotoUrls(
      supabaseAdmin,
      req.files || []
    );

    const photoUrls = [
      ...uploadedUrls,
      ...bodyUrls,
    ].slice(0, 3);

    const { data, error } = await supabaseAdmin
      .from('reviews')
      .insert({
        profile_id: profile.id,
        landmark_id: landmark.id,
        rating,
        comment: comment || null,
        photo_urls: photoUrls,
      })
      .select('id, rating, comment, photo_urls, created_at')
      .single();

    if (error) return res.status(400).json({ error: error.message });

    return res.status(201).json({
      review: {
        ...data,
        photoUrls: Array.isArray(data.photo_urls) ? data.photo_urls : [],
      },
    });
  } catch (err) {
    console.error('Create review error:', err);
    return res.status(500).json({
      error: err?.message || String(err),
    });
  }
});

router.get('/trip-plans', async (req, res) => {
  const auth = req.headers.authorization;
  if (!auth) return res.status(401).json({ error: 'missing authorization header' });
  if (!supabaseAdmin) return res.status(503).json({ error: 'trip plans service unavailable' });

  try {
    const profile = await loadProfileForUser(auth);
    if (!profile) return res.status(401).json({ error: 'unauthorized' });
    const plans = await listTripPlans(
      supabaseAdmin,
      profile.id,
      profile.destination_slug || 'jericho-palestine'
    );
    return res.status(200).json({ plans });
  } catch (err) {
    return res.status(500).json({ error: String(err) });
  }
});

router.post('/trip-plans', async (req, res) => {
  const auth = req.headers.authorization;
  if (!auth) return res.status(401).json({ error: 'missing authorization header' });
  if (!supabaseAdmin) return res.status(503).json({ error: 'trip plans service unavailable' });

  try {
    const profile = await loadProfileForUser(auth);
    if (!profile) return res.status(401).json({ error: 'unauthorized' });
    const saved = await saveTripPlan(
      supabaseAdmin,
      profile.id,
      profile.destination_slug || 'jericho-palestine',
      req.body || {}
    );
    return res.status(201).json({ plan: saved });
  } catch (err) {
    const status = err.status || 500;
    return res.status(status).json({ error: err.message || String(err) });
  }
});

router.delete('/trip-plans/:id', async (req, res) => {
  const auth = req.headers.authorization;
  if (!auth) return res.status(401).json({ error: 'missing authorization header' });
  if (!supabaseAdmin) return res.status(503).json({ error: 'trip plans service unavailable' });

  try {
    const profile = await loadProfileForUser(auth);
    if (!profile) return res.status(401).json({ error: 'unauthorized' });
    const result = await deleteTripPlan(supabaseAdmin, profile.id, req.params.id);
    return res.status(200).json(result);
  } catch (err) {
    const status = err.status || 500;
    return res.status(status).json({ error: err.message || String(err) });
  }
});

router.get('/plan-preferences', async (req, res) => {
  const auth = req.headers.authorization;
  if (!auth) return res.status(401).json({ error: 'missing authorization header' });
  if (!supabaseAdmin) return res.status(503).json({ error: 'preferences service unavailable' });

  try {
    const profile = await loadProfileForUser(auth);
    if (!profile) return res.status(401).json({ error: 'unauthorized' });

    const { data, error } = await supabaseAdmin
      .from('user_plan_preferences')
      .select('*')
      .eq('profile_id', profile.id)
      .maybeSingle();

    if (error) return res.status(400).json({ error: error.message });
    return res.status(200).json({ preferences: data || null });
  } catch (err) {
    return res.status(500).json({ error: String(err) });
  }
});

router.put('/plan-preferences', async (req, res) => {
  const auth = req.headers.authorization;
  if (!auth) return res.status(401).json({ error: 'missing authorization header' });
  if (!supabaseAdmin) return res.status(503).json({ error: 'preferences service unavailable' });

  const body = req.body || {};
  const allowedDurations = new Set(['short', 'half_day', 'full_day']);
  const allowedBudgets = new Set(['low', 'medium', 'high', 'flexible']);
  const allowedTripTypes = new Set([
    'balanced', 'heritage', 'scenic', 'cultural', 'family', 'educational', 'adventure', 'quick',
  ]);
  const allowedPaces = new Set(['relaxed', 'easy', 'moderate', 'intensive']);

  try {
    const profile = await loadProfileForUser(auth);
    if (!profile) return res.status(401).json({ error: 'unauthorized' });

    const payload = {
      profile_id: profile.id,
      updated_at: new Date().toISOString(),
    };

    if (body.duration && allowedDurations.has(body.duration)) {
      payload.preferred_duration = body.duration;
    }
    if (body.budget && allowedBudgets.has(body.budget)) {
      payload.preferred_budget = body.budget;
    }
    if (body.tripType && allowedTripTypes.has(body.tripType)) {
      payload.preferred_trip_type = body.tripType;
    }
    if (body.pace && allowedPaces.has(body.pace)) {
      payload.preferred_pace = body.pace;
    }
    if (body.interests !== undefined) {
      payload.interest_slugs = parseInterests(body.interests);
    }

    const { data, error } = await supabaseAdmin
      .from('user_plan_preferences')
      .upsert([payload], { onConflict: 'profile_id' })
      .select('*')
      .maybeSingle();

    if (error) return res.status(400).json({ error: error.message });
    return res.status(200).json({ preferences: data || null });
  } catch (err) {
    return res.status(500).json({ error: String(err) });
  }
});

async function loadProfileForUser(auth) {
  const userResp = await fetch(`${SUPABASE_URL}/auth/v1/user`, {
    headers: {
      'apikey': SUPABASE_ANON_KEY,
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

module.exports = router;

function buildRecoveryPage() {
  return `<!doctype html>
<html lang="en" dir="rtl">
<head>
  <meta charset="utf-8">
  <meta name="viewport" content="width=device-width,initial-scale=1">
  <title>Reset Password | Tourism App</title>
  <style>
    :root{--bg:#F9FAFB;--primary:#111827;--accent:#22C55E;--muted:#6B7280;--card:#fff;--border:#E5E7EB}
    html,body{margin:0;padding:0;background:var(--bg);font-family:-apple-system,BlinkMacSystemFont,"Segoe UI",Roboto,Arial,"Noto Sans Arabic",sans-serif;color:var(--primary)}
    .wrap{min-height:100vh;display:flex;align-items:center;justify-content:center;padding:24px;box-sizing:border-box}
    .card{width:100%;max-width:720px;background:var(--card);border:1px solid var(--border);border-radius:20px;box-shadow:0 20px 50px rgba(17,24,39,.08);overflow:hidden}
    .hero{background:linear-gradient(135deg,#111827 0%,#1F2937 100%);color:#fff;padding:30px}
    .brand{display:flex;gap:14px;align-items:center}
    .logo{width:50px;height:50px;border-radius:14px;background:#fff;color:var(--primary);display:flex;align-items:center;justify-content:center;font-weight:800}
    .title{margin:0;font-size:22px;font-weight:800}
    .subtitle{margin:6px 0 0;color:rgba(255,255,255,.82);font-size:13px;line-height:1.7}
    .body{padding:30px}
    .headline{margin:0 0 10px;font-size:24px;font-weight:800}
    .lead{margin:0 0 22px;color:var(--muted);line-height:1.9;font-size:15px}
    .panel{background:#FAFAFA;border:1px solid var(--border);border-radius:16px;padding:22px}
    .field{margin-bottom:14px}
    .field label{display:block;margin:0 0 8px;font-size:13px;color:var(--muted);font-weight:600}
    .field input{width:100%;box-sizing:border-box;border:1px solid var(--border);border-radius:14px;padding:14px 16px;font-size:15px;outline:none;background:#fff;color:var(--primary)}
    .field input:focus{border-color:#9CA3AF;box-shadow:0 0 0 4px rgba(17,24,39,.06)}
    .actions{display:flex;gap:12px;flex-wrap:wrap;margin-top:18px}
    .btn{appearance:none;border:0;border-radius:12px;padding:14px 18px;font-weight:800;font-size:15px;cursor:pointer}
    .btn-primary{background:var(--accent);color:#fff;box-shadow:0 10px 20px rgba(34,197,94,.18)}
    .btn-secondary{background:#fff;color:var(--primary);border:1px solid var(--border)}
    .status{margin-top:16px;font-size:14px;line-height:1.8;color:var(--muted)}
    .success{color:#047857}
    .error{color:#B91C1C}
    .foot{padding:20px 30px 30px;border-top:1px solid var(--border);font-size:13px;color:var(--muted);line-height:1.8}
    .hidden{display:none}
    .lang-switch{display:flex;justify-content:flex-end;gap:8px;margin-top:-8px;margin-bottom:18px}
    .lang-btn{border:1px solid var(--border);background:#fff;color:var(--primary);border-radius:999px;padding:8px 14px;font-weight:700;cursor:pointer}
    .lang-btn.active{background:var(--primary);color:#fff;border-color:var(--primary)}
    @media (max-width:560px){.hero,.body,.foot{padding-left:20px;padding-right:20px}.actions{flex-direction:column}.btn{width:100%}}
  </style>
</head>
<body>
  <div class="wrap">
    <div class="card">
      <div class="lang-switch">
        <button id="lang-en" class="lang-btn" type="button">EN</button>
        <button id="lang-ar" class="lang-btn" type="button">AR</button>
      </div>
      <div class="hero" dir="rtl">
        <div class="brand">
          <div class="logo">VJ</div>
          <div>
            <p class="title">Tourism App</p>
            <p class="subtitle">استعادة آمنة لكلمة المرور عبر الرابط المرسل إلى بريدك الإلكتروني</p>
          </div>
        </div>
      </div>
      <div class="body" dir="rtl">
        <h1 class="headline">Reset Password</h1>
        <p class="lead">اكتب كلمة مرور جديدة وآمنة لحسابك. إذا كان الرابط صالحًا، سيتم تحديث كلمة المرور فورًا ثم يمكنك تسجيل الدخول من التطبيق.</p>
        <div class="panel">
          <div class="field">
            <label for="password">New Password</label>
            <input id="password" type="password" placeholder="Enter a new password">
          </div>
          <div class="field">
            <label for="confirm">Confirm Password</label>
            <input id="confirm" type="password" placeholder="Re-enter the new password">
          </div>
          <div class="actions">
            <button id="submit" class="btn btn-primary">Update Password</button>
            <button id="clear" class="btn btn-secondary">Clear</button>
          </div>
          <div id="status" class="status"></div>
        </div>
      </div>
      <div class="foot" dir="rtl">
        إذا لم تطلب إعادة تعيين كلمة المرور، يمكنك تجاهل هذه الصفحة.
      </div>
    </div>
  </div>

  <script>
    const SUPABASE_URL = ${JSON.stringify(SUPABASE_URL || '')};
    const SUPABASE_ANON_KEY = ${JSON.stringify(SUPABASE_ANON_KEY || '')};
    const hash = new URLSearchParams(window.location.hash.replace(/^#/, ''));
    const query = new URLSearchParams(window.location.search);
    const lang = query.get('lang') === 'ar' ? 'ar' : 'en';
    const accessToken = hash.get('access_token') || query.get('access_token');
    const refreshToken = hash.get('refresh_token') || query.get('refresh_token');
    const code = query.get('code');
    const status = document.getElementById('status');
    const submit = document.getElementById('submit');
    const clear = document.getElementById('clear');
    const langEn = document.getElementById('lang-en');
    const langAr = document.getElementById('lang-ar');

    document.documentElement.lang = lang;
    document.documentElement.dir = lang === 'ar' ? 'rtl' : 'ltr';
    document.body.dir = lang === 'ar' ? 'rtl' : 'ltr';
    document.querySelector('.hero').dir = lang === 'ar' ? 'rtl' : 'ltr';
    document.querySelector('.body').dir = lang === 'ar' ? 'rtl' : 'ltr';
    document.querySelector('.foot').dir = lang === 'ar' ? 'rtl' : 'ltr';

    langEn.classList.toggle('active', lang === 'en');
    langAr.classList.toggle('active', lang === 'ar');

    function switchLanguage(nextLang) {
      const next = new URL(window.location.href);
      next.searchParams.set('lang', nextLang);
      window.location.href = next.toString();
    }

    langEn.addEventListener('click', () => switchLanguage('en'));
    langAr.addEventListener('click', () => switchLanguage('ar'));

    function setStatus(message, kind) {
      status.className = 'status ' + (kind || '');
      status.textContent = message;
    }

    async function ensureSession() {
      if (code && window.supabase) {
        const { error } = await window.supabase.auth.exchangeCodeForSession(code);
        if (error) throw error;
        return true;
      }
      if (!accessToken) return false;
      return true;
    }

    clear.addEventListener('click', () => {
      document.getElementById('password').value = '';
      document.getElementById('confirm').value = '';
      setStatus('');
    });

    submit.addEventListener('click', async () => {
      const password = document.getElementById('password').value;
      const confirm = document.getElementById('confirm').value;

      if (!accessToken && !code) {
        setStatus('This recovery link is incomplete. Please open the link from the email again.', 'error');
        return;
      }

      if (!password || password.length < 8) {
        setStatus('Please enter a password with at least 8 characters.', 'error');
        return;
      }

      if (password !== confirm) {
        setStatus('Passwords do not match.', 'error');
        return;
      }

      submit.disabled = true;
      setStatus('Updating your password...', '');

      try {
        if (!accessToken && code && window.supabase) {
          const { error } = await window.supabase.auth.exchangeCodeForSession(code);
          if (error) throw error;
        }

        const token = accessToken || (window.supabase?.auth?.getSession ? (await window.supabase.auth.getSession()).data.session?.access_token : null);
        if (!token) throw new Error('Missing recovery session token.');

        const resp = await fetch(SUPABASE_URL + '/auth/v1/user', {
          method: 'PUT',
          headers: {
            'Content-Type': 'application/json',
            'apikey': SUPABASE_ANON_KEY,
            'Authorization': 'Bearer ' + token
          },
          body: JSON.stringify({ password })
        });

        const data = await resp.json();
        if (!resp.ok) {
          throw new Error(data.error_description || data.msg || data.error || 'Unable to update password.');
        }

        window.location.hash = '';
        setStatus('Password updated successfully. You can now return to the app and sign in.', 'success');
      } catch (error) {
        setStatus(error.message || 'Unable to update password.', 'error');
      } finally {
        submit.disabled = false;
      }
    });

    if (!SUPABASE_URL || !SUPABASE_ANON_KEY) {
      setStatus('Server configuration is incomplete. Please contact support.', 'error');
    } else if (!accessToken && !code) {
      setStatus('Open this page from the password reset email link to continue.', '');
    } else {
      setStatus('Create your new password below.', '');
    }
  </script>
</body>
</html>`;
}
