const express = require('express');

const {
  requireAdmin,
} = require('../middleware/adminAuth');

const {
  getVerificationForAdmin,
  reviewVerification,
} = require(
  '../services/vendorVerificationService',
);

const {
  createSignedDocumentUrl,
} = require(
  '../services/vendorVerificationUploadService',
);

const router = express.Router();

/*
 * All routes in this file require an Admin account.
 */
router.use(requireAdmin);

/*
 * Convert private storage paths into temporary URLs.
 *
 * The private paths themselves are not returned
 * to the Flutter application.
 */
async function addSignedDocumentUrls(
  verification,
) {
  if (!verification) {
    return null;
  }

  const {
    idDocumentPath,
    businessLicensePath,
    ...safeVerification
  } = verification;

  const [
    identityDocumentUrl,
    businessLicenseUrl,
  ] = await Promise.all([
    idDocumentPath
      ? createSignedDocumentUrl(
          idDocumentPath,
          300,
        )
      : Promise.resolve(null),

    businessLicensePath
      ? createSignedDocumentUrl(
          businessLicensePath,
          300,
        )
      : Promise.resolve(null),
  ]);

  return {
    ...safeVerification,

    identityDocumentUrl,
    businessLicenseUrl,

    /*
     * The URLs expire after five minutes.
     */
    documentUrlsExpireInSeconds: 300,
  };
}

/*
 * GET /admin/vendor-verifications/:shopId
 *
 * Returns:
 * - Shop details
 * - Vendor owner details
 * - Verification status
 * - Temporary identity document URL
 * - Temporary business license URL
 */
router.get(
  '/:shopId',
  async (req, res) => {
    try {
      const shopId = String(
        req.params.shopId || '',
      ).trim();

      if (!shopId) {
        return res.status(400).json({
          error: 'Shop ID is required',
        });
      }

      const result =
        await getVerificationForAdmin(
          req.supabaseAdmin,
          shopId,
        );

      if (result.error) {
        const statusCode =
          result.error ===
          'Shop not found'
            ? 404
            : 400;

        return res
          .status(statusCode)
          .json({
            error: result.error,
          });
      }

      const verification =
        await addSignedDocumentUrls(
          result.verification,
        );

      return res.status(200).json({
        shop: result.shop,
        owner: result.owner,
        verification,
      });
    } catch (error) {
      console.error(
        'Get admin vendor verification error:',
        error,
      );

      return res.status(500).json({
        error:
          error?.message ||
          String(error),
      });
    }
  },
);

/*
 * PATCH /admin/vendor-verifications/:shopId/review
 *
 * Allowed statuses:
 * - approved
 * - needs_changes
 * - rejected
 *
 * Examples:
 *
 * {
 *   "status": "approved",
 *   "notes": ""
 * }
 *
 * {
 *   "status": "needs_changes",
 *   "notes": "Please upload a clearer license."
 * }
 */
router.patch(
  '/:shopId/review',
  async (req, res) => {
    try {
      const shopId = String(
        req.params.shopId || '',
      ).trim();

      if (!shopId) {
        return res.status(400).json({
          error: 'Shop ID is required',
        });
      }

      const result =
        await reviewVerification(
          req.supabaseAdmin,
          shopId,
          req.adminProfile.id,
          req.body || {},
        );

      if (result.error) {
        const statusCode =
          result.error ===
          'Vendor verification not found'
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
          result.verification
            ?.status === 'approved'
            ? 'Vendor verification approved'
            : result.verification
                  ?.status ===
                'needs_changes'
              ? 'Changes requested from vendor'
              : 'Vendor verification rejected',

        verification:
          result.verification,
      });
    } catch (error) {
      console.error(
        'Review vendor verification error:',
        error,
      );

      return res.status(500).json({
        error:
          error?.message ||
          String(error),
      });
    }
  },
);

module.exports = router;