const express = require('express');

const {
  requireCustomer,
} = require('../middleware/customerAuth');

const {
  supabaseAdmin,
} = require('../middleware/adminAuth');

const {
  getShopReviewsSummary,
  listPublicShopReviews,
  getShopReviewForCustomer,
  upsertShopReviewForCustomer,
   deleteShopReviewForCustomer,
} = require('../services/reviewsService');

const router = express.Router();

function errorStatus(message) {
  if (
    message ===
    'Shop not found'
  ) {
    return 404;
  }

  return 400;
}

/*
 * Public shop rating summary.
 *
 * Full route:
 * GET /reviews/shops/:shopId/summary
 *
 * لا يحتاج تسجيل دخول، لذلك يظهر
 * المتوسط وعدد التقييمات لأي مستخدم.
 */
router.get(
  '/shops/:shopId/summary',
  async (req, res) => {
    try {
      if (!supabaseAdmin) {
        return res.status(503).json({
          error:
            'Review service unavailable',
        });
      }

      const result =
        await getShopReviewsSummary(
          supabaseAdmin,
          req.params.shopId,
        );

      if (result.error) {
        return res
          .status(
            errorStatus(
              result.error,
            ),
          )
          .json({
            error:
              result.error,
          });
      }

      return res.status(200).json({
        summary:
          result,
      });
    } catch (error) {
      console.error(
        'Get public shop review summary error:',
        error,
      );

      return res.status(500).json({
        error:
          error.message ||
          'Could not load shop rating summary',
      });
    }
  },
);

/*
 * بيانات تقييم المحل للمستخدم الحالي.
 *
 * Full route:
 * GET /reviews/shops/:shopId/me
 *
 * يرجع:
 * - هل يحق للمستخدم التقييم.
 * - تقييمه السابق.
 * - متوسط وعدد تقييمات المحل.
 */



/*
 * جلب جميع تقييمات المحل للعامة.
 *
 * Full route:
 * GET /reviews/shops/:shopId/reviews
 *
 * يعرض تقييمات كل المستخدمين:
 * visitor / family / student
 */
router.get(
  '/shops/:shopId/reviews',
  async (req, res) => {
    try {
      if (!supabaseAdmin) {
        return res.status(503).json({
          error:
            'Review service unavailable',
        });
      }

      const result =
        await listPublicShopReviews(
          supabaseAdmin,
          req.params.shopId,
          {
            limit:
              req.query.limit,
          },
        );

      if (result.error) {
        return res
          .status(
            errorStatus(
              result.error,
            ),
          )
          .json({
            error:
              result.error,
          });
      }

      return res
        .status(200)
        .json(result);
    } catch (error) {
      console.error(
        'Get public shop reviews error:',
        error,
      );

      return res.status(500).json({
        error:
          error.message ||
          'Could not load shop reviews',
      });
    }
  },
);
router.get(
  '/shops/:shopId/me',
  requireCustomer,
  async (req, res) => {
    try {
      const result =
        await getShopReviewForCustomer(
          req.supabaseAdmin,
          req.profile.id,
          req.params.shopId,
        );

      if (result.error) {
        return res
          .status(
            errorStatus(
              result.error,
            ),
          )
          .json({
            error:
              result.error,
          });
      }

      return res
        .status(200)
        .json(result);
    } catch (error) {
      console.error(
        'Get customer shop review error:',
        error,
      );

      return res.status(500).json({
        error:
          error.message ||
          'Could not load shop review',
      });
    }
  },
);

/*
 * إنشاء أو تعديل تقييم المحل.
 *
 * Full route:
 * PUT /reviews/shops/:shopId/me
 *
 * Body:
 * {
 *   "rating": 4,
 *   "comment": "Good shop"
 * }
 */
router.put(
  '/shops/:shopId/me',
  requireCustomer,
  async (req, res) => {
    try {
      const result =
        await upsertShopReviewForCustomer(
          req.supabaseAdmin,
          req.profile.id,
          req.params.shopId,
          req.body || {},
        );

      if (result.error) {
        return res
          .status(
            errorStatus(
              result.error,
            ),
          )
          .json({
            error:
              result.error,
          });
      }

      return res
        .status(200)
        .json(result);
    } catch (error) {
      console.error(
        'Save customer shop review error:',
        error,
      );

      return res.status(500).json({
        error:
          error.message ||
          'Could not save shop review',
      });
    }
  },
);

/*
 * حذف تقييم المستخدم الحالي للمحل.
 *
 * Full route:
 * DELETE /reviews/shops/:shopId/me
 */
router.delete(
  '/shops/:shopId/me',
  requireCustomer,
  async (req, res) => {
    try {
      const result =
        await deleteShopReviewForCustomer(
          req.supabaseAdmin,
          req.profile.id,
          req.params.shopId,
        );

      if (result.error) {
        const status =
          result.error ===
          'Shop review not found'
              ? 404
              : 400;

        return res
          .status(status)
          .json({
            error: result.error,
          });
      }

      return res
        .status(200)
        .json(result);
    } catch (error) {
      console.error(
        'Delete customer shop review error:',
        error,
      );

      return res.status(500).json({
        error:
          error.message ||
          'Could not delete shop review',
      });
    }
  },
);

module.exports = router;