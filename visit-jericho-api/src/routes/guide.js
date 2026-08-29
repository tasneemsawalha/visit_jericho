const express = require('express');
const { requireAuth } = require('../middleware/adminAuth');
const { requireGuide } = require('../middleware/guideAuth');

const {
  sendPushToProfile,
  sendTourPushToProfile,
  sendGuideBookingPushToProfile,
  sendPushToAdmins,
} = require('../services/pushNotificationService');
const {
  applyAsGuide,
  getGuideProfileByProfileId,
  setGuideAvailability,
  listGuideAvailability,
  deleteGuideAvailability,
  listAvailableGuides,
  listPublicGuideAvailability,
  createGuideBooking,
  listVisitorBookings,
  listAssignedBookings,
  updateBookingStatusByGuide,
  shareVisitorLiveLocation,
  stopVisitorLiveLocation,
  getAssignedVisitorLiveLocation,
  confirmBookingPaymentByGuide,
  rateCompletedGuideBooking,
  createGroupTour,
  listGuideGroupTours,
  listPublicGroupTours,
  joinGroupTour,
  listVisitorGroupTours,
  updateGroupTourStatus,
  confirmGroupMemberPayment,
  rateCompletedGroupTour,
  shareGroupTourLiveLocation,
  stopGroupTourLiveLocation,
  getGroupMemberLiveLocation,
} = require('../services/guideService');

const router = express.Router();

// Any signed-in user can submit or view a guide application.
router.post('/apply', requireAuth, async (req, res) => {
  try {
    const result = await applyAsGuide(
      req.supabaseAdmin,
      req.profile.id,
      req.body || {}
    );

    if (result.error) {
      return res.status(400).json({
        error: result.error,
      });
    }

    /*
     * Notify admins after the guide
     * application is submitted successfully.
     */
    try {
      const pushResult =
          await sendPushToAdmins(
        req.supabaseAdmin,
        {
          title: 'New Guide Application 🧑‍🏫',
          body:
              'A new guide application is waiting for review.',
          data: {
            type: 'new_guide_application',
          },
        },
      );

      console.log(
        'New guide application admin push result:',
        pushResult,
      );
    } catch (pushError) {
      /*
       * Push failure must not cancel
       * a successful guide application.
       */
      console.error(
        'New guide application admin push error:',
        pushError,
      );
    }

    return res.status(201).json(result);
  } catch (err) {
    return res.status(500).json({
      error: String(err),
    });
  }
});

router.get('/application', requireAuth, async (req, res) => {
  try {
    const guideProfile = await getGuideProfileByProfileId(req.supabaseAdmin, req.profile.id);
    return res.status(200).json({ guideProfile });
  } catch (err) {
    return res.status(500).json({ error: String(err) });
  }
});

// Visitors choose a guide first. Guides are sorted by highest rating.
router.get('/guides', requireAuth, async (req, res) => {
  try {
    const guides = await listAvailableGuides(
      req.supabaseAdmin,
      req.profile.destination_slug || 'jericho-palestine'
    );
    return res.status(200).json({ guides });
  } catch (err) {
    return res.status(500).json({ error: String(err) });
  }
});


router.get('/guides/:id/group-tours', requireAuth, async (req, res) => {
  try {
    const groupTours = await listPublicGroupTours(req.supabaseAdmin, req.params.id);
    return res.status(200).json({ groupTours });
  } catch (err) {
    return res.status(500).json({ error: String(err) });
  }
});

router.get('/guides/:id/availability', requireAuth, async (req, res) => {
  try {
    const availability = await listPublicGuideAvailability(
      req.supabaseAdmin,
      req.params.id,
      req.query.date ? String(req.query.date) : null
    );
    return res.status(200).json({ availability });
  } catch (err) {
    return res.status(500).json({ error: String(err) });
  }
});

// Visitor/student/family creates a booking. Payment remains pending until PayPal is added.
router.post('/bookings', requireAuth, async (req, res) => {
  try {
    if (req.profile.role === 'guide' || req.profile.role === 'admin') {
      return res.status(403).json({ error: 'Only visitor, student, or family accounts can request a guide.' });
    }
    const result = await createGuideBooking(
  req.supabaseAdmin,
  req.profile.id,
  req.body || {}
);

if (result.error) {
  return res.status(400).json({
    error: result.error,
  });
}

/*
 * Notify the assigned guide after
 * the booking was created successfully.
 */
try {
  const booking = result.booking;

  const guideProfileId =
      result.assignedGuide?.profile_id;

  if (booking && guideProfileId) {
    const pushResult =
   await sendGuideBookingPushToProfile(
      req.supabaseAdmin,
      guideProfileId,
      {
        title: 'New Guide Booking 📅',

        body:
    `You have a new booking on ${booking.booking_date} at ${booking.start_time}.`,

        data: {
          type: 'guide_booking_created',

          bookingId:
              booking.id,

          bookingDate:
              booking.booking_date,

          startTime:
              booking.start_time,
        },
      },
    );

    console.log(
      'Guide booking push result:',
      pushResult,
    );
  }
} catch (pushError) {
  /*
   * Push failure must not cancel
   * a successful guide booking.
   */
  console.error(
    'Guide booking push error:',
    pushError,
  );
}

return res.status(201).json(result);
  } catch (err) {
    return res.status(500).json({ error: String(err) });
  }
});

router.get('/my-bookings', requireAuth, async (req, res) => {
  try {
    const bookings = await listVisitorBookings(req.supabaseAdmin, req.profile.id);
    return res.status(200).json({ bookings });
  } catch (err) {
    return res.status(500).json({ error: String(err) });
  }
});



router.post('/bookings/:id/rate', requireAuth, async (req, res) => {
  try {
    if (req.profile.role === 'guide' || req.profile.role === 'admin') {
      return res.status(403).json({ error: 'Only the visitor can rate this booking.' });
    }

    const result = await rateCompletedGuideBooking(
      req.supabaseAdmin,
      req.profile.id,
      req.params.id,
      req.body?.rating
    );

    if (result.error) return res.status(400).json({ error: result.error });
    return res.status(200).json(result);
  } catch (err) {
    return res.status(500).json({ error: String(err) });
  }
});

// Visitor starts or refreshes live-location sharing for one of their bookings.
router.post('/live-location', requireAuth, async (req, res) => {
  try {
    if (req.profile.role === 'guide' || req.profile.role === 'admin') {
      return res.status(403).json({
        error: 'Only visitor, student, or family accounts can share a booking location.',
      });
    }

    const result = await shareVisitorLiveLocation(
      req.supabaseAdmin,
      req.profile.id,
      req.body || {}
    );

    if (result.error) return res.status(400).json({ error: result.error });
    return res.status(200).json(result);
  } catch (err) {
    return res.status(500).json({ error: String(err) });
  }
});

// Visitor stops sharing location for a booking.
router.delete('/live-location/:bookingId', requireAuth, async (req, res) => {
  try {
    if (req.profile.role === 'guide' || req.profile.role === 'admin') {
      return res.status(403).json({
        error: 'Only the visitor who owns the booking can stop location sharing.',
      });
    }

    const result = await stopVisitorLiveLocation(
      req.supabaseAdmin,
      req.profile.id,
      req.params.bookingId
    );

    if (result.error) return res.status(400).json({ error: result.error });
    return res.status(200).json(result);
  } catch (err) {
    return res.status(500).json({ error: String(err) });
  }
});



router.post('/group-tours/:id/live-location', requireAuth, async (req, res) => {
  try {
    if (req.profile.role === 'guide' || req.profile.role === 'admin') {
      return res.status(403).json({ error: 'Only a participating visitor can share this location.' });
    }
    const result = await shareGroupTourLiveLocation(
      req.supabaseAdmin,
      req.profile.id,
      req.params.id,
      req.body || {}
    );
    if (result.error) return res.status(400).json({ error: result.error });
    return res.status(200).json(result);
  } catch (err) {
    return res.status(500).json({ error: String(err) });
  }
});

router.delete('/group-tours/:id/live-location', requireAuth, async (req, res) => {
  try {
    if (req.profile.role === 'guide' || req.profile.role === 'admin') {
      return res.status(403).json({ error: 'Only a participating visitor can stop this location.' });
    }
    const result = await stopGroupTourLiveLocation(
      req.supabaseAdmin,
      req.profile.id,
      req.params.id
    );
    if (result.error) return res.status(400).json({ error: result.error });
    return res.status(200).json(result);
  } catch (err) {
    return res.status(500).json({ error: String(err) });
  }
});

router.get('/group-tours/:id/members/:memberId/live-location', requireGuide, async (req, res) => {
  try {
    const result = await getGroupMemberLiveLocation(
      req.supabaseAdmin,
      req.profile.id,
      req.params.id,
      req.params.memberId
    );
    if (result.error) return res.status(400).json({ error: result.error });
    return res.status(200).json(result);
  } catch (err) {
    return res.status(500).json({ error: String(err) });
  }
});

router.post(
  '/group-tours/:id/join',
  requireAuth,
  async (req, res) => {
    try {
      if (
        req.profile.role === 'guide' ||
        req.profile.role === 'admin'
      ) {
        return res.status(403).json({
          error: 'Only visitors can join group tours.',
        });
      }

      const result = await joinGroupTour(
        req.supabaseAdmin,
        req.profile.id,
        req.params.id
      );

      if (result.error) {
        return res.status(400).json({
          error: result.error,
        });
      }

      /*
       * Notify the guide after a visitor
       * successfully joins the group tour.
       */
      try {
        const { data: tour, error: tourError } =
          await req.supabaseAdmin
            .from('guide_group_tours')
            .select('id,title,guide_id')
            .eq('id', req.params.id)
            .maybeSingle();

        if (tourError) {
          throw tourError;
        }

        if (tour?.guide_id) {
          const {
            data: guide,
            error: guideError,
          } = await req.supabaseAdmin
            .from('guide_profiles')
            .select('profile_id')
            .eq('id', tour.guide_id)
            .maybeSingle();

          if (guideError) {
            throw guideError;
          }

          if (guide?.profile_id) {
            const pushResult =
           await sendGuideBookingPushToProfile(
                req.supabaseAdmin,
                guide.profile_id,
                {
                  title:
                    'New Group Tour Member 👥',

                  body:
                    `A visitor joined your group tour "${tour.title}".`,

                  data: {
                    type:
                      'group_tour_member_joined',

                    groupTourId:
                      tour.id,

                    memberId:
                      result.membership?.id ?? '',
                  },
                }
              );

            console.log(
              'Group tour join push result:',
              pushResult
            );
          }
        }
      } catch (pushError) {
        /*
         * Push failure must not cancel
         * a successful group-tour join.
         */
        console.error(
          'Group tour join push error:',
          pushError
        );
      }

      return res.status(201).json(result);
    } catch (err) {
      return res.status(500).json({
        error: String(err),
      });
    }
  }
);

router.get('/my-group-tours', requireAuth, async (req, res) => {
  try {
    const groupTours = await listVisitorGroupTours(req.supabaseAdmin, req.profile.id);
    return res.status(200).json({ groupTours });
  } catch (err) {
    return res.status(500).json({ error: String(err) });
  }
});

// Guide-only endpoints.
router.get('/profile', requireGuide, async (req, res) => {
  try {
    const guideProfile = await getGuideProfileByProfileId(req.supabaseAdmin, req.profile.id);
    return res.status(200).json({ guideProfile });
  } catch (err) {
    return res.status(500).json({ error: String(err) });
  }
});

router.post('/availability', requireGuide, async (req, res) => {
  try {
    const result = await setGuideAvailability(req.supabaseAdmin, req.profile.id, req.body || {});
    if (result.error) return res.status(400).json({ error: result.error });
    return res.status(201).json(result);
  } catch (err) {
    return res.status(500).json({ error: String(err) });
  }
});

router.get('/availability', requireGuide, async (req, res) => {
  try {
    const availability = await listGuideAvailability(req.supabaseAdmin, req.profile.id);
    return res.status(200).json({ availability });
  } catch (err) {
    return res.status(500).json({ error: String(err) });
  }
});

router.delete('/availability/:id', requireGuide, async (req, res) => {
  try {
    const result = await deleteGuideAvailability(req.supabaseAdmin, req.profile.id, req.params.id);
    if (result.error) return res.status(400).json({ error: result.error });
    return res.status(200).json(result);
  } catch (err) {
    return res.status(500).json({ error: String(err) });
  }
});



router.post('/group-tours', requireGuide, async (req, res) => {
  try {
    const result = await createGroupTour(req.supabaseAdmin, req.profile.id, req.body || {});
    if (result.error) return res.status(400).json({ error: result.error });
    return res.status(201).json(result);
  } catch (err) {
    return res.status(500).json({ error: String(err) });
  }
});

router.get('/group-tours/mine', requireGuide, async (req, res) => {
  try {
    const groupTours = await listGuideGroupTours(req.supabaseAdmin, req.profile.id);
    return res.status(200).json({ groupTours });
  } catch (err) {
    return res.status(500).json({ error: String(err) });
  }
});

router.patch('/group-tours/:id/status', requireGuide, async (req, res) => {
  try {
    const requestedStatus =
      String(req.body?.status || '').toLowerCase();

    const result = await updateGroupTourStatus(
      req.supabaseAdmin,
      req.profile.id,
      req.params.id,
      requestedStatus
    );

    if (result.error) {
      return res.status(400).json({
        error: result.error,
      });
    }

    /*
     * When the guide starts the group tour,
     * notify every active participant.
     */
    if (requestedStatus === 'in_progress') {
      try {
        const {
          data: members,
          error: membersError,
        } = await req.supabaseAdmin
          .from('guide_group_tour_members')
          .select('visitor_id,status')
          .eq('group_tour_id', req.params.id)
          .neq('status', 'cancelled');

        if (membersError) {
          throw membersError;
        }

        const tourTitle =
          result.groupTour?.title || 'your group tour';

        for (const member of members || []) {
          if (!member.visitor_id) continue;

          const pushResult =
           await sendTourPushToProfile(
              req.supabaseAdmin,
              member.visitor_id,
              {
                title: 'Group Tour Started 📍',
                body:
                  `Your group tour "${tourTitle}" has started. Enjoy your tour!`,
                data: {
                  type: 'group_tour_started',
                  groupTourId: req.params.id,
                  status: 'in_progress',
                },
              }
            );

          console.log(
            'Group tour started push result:',
            {
              visitorId: member.visitor_id,
              ...pushResult,
            }
          );
        }
      } catch (pushError) {
        /*
         * Push failure must not cancel
         * a successful tour start.
         */
        console.error(
          'Group tour started push error:',
          pushError
        );
      }
    }




    if (requestedStatus === 'completed') {
  try {
    const {
      data: members,
      error: membersError,
    } = await req.supabaseAdmin
      .from('guide_group_tour_members')
      .select('visitor_id,status')
      .eq('group_tour_id', req.params.id)
      .neq('status', 'cancelled');

    if (membersError) {
      throw membersError;
    }

    const tourTitle =
      result.groupTour?.title || 'your group tour';

    for (const member of members || []) {
      if (!member.visitor_id) continue;

      const pushResult =
       await sendTourPushToProfile(
          req.supabaseAdmin,
          member.visitor_id,
          {
            title: 'Group Tour Completed ✅',
            body:
              `Your group tour "${tourTitle}" has been completed. You can now complete payment and rating.`,
            data: {
              type: 'group_tour_completed',
              groupTourId: req.params.id,
              status: 'completed',
            },
          }
        );

      console.log(
        'Group tour completed push result:',
        {
          visitorId: member.visitor_id,
          ...pushResult,
        }
      );
    }
  } catch (pushError) {
    console.error(
      'Group tour completed push error:',
      pushError
    );
  }
}


if (requestedStatus === 'cancelled') {
  try {
    const {
      data: members,
      error: membersError,
    } = await req.supabaseAdmin
      .from('guide_group_tour_members')
      .select('visitor_id,status')
      .eq('group_tour_id', req.params.id)
      .neq('status', 'cancelled');

    if (membersError) {
      throw membersError;
    }

    const tourTitle =
      result.groupTour?.title || 'your group tour';

    for (const member of members || []) {
      if (!member.visitor_id) continue;

      const pushResult =
       await sendTourPushToProfile(
          req.supabaseAdmin,
          member.visitor_id,
          {
            title: 'Group Tour Cancelled ❌',
            body:
              `Your group tour "${tourTitle}" has been cancelled by the guide.`,
            data: {
              type: 'group_tour_cancelled',
              groupTourId: req.params.id,
              status: 'cancelled',
            },
          }
        );

      console.log(
        'Group tour cancelled push result:',
        {
          visitorId: member.visitor_id,
          ...pushResult,
        }
      );
    }
  } catch (pushError) {
    console.error(
      'Group tour cancelled push error:',
      pushError
    );
  }
}


    return res.status(200).json(result);
  } catch (err) {
    return res.status(500).json({
      error: String(err),
    });
  }
});

router.post('/group-tours/:id/members/:memberId/rate', requireAuth, async (req, res) => {
  try {
    if (req.profile.role === 'guide' || req.profile.role === 'admin') {
      return res.status(403).json({ error: 'Only the participating visitor can rate this group tour.' });
    }

    const result = await rateCompletedGroupTour(
      req.supabaseAdmin,
      req.profile.id,
      req.params.id,
      req.params.memberId,
      req.body?.rating
    );

    if (result.error) return res.status(400).json({ error: result.error });
    return res.status(200).json(result);
  } catch (err) {
    return res.status(500).json({ error: String(err) });
  }
});

router.post(
  '/group-tours/:id/members/:memberId/confirm-payment',
  requireGuide,
  async (req, res) => {
    try {
      /*
       * Save the visitor profile ID before confirming payment.
       * The service may remove the member after payment + rating
       * are both completed.
       */
      let visitorProfileId = null;

      try {
        const {
          data: member,
          error: memberLookupError,
        } = await req.supabaseAdmin
          .from('guide_group_tour_members')
          .select('visitor_id')
          .eq('id', req.params.memberId)
          .eq('group_tour_id', req.params.id)
          .maybeSingle();

        if (memberLookupError) {
          console.error(
            'Group payment member lookup error:',
            memberLookupError
          );
        } else {
          visitorProfileId =
            member?.visitor_id || null;
        }
      } catch (lookupError) {
        console.error(
          'Group payment member lookup error:',
          lookupError
        );
      }

      const result =
        await confirmGroupMemberPayment(
          req.supabaseAdmin,
          req.profile.id,
          req.params.id,
          req.params.memberId
        );

      if (result.error) {
        return res.status(400).json({
          error: result.error,
        });
      }

      /*
       * Notify the visitor only after
       * payment is confirmed successfully.
       */
      if (visitorProfileId) {
        try {
          const pushResult =
          await sendTourPushToProfile(
              req.supabaseAdmin,
              visitorProfileId,
              {
                title: 'Payment Confirmed 💳',
                body:
                  'Your group tour payment has been confirmed by the guide.',
                data: {
                  type:
                    'group_tour_payment_confirmed',

                  groupTourId:
                    req.params.id,

                  memberId:
                    req.params.memberId,

                  paymentStatus:
                    'paid',
                },
              }
            );

          console.log(
            'Group tour payment push result:',
            {
              visitorId:
                visitorProfileId,
              ...pushResult,
            }
          );
        } catch (pushError) {
          /*
           * Notification failure must not
           * cancel a successful payment confirmation.
           */
          console.error(
            'Group tour payment push error:',
            pushError
          );
        }
      }

      return res.status(200).json(result);
    } catch (err) {
      return res.status(500).json({
        error: String(err),
      });
    }
  }
);

// Guide reads the latest active location for the visitor assigned to this booking.
router.get('/live-location/:bookingId', requireGuide, async (req, res) => {
  try {
    const result = await getAssignedVisitorLiveLocation(
      req.supabaseAdmin,
      req.profile.id,
      req.params.bookingId
    );

    if (result.error) return res.status(400).json({ error: result.error });
    return res.status(200).json(result);
  } catch (err) {
    return res.status(500).json({ error: String(err) });
  }
});

router.post(
  '/assigned-bookings/:id/confirm-payment',
  requireGuide,
  async (req, res) => {
    try {
      /*
       * Save visitor ID before payment confirmation.
       * The booking may be removed after payment + rating
       * are both completed.
       */
      let visitorProfileId = null;

      try {
        const {
          data: booking,
          error: bookingLookupError,
        } = await req.supabaseAdmin
          .from('guide_bookings')
          .select('visitor_id')
          .eq('id', req.params.id)
          .maybeSingle();

        if (bookingLookupError) {
          console.error(
            'Guide payment booking lookup error:',
            bookingLookupError
          );
        } else {
          visitorProfileId =
            booking?.visitor_id || null;
        }
      } catch (lookupError) {
        console.error(
          'Guide payment booking lookup error:',
          lookupError
        );
      }

      const result =
        await confirmBookingPaymentByGuide(
          req.supabaseAdmin,
          req.profile.id,
          req.params.id
        );

      if (result.error) {
        return res.status(400).json({
          error: result.error,
        });
      }

      /*
       * Notify the visitor only after
       * payment was confirmed successfully.
       */
      if (visitorProfileId) {
        try {
          const pushResult =
          await sendTourPushToProfile(
              req.supabaseAdmin,
              visitorProfileId,
              {
                title: 'Payment Confirmed 💳',
                body:
                  'Your guide tour payment has been confirmed by the guide.',
                data: {
                  type:
                    'guide_booking_payment_confirmed',

                  bookingId:
                    req.params.id,

                  paymentStatus:
                    'paid',
                },
              }
            );

          console.log(
            'Guide booking payment push result:',
            {
              visitorId:
                visitorProfileId,
              ...pushResult,
            }
          );
        } catch (pushError) {
          console.error(
            'Guide booking payment push error:',
            pushError
          );
        }
      }

      return res.status(200).json(result);
    } catch (err) {
      return res.status(500).json({
        error: String(err),
      });
    }
  }
);

router.get('/assigned-bookings', requireGuide, async (req, res) => {
  try {
    const bookings = await listAssignedBookings(req.supabaseAdmin, req.profile.id);
    return res.status(200).json({ bookings });
  } catch (err) {
    return res.status(500).json({ error: String(err) });
  }
});

router.patch(
  '/assigned-bookings/:id/start',
  requireGuide,
  async (req, res) => {
    try {
      const result =
        await updateBookingStatusByGuide(
          req.supabaseAdmin,
          req.profile.id,
          req.params.id,
          'in_progress'
        );

      if (result.error) {
        return res.status(400).json({
          error: result.error,
        });
      }

      /*
       * Notify the visitor after the tour
       * starts successfully.
       */
      try {
        const booking = result.booking;

        if (booking?.visitor_id) {
          const pushResult =
           await sendTourPushToProfile(
              req.supabaseAdmin,
              booking.visitor_id,
              {
                title: 'Tour Started 📍',

                body:
                  'Your guide has started the tour. Enjoy your visit!',

                data: {
                  type: 'guide_tour_started',
                  bookingId: booking.id,
                  status: 'in_progress',
                },
              }
            );

          console.log(
            'Guide tour started push result:',
            pushResult
          );
        }
      } catch (pushError) {
        console.error(
          'Guide tour started push error:',
          pushError
        );
      }

      return res.status(200).json(result);
    } catch (err) {
      return res.status(500).json({
        error: String(err),
      });
    }
  }
);

router.patch(
  '/assigned-bookings/:id/complete',
  requireGuide,
  async (req, res) => {
    try {
      const result =
        await updateBookingStatusByGuide(
          req.supabaseAdmin,
          req.profile.id,
          req.params.id,
          'completed'
        );

      if (result.error) {
        return res.status(400).json({
          error: result.error,
        });
      }

      /*
       * Notify the visitor after the tour
       * is completed successfully.
       */
      try {
        const booking = result.booking;

        if (booking?.visitor_id) {
          const pushResult =
          await sendTourPushToProfile(
              req.supabaseAdmin,
              booking.visitor_id,
              {
                title: 'Tour Completed ✅',

                body:
                  'Your tour has been completed. You can now complete payment and rating.',

                data: {
                  type: 'guide_tour_completed',
                  bookingId: booking.id,
                  status: 'completed',
                },
              }
            );

          console.log(
            'Guide tour completed push result:',
            pushResult
          );
        }
      } catch (pushError) {
        console.error(
          'Guide tour completed push error:',
          pushError
        );
      }

      return res.status(200).json(result);
    } catch (err) {
      return res.status(500).json({
        error: String(err),
      });
    }
  }
);

module.exports = router;
