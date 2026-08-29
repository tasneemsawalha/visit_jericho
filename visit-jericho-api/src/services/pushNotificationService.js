const {
  getMessaging,
} = require('./firebaseAdmin');

async function sendPushToProfile(
  supabaseAdmin,
  profileId,
  {
    title,
    body,
    data = {},
  }
) {
  if (!profileId) {
    return {
      sent: 0,
      failed: 0,
      reason: 'missing_profile_id',
    };
  }

  const {
    data: tokenRows,
    error,
  } = await supabaseAdmin
    .from('push_notification_tokens')
    .select('token')
    .eq('profile_id', profileId);

  if (error) {
    throw error;
  }

  const tokens = [
    ...new Set(
      (tokenRows || [])
        .map((row) => row.token)
        .filter(
          (token) =>
            typeof token === 'string' &&
            token.trim().length > 0
        )
    ),
  ];

  if (tokens.length === 0) {
    return {
      sent: 0,
      failed: 0,
      reason: 'no_tokens',
    };
  }

  const stringData =
    Object.fromEntries(
      Object.entries(data)
        .filter(
          ([, value]) =>
            value !== null &&
            value !== undefined
        )
        .map(
          ([key, value]) => [
            key,
            String(value),
          ]
        )
    );

  const response =
  await getMessaging()
    .sendEachForMulticast({
      tokens,

      notification: {
        title,
        body,
      },

      data: stringData,

      android: {
        priority: 'high',
      },
    });

// Print the real Firebase error for every failed token.
response.responses.forEach((item, index) => {
  if (!item.success) {
    console.error('FCM send failure:', {
      profileId,
      tokenSuffix: tokens[index]?.slice(-8),
      code: item.error?.code,
      message: item.error?.message,
    });
  }
});

return {
  sent: response.successCount,
  failed: response.failureCount,
};
}



async function sendOrderPushToProfile(
  supabaseAdmin,
  profileId,
  message
) {
  const {
    data: preferences,
    error,
  } = await supabaseAdmin
    .from('notification_preferences')
    .select('order_notifications_enabled')
    .eq('profile_id', profileId)
    .maybeSingle();

  if (error) {
    throw error;
  }

  const enabled =
    preferences?.order_notifications_enabled ?? true;

  if (!enabled) {
    return {
      sent: 0,
      failed: 0,
      reason: 'order_notifications_disabled',
    };
  }

  return sendPushToProfile(
    supabaseAdmin,
    profileId,
    message
  );
}




async function sendTourPushToProfile(
  supabaseAdmin,
  profileId,
  message
) {
  const {
    data: preferences,
    error,
  } = await supabaseAdmin
    .from('notification_preferences')
    .select('tour_notifications_enabled')
    .eq('profile_id', profileId)
    .maybeSingle();

  if (error) {
    throw error;
  }

  const enabled =
    preferences?.tour_notifications_enabled ?? true;

  if (!enabled) {
    return {
      sent: 0,
      failed: 0,
      reason: 'tour_notifications_disabled',
    };
  }

  return sendPushToProfile(
    supabaseAdmin,
    profileId,
    message
  );
}



async function sendGuideBookingPushToProfile(
  supabaseAdmin,
  profileId,
  message
) {
  const {
    data: preferences,
    error,
  } = await supabaseAdmin
    .from('notification_preferences')
    .select('guide_booking_notifications_enabled')
    .eq('profile_id', profileId)
    .maybeSingle();

  if (error) {
    throw error;
  }

  const enabled =
    preferences?.guide_booking_notifications_enabled ?? true;

  if (!enabled) {
    return {
      sent: 0,
      failed: 0,
      reason: 'guide_booking_notifications_disabled',
    };
  }

  return sendPushToProfile(
    supabaseAdmin,
    profileId,
    message
  );
}

async function sendVendorOrderPushToProfile(
  supabaseAdmin,
  profileId,
  message
) {
  const {
    data: preferences,
    error,
  } = await supabaseAdmin
    .from('notification_preferences')
    .select('vendor_order_notifications_enabled')
    .eq('profile_id', profileId)
    .maybeSingle();

  if (error) {
    throw error;
  }

  const enabled =
    preferences?.vendor_order_notifications_enabled ??
    true;

  if (!enabled) {
    return {
      sent: 0,
      failed: 0,
      reason:
        'vendor_order_notifications_disabled',
    };
  }

  return sendPushToProfile(
    supabaseAdmin,
    profileId,
    message
  );
}
async function sendPushToAdmins(
  supabaseAdmin,
  message
) {
  const {
    data: admins,
    error,
  } = await supabaseAdmin
    .from('profiles')
    .select('id')
    .eq('role', 'admin');

  if (error) {
    throw error;
  }

  const adminIds = [
    ...new Set(
      (admins || [])
        .map((admin) => admin.id)
        .filter(Boolean)
    ),
  ];

  if (adminIds.length === 0) {
    return {
      sent: 0,
      failed: 0,
      reason: 'no_admins',
    };
  }

  let sent = 0;
  let failed = 0;
  let skipped = 0;

  for (const adminId of adminIds) {
    try {
      /*
       * Check whether this admin wants
       * application notifications.
       */
      const {
        data: preferences,
        error: preferencesError,
      } = await supabaseAdmin
        .from('notification_preferences')
        .select(
          'admin_application_notifications_enabled'
        )
        .eq('profile_id', adminId)
        .maybeSingle();

      if (preferencesError) {
        throw preferencesError;
      }

      const enabled =
        preferences
          ?.admin_application_notifications_enabled
        ?? true;

      if (!enabled) {
        skipped += 1;
        continue;
      }

      const result =
        await sendPushToProfile(
          supabaseAdmin,
          adminId,
          message
        );

      sent += result.sent || 0;
      failed += result.failed || 0;
    } catch (error) {
      failed += 1;

      console.error(
        'Admin push error:',
        {
          adminId,
          error: String(error),
        }
      );
    }
  }

  return {
    sent,
    failed,
    skipped,
  };
}


module.exports = {
  sendPushToProfile,
  sendOrderPushToProfile,
  sendTourPushToProfile,
  sendGuideBookingPushToProfile,
  sendVendorOrderPushToProfile,
  sendPushToAdmins,
};