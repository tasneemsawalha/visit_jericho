const express = require('express');

const {
  requireVendor,
} = require('../middleware/vendorAuth');

const {
  uploadVendorVerificationDocuments,
  uploadPrivateDocument,
  removePrivateDocuments,
} = require(
  '../services/vendorVerificationUploadService',
);

const {
  requestVendorPhoneOtp,
  confirmVendorPhoneOtp,
} = require(
  '../services/vendorPhoneOtpService',
);

const {
  getOwnerShop,
  getVerificationRowByShopId,
  getVerificationForVendor,
  saveVerificationDraft,
  saveUploadedDocumentPaths,
  submitVerification,
} = require(
  '../services/vendorVerificationService',
);

const router = express.Router();

/*
 * Runs the Multer middleware inside a Promise,
 * allowing us to catch upload errors clearly.
 */
function runDocumentsUpload(req, res) {
  return new Promise((resolve, reject) => {
    uploadVendorVerificationDocuments(
      req,
      res,
      (error) => {
        if (error) {
          reject(error);
          return;
        }

        resolve();
      },
    );
  });
}

function uploadErrorMessage(error) {
  if (!error) {
    return 'Document upload failed';
  }

  if (error.code === 'LIMIT_FILE_SIZE') {
    return (
      'Each document must be 5 MB or smaller'
    );
  }

  if (error.code === 'LIMIT_FILE_COUNT') {
    return (
      'Only two verification documents are allowed'
    );
  }

  if (
    error.code === 'LIMIT_UNEXPECTED_FILE'
  ) {
    return (
      'Unexpected document field. Use identityDocument and businessLicense'
    );
  }

  return (
    error.message ||
    'Document upload failed'
  );
}

function canEditVerification(row) {
  if (!row) {
    return {
      allowed: true,
    };
  }

  if (row.status === 'submitted') {
    return {
      allowed: false,

      error:
        'Verification is already under admin review',
    };
  }

  if (row.status === 'approved') {
    return {
      allowed: false,

      error:
        'Approved verification cannot be edited',
    };
  }

  return {
    allowed: true,
  };
}

/*
 * GET /vendor/verification
 *
 * Returns:
 * - shop verification requirements
 * - current verification application
 */
router.get(
  '/',
  requireVendor,
  async (req, res) => {
    try {
      const result =
        await getVerificationForVendor(
          req.supabaseAdmin,
          req.profile.id,
        );

      if (result.error) {
        return res.status(404).json({
          error: result.error,
        });
      }

      return res.status(200).json(
        result,
      );
    } catch (error) {
      console.error(
        'Get vendor verification error:',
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
 * PUT /vendor/verification
 *
 * Saves:
 * - nationalId
 * - businessLicenseNumber
 *
 * The national ID is hashed by the service.
 */
router.put(
  '/',
  requireVendor,
  async (req, res) => {
    try {
      const result =
        await saveVerificationDraft(
          req.supabaseAdmin,
          req.profile.id,
          req.body || {},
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
        'Save vendor verification draft error:',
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
 * POST /vendor/verification/documents
 *
 * Multipart fields:
 * - identityDocument
 * - businessLicense
 */
router.post(
  '/documents',
  requireVendor,
  async (req, res) => {
    const newlyUploadedPaths = [];

    try {
      /*
       * Multer reads and validates the files.
       */
      await runDocumentsUpload(
        req,
        res,
      );

      const identityDocument =
        req.files
          ?.identityDocument
          ?.[0] || null;

      const businessLicense =
        req.files
          ?.businessLicense
          ?.[0] || null;

      if (
        !identityDocument &&
        !businessLicense
      ) {
        return res.status(400).json({
          error:
            'Select an identity document or business license',
        });
      }

      /*
       * Find the vendor's shop before uploading.
       */
      const shop =
        await getOwnerShop(
          req.supabaseAdmin,
          req.profile.id,
        );

      if (!shop) {
        return res.status(404).json({
          error:
            'Shop not found. Complete your shop profile first.',
        });
      }

      /*
       * Do not upload new files if the application
       * is already under review or approved.
       */
      const currentVerification =
        await getVerificationRowByShopId(
          req.supabaseAdmin,
          shop.id,
        );

      const editCheck =
        canEditVerification(
          currentVerification,
        );

      if (!editCheck.allowed) {
        return res.status(409).json({
          error: editCheck.error,
        });
      }

      let identityDocumentPath;
      let businessLicensePath;

      /*
       * Upload identity document when provided.
       */
      if (identityDocument) {
        const uploaded =
          await uploadPrivateDocument({
            file: identityDocument,
            shopId: shop.id,
            documentType: 'identity',
          });

        identityDocumentPath =
          uploaded.storagePath;

        newlyUploadedPaths.push(
          uploaded.storagePath,
        );
      }

      /*
       * Upload business license when provided.
       */
      if (businessLicense) {
        const uploaded =
          await uploadPrivateDocument({
            file: businessLicense,
            shopId: shop.id,
            documentType: 'license',
          });

        businessLicensePath =
          uploaded.storagePath;

        newlyUploadedPaths.push(
          uploaded.storagePath,
        );
      }

      /*
       * Save the new private paths
       * inside vendor_verifications.
       */
      const result =
        await saveUploadedDocumentPaths(
          req.supabaseAdmin,
          req.profile.id,
          {
            identityDocumentPath,
            businessLicensePath,
          },
        );

      if (result.error) {
        /*
         * Database save failed, so remove the
         * newly uploaded files to avoid orphans.
         */
        await removePrivateDocuments(
          newlyUploadedPaths,
        ).catch((cleanupError) => {
          console.error(
            'Verification upload cleanup error:',
            cleanupError,
          );
        });

        return res.status(400).json({
          error: result.error,
        });
      }

      /*
       * Remove replaced old documents.
       * Failure here does not cancel the successful upload.
       */
      const oldPaths = [];

      if (
        identityDocumentPath &&
        result.previousDocumentPaths
          ?.identityDocumentPath &&
        result.previousDocumentPaths
          .identityDocumentPath !==
          identityDocumentPath
      ) {
        oldPaths.push(
          result.previousDocumentPaths
            .identityDocumentPath,
        );
      }

      if (
        businessLicensePath &&
        result.previousDocumentPaths
          ?.businessLicensePath &&
        result.previousDocumentPaths
          .businessLicensePath !==
          businessLicensePath
      ) {
        oldPaths.push(
          result.previousDocumentPaths
            .businessLicensePath,
        );
      }

      if (oldPaths.length > 0) {
        await removePrivateDocuments(
          oldPaths,
        ).catch((cleanupError) => {
          console.warn(
            'Could not remove replaced vendor documents:',
            cleanupError,
          );
        });
      }

      return res.status(200).json({
        verification:
          result.verification,

        uploaded: {
          identityDocument:
            Boolean(
              identityDocumentPath,
            ),

          businessLicense:
            Boolean(
              businessLicensePath,
            ),
        },
      });
    } catch (error) {
      /*
       * If the second upload fails after the first
       * succeeded, remove anything uploaded in
       * this request.
       */
      if (
        newlyUploadedPaths.length > 0
      ) {
        await removePrivateDocuments(
          newlyUploadedPaths,
        ).catch((cleanupError) => {
          console.error(
            'Verification upload cleanup error:',
            cleanupError,
          );
        });
      }

      const isUploadError =
        error?.name ===
          'MulterError' ||
        Boolean(error?.code) ||
        String(error?.message || '')
          .includes(
            'Only JPEG, PNG, WebP, and PDF',
          ) ||
        String(error?.message || '')
          .includes(
            'does not match its declared type',
          );

      if (isUploadError) {
        return res.status(400).json({
          error:
            uploadErrorMessage(error),
        });
      }

      console.error(
        'Upload vendor verification documents error:',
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
 * POST /vendor/verification/phone/send-code
 *
 * Sends a verification code to the phone
 * saved in the vendor's shop profile.
 *
 * In development mode, the code appears
 * inside the Backend terminal.
 */
router.post(
  '/phone/send-code',
  requireVendor,
  async (req, res) => {
    try {
      const result =
        await requestVendorPhoneOtp(
          req.supabaseAdmin,
          req.profile.id,
          req.body?.phone,
        );

      if (result.error) {
        const isRateLimit =
          result.error.includes('Wait ') ||
          result.error.includes(
            'Too many verification codes',
          );

        return res
          .status(isRateLimit ? 429 : 400)
          .json({
            error: result.error,
          });
      }

      return res.status(200).json(
        result,
      );
    } catch (error) {
      console.error(
        'Send vendor phone OTP error:',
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
 * POST /vendor/verification/phone/confirm
 *
 * Confirms the six-digit OTP code.
 */
router.post(
  '/phone/confirm',
  requireVendor,
  async (req, res) => {
    try {
      const result =
        await confirmVendorPhoneOtp(
          req.supabaseAdmin,
          req.profile.id,
          req.body?.code,
        );

      if (result.error) {
        return res.status(400).json({
          error: result.error,

          attemptsRemaining:
            result.attemptsRemaining,
        });
      }

      return res.status(200).json(
        result,
      );
    } catch (error) {
      console.error(
        'Confirm vendor phone OTP error:',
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
 * POST /vendor/verification/submit
 *
 * Sends the completed application
 * to the admin for review.
 */
router.post(
  '/submit',
  requireVendor,
  async (req, res) => {
    try {
      const result =
        await submitVerification(
          req.supabaseAdmin,
          req.profile.id,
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
        'Submit vendor verification error:',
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