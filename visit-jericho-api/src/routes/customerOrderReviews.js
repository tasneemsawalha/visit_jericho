const express = require('express');

const {
  requireCustomer,
} = require('../middleware/customerAuth');

const {
  supabaseAdmin,
} = require('../middleware/adminAuth');

const {
  getOrderReviewsForCustomer,
  upsertOrderReviewsForCustomer,
  deleteProductReviewForCustomer,
  listPublicProductReviews,
} = require('../services/reviewsService');

const router = express.Router();

/*
 * GET /reviews/products/:productId/reviews
 *
 * جلب تقييمات منتج محدد للعامة.
 */
router.get(
  '/products/:productId/reviews',
  async (req, res) => {
    try {
      const result =
        await listPublicProductReviews(
          supabaseAdmin,
          req.params.productId,
          {
            limit: req.query.limit,
          },
        );

      if (result.error) {
        const statusCode =
            result.error === 'Product not found'
                ? 404
                : 400;

        return res
            .status(statusCode)
            .json({
          error: result.error,
        });
      }

      return res
          .status(200)
          .json(result);
    } catch (error) {
      console.error(
        'Load public product reviews error:',
        error,
      );

      return res
          .status(500)
          .json({
        error:
            error?.message ||
            'Could not load product reviews',
      });
    }
  },
);

/*
 * GET /reviews/orders/:orderId
 *
 * يجلب بيانات الطلب والمنتجات
 * والتقييمات السابقة للزبون.
 */
router.get(
  '/orders/:orderId',
  requireCustomer,
  async (req, res) => {
    try {
      const result =
        await getOrderReviewsForCustomer(
          req.supabaseAdmin,
          req.profile.id,
          req.params.orderId,
        );

      if (result.error) {
        const statusCode =
            result.error ===
                    'Order not found'
                ? 404
                : 400;

        return res
            .status(statusCode)
            .json({
          error: result.error,
        });
      }

      return res.status(200).json(
        result,
      );
    } catch (error) {
      console.error(
        'Load customer reviews error:',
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
 * PUT /reviews/orders/:orderId
 *
 * إنشاء أو تعديل تقييم المحل
 * وتقييمات المنتجات.
 *
 * upsert:
 * أول مرة = إنشاء
 * لاحقًا = تعديل نفس التقييم
 */
router.put(
  '/orders/:orderId',
  requireCustomer,
  async (req, res) => {
    try {
      const result =
        await upsertOrderReviewsForCustomer(
          req.supabaseAdmin,
          req.profile.id,
          req.params.orderId,
          req.body || {},
        );

      if (result.error) {
        const statusCode =
            result.error ===
                    'Order not found'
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
            'Reviews saved successfully',

        ...result,
      });
    } catch (error) {
      console.error(
        'Save customer reviews error:',
        error,
      );

      return res.status(500).json({
        error:
            error?.message ||
            'Could not save reviews',
      });
    }
  },
);


/*
 * حذف تقييم منتج واحد من طلب المستخدم.
 *
 * Full route:
 * DELETE /reviews/orders/:orderId/products/:orderItemId
 */
router.delete(
  '/orders/:orderId/products/:orderItemId',
  requireCustomer,
  async (req, res) => {
    try {
      const result =
        await deleteProductReviewForCustomer(
          req.supabaseAdmin,
          req.profile.id,
          req.params.orderId,
          req.params.orderItemId,
        );

      if (result.error) {
        let status = 400;

        if (
          result.error ===
            'Order not found' ||
          result.error ===
            'Product review not found'
        ) {
          status = 404;
        }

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
        'Delete customer product review error:',
        error,
      );

      return res.status(500).json({
        error:
          error.message ||
          'Could not delete product review',
      });
    }
  },
);

module.exports = router;