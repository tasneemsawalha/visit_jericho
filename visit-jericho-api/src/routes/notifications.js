const express = require('express');

const {
  loadProfileForUser,
  supabaseAdmin,
} = require('../middleware/adminAuth');

const router = express.Router();

async function requireUser(req, res, next) {
  const auth = req.headers.authorization;

  if (!auth) {
    return res.status(401).json({
      error: 'missing authorization header',
    });
  }

  if (!supabaseAdmin) {
    return res.status(503).json({
      error: 'auth service unavailable',
    });
  }

  try {
    const profile = await loadProfileForUser(auth);

    if (!profile) {
      return res.status(401).json({
        error: 'unauthorized',
      });
    }

    req.profile = profile;
    req.supabaseAdmin = supabaseAdmin;

    return next();
  } catch (err) {
    return res.status(500).json({
      error: String(err),
    });
  }
}

router.post(
  '/register-device',
  requireUser,
  async (req, res) => {
    try {
      const { token, platform = 'android' } = req.body;

      if (
        typeof token !== 'string' ||
        token.trim().length === 0
      ) {
        return res.status(400).json({
          error: 'FCM token is required',
        });
      }

      const cleanToken = token.trim();

      const { data, error } = await req.supabaseAdmin
        .from('push_notification_tokens')
        .upsert(
          {
            profile_id: req.profile.id,
            token: cleanToken,
            platform,
            updated_at: new Date().toISOString(),
          },
          {
            onConflict: 'token',
          }
        )
        .select(
          'id, profile_id, token, platform, created_at, updated_at'
        )
        .single();

      if (error) {
        return res.status(400).json({
          error: error.message,
        });
      }

      return res.status(200).json({
        ok: true,
        device: {
          id: data.id,
          profileId: data.profile_id,
          platform: data.platform,
          createdAt: data.created_at,
          updatedAt: data.updated_at,
        },
      });
    } catch (err) {
      console.error(
        'Register notification device error:',
        err
      );

      return res.status(500).json({
        error: 'Could not register notification device.',
      });
    }
  }
);


router.get(
  '/preferences',
  requireUser,
  async (req, res) => {
    try {
      const { data, error } =
        await req.supabaseAdmin
          .from('notification_preferences')
          .select(
            'order_notifications_enabled, tour_notifications_enabled, guide_booking_notifications_enabled, admin_application_notifications_enabled, vendor_order_notifications_enabled'
          )
          .eq('profile_id', req.profile.id)
          .maybeSingle();

      if (error) {
        return res.status(400).json({
          error: error.message,
        });
      }

      return res.status(200).json({
        orderNotificationsEnabled:
          data?.order_notifications_enabled ?? true,

        tourNotificationsEnabled:
          data?.tour_notifications_enabled ?? true,

        guideBookingNotificationsEnabled:
          data?.guide_booking_notifications_enabled ?? true,

        adminApplicationNotificationsEnabled:
          data?.admin_application_notifications_enabled ?? true,

        vendorOrderNotificationsEnabled:
          data?.vendor_order_notifications_enabled ?? true,
      });
    } catch (err) {
      console.error(
        'Get notification preferences error:',
        err
      );

      return res.status(500).json({
        error:
          'Could not load notification preferences.',
      });
    }
  }
);


router.patch(
  '/preferences',
  requireUser,
  async (req, res) => {
    try {
      const {
        orderNotificationsEnabled,
        tourNotificationsEnabled,
        guideBookingNotificationsEnabled,
        adminApplicationNotificationsEnabled,
        vendorOrderNotificationsEnabled,
      } = req.body || {};

      if (
        orderNotificationsEnabled === undefined &&
        tourNotificationsEnabled === undefined &&
        guideBookingNotificationsEnabled === undefined &&
        adminApplicationNotificationsEnabled === undefined &&
        vendorOrderNotificationsEnabled === undefined
      ) {
        return res.status(400).json({
          error:
            'At least one notification preference is required.',
        });
      }

      if (
        orderNotificationsEnabled !== undefined &&
        typeof orderNotificationsEnabled !== 'boolean'
      ) {
        return res.status(400).json({
          error:
            'orderNotificationsEnabled must be a boolean',
        });
      }

      if (
        tourNotificationsEnabled !== undefined &&
        typeof tourNotificationsEnabled !== 'boolean'
      ) {
        return res.status(400).json({
          error:
            'tourNotificationsEnabled must be a boolean',
        });
      }

      if (
        guideBookingNotificationsEnabled !== undefined &&
        typeof guideBookingNotificationsEnabled !== 'boolean'
      ) {
        return res.status(400).json({
          error:
            'guideBookingNotificationsEnabled must be a boolean',
        });
      }

      if (
        adminApplicationNotificationsEnabled !== undefined &&
        typeof adminApplicationNotificationsEnabled !== 'boolean'
      ) {
        return res.status(400).json({
          error:
            'adminApplicationNotificationsEnabled must be a boolean',
        });
      }

      if (
        vendorOrderNotificationsEnabled !== undefined &&
        typeof vendorOrderNotificationsEnabled !== 'boolean'
      ) {
        return res.status(400).json({
          error:
            'vendorOrderNotificationsEnabled must be a boolean',
        });
      }

      /*
       * Only admins may change admin
       * application notifications.
       */
      if (
        adminApplicationNotificationsEnabled !== undefined &&
        String(req.profile.role || '').toLowerCase() !== 'admin'
      ) {
        return res.status(403).json({
          error:
            'Only admins can change application notification settings.',
        });
      }

      /*
       * Only vendors may change vendor
       * order notifications.
       */
      if (
        vendorOrderNotificationsEnabled !== undefined &&
        String(req.profile.role || '').toLowerCase() !== 'vendor'
      ) {
        return res.status(403).json({
          error:
            'Only vendors can change vendor order notification settings.',
        });
      }

      const {
        data: current,
        error: currentError,
      } = await req.supabaseAdmin
        .from('notification_preferences')
        .select(
          'order_notifications_enabled, tour_notifications_enabled, guide_booking_notifications_enabled, admin_application_notifications_enabled, vendor_order_notifications_enabled'
        )
        .eq('profile_id', req.profile.id)
        .maybeSingle();

      if (currentError) {
        return res.status(400).json({
          error: currentError.message,
        });
      }

      const nextOrderNotifications =
        orderNotificationsEnabled ??
        current?.order_notifications_enabled ??
        true;

      const nextTourNotifications =
        tourNotificationsEnabled ??
        current?.tour_notifications_enabled ??
        true;

      const nextGuideBookingNotifications =
        guideBookingNotificationsEnabled ??
        current?.guide_booking_notifications_enabled ??
        true;

      const nextAdminApplicationNotifications =
        adminApplicationNotificationsEnabled ??
        current?.admin_application_notifications_enabled ??
        true;

      const nextVendorOrderNotifications =
        vendorOrderNotificationsEnabled ??
        current?.vendor_order_notifications_enabled ??
        true;

      const { data, error } =
        await req.supabaseAdmin
          .from('notification_preferences')
          .upsert(
            {
              profile_id: req.profile.id,

              order_notifications_enabled:
                nextOrderNotifications,

              tour_notifications_enabled:
                nextTourNotifications,

              guide_booking_notifications_enabled:
                nextGuideBookingNotifications,

              admin_application_notifications_enabled:
                nextAdminApplicationNotifications,

              vendor_order_notifications_enabled:
                nextVendorOrderNotifications,

              updated_at:
                new Date().toISOString(),
            },
            {
              onConflict: 'profile_id',
            }
          )
          .select(
            'order_notifications_enabled, tour_notifications_enabled, guide_booking_notifications_enabled, admin_application_notifications_enabled, vendor_order_notifications_enabled'
          )
          .single();

      if (error) {
        return res.status(400).json({
          error: error.message,
        });
      }

      return res.status(200).json({
        ok: true,

        orderNotificationsEnabled:
          data.order_notifications_enabled,

        tourNotificationsEnabled:
          data.tour_notifications_enabled,

        guideBookingNotificationsEnabled:
          data.guide_booking_notifications_enabled,

        adminApplicationNotificationsEnabled:
          data.admin_application_notifications_enabled,

        vendorOrderNotificationsEnabled:
          data.vendor_order_notifications_enabled,
      });
    } catch (err) {
      console.error(
        'Update notification preferences error:',
        err
      );

      return res.status(500).json({
        error:
          'Could not update notification preferences.',
      });
    }
  }
);


module.exports = router;