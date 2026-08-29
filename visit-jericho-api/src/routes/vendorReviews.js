const express = require('express');

const {
  requireVendor,
} = require('../middleware/vendorAuth');

const {
  getShopByOwnerId,
} = require('../services/vendorShopsService');

const {
  getVendorReviewsSummary,
  listReviewsForVendor,
  replyToShopReviewForVendor,
  replyToProductReviewForVendor,
} = require('../services/reviewsService');

const router = express.Router();

/*
 * التأكد من أن الفندور لديه محل،
 * ثم تخزين بيانات المحل داخل الطلب.
 */
async function loadVendorReviewShop(
  req,
  res,
  next,
) {
  try {
    const shop =
        await getShopByOwnerId(
      req.supabaseAdmin,
      req.profile.id,
    );

    if (!shop) {
      return res.status(404).json({
        error:
            'Shop not found. Complete your shop profile first.',
      });
    }

    req.vendorReviewShop = shop;

    return next();
  } catch (error) {
    console.error(
      'Load vendor review shop error:',
      error,
    );

    return res.status(500).json({
      error:
          error?.message ||
          'Could not load the shop',
    });
  }
}

/*
 * جميع المسارات التالية تحتاج حساب فندور
 * ومحل مرتبط به.
 */
router.use(
  requireVendor,
  loadVendorReviewShop,
);

/*
 * GET /vendor/reviews/summary
 *
 * متوسط وعدد تقييمات المحل والمنتجات.
 */
router.get(
  '/summary',
  async (req, res) => {
    try {
      const summary =
          await getVendorReviewsSummary(
        req.supabaseAdmin,
        req.vendorReviewShop.id,
      );

      return res.status(200).json({
        summary,
      });
    } catch (error) {
      console.error(
        'Vendor reviews summary error:',
        error,
      );

      return res.status(500).json({
        error:
            error?.message ||
            'Could not load reviews summary',
      });
    }
  },
);

/*
 * GET /vendor/reviews
 *
 * أمثلة:
 * /vendor/reviews
 * /vendor/reviews?type=shop
 * /vendor/reviews?type=product
 * /vendor/reviews?type=all&rating=5
 */
router.get(
  '/',
  async (req, res) => {
    try {
      const result =
          await listReviewsForVendor(
        req.supabaseAdmin,
        req.vendorReviewShop.id,
        {
          type:
              req.query.type,
          rating:
              req.query.rating,
        },
      );

      if (result.error) {
        return res.status(400).json({
          error: result.error,
        });
      }

      return res.status(200).json(
        result,
      );
    } catch (error) {
      console.error(
        'Vendor reviews list error:',
        error,
      );

      return res.status(500).json({
        error:
            error?.message ||
            'Could not load reviews',
      });
    }
  },
);

/*
 * PATCH /vendor/reviews/shop/:reviewId/reply
 *
 * إضافة أو تعديل أو حذف رد الفندور
 * على مراجعة المحل.
 *
 * حذف الرد:
 * { "reply": "" }
 */
router.patch(
  '/shop/:reviewId/reply',
  async (req, res) => {
    try {
      const result =
          await replyToShopReviewForVendor(
        req.supabaseAdmin,
        req.vendorReviewShop.id,
        req.params.reviewId,
        req.body?.reply,
      );

      if (result.error) {
        const statusCode =
            result.error ===
                    'Review not found'
                ? 404
                : 400;

        return res
            .status(statusCode)
            .json({
          error: result.error,
        });
      }

      return res.status(200).json({
        message:
            'Reply saved successfully',

        review:
            result.review,
      });
    } catch (error) {
      console.error(
        'Reply to shop review error:',
        error,
      );

      return res.status(500).json({
        error:
            error?.message ||
            'Could not save the reply',
      });
    }
  },
);

/*
 * PATCH /vendor/reviews/product/:reviewId/reply
 *
 * إضافة أو تعديل أو حذف رد الفندور
 * على مراجعة منتج.
 */
router.patch(
  '/product/:reviewId/reply',
  async (req, res) => {
    try {
      const result =
          await replyToProductReviewForVendor(
        req.supabaseAdmin,
        req.vendorReviewShop.id,
        req.params.reviewId,
        req.body?.reply,
      );

      if (result.error) {
        const statusCode =
            result.error ===
                    'Review not found'
                ? 404
                : 400;

        return res
            .status(statusCode)
            .json({
          error: result.error,
        });
      }

      return res.status(200).json({
        message:
            'Reply saved successfully',

        review:
            result.review,
      });
    } catch (error) {
      console.error(
        'Reply to product review error:',
        error,
      );

      return res.status(500).json({
        error:
            error?.message ||
            'Could not save the reply',
      });
    }
  },
);

module.exports = router;