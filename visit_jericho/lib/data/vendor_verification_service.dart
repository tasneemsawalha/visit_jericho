import 'package:dio/dio.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';

import '../shared/picked_image.dart';

class VendorVerificationService {
  final Dio _dio;

  final String baseUrl =
      dotenv.env['API_BASE_URL'] ??
      'http://localhost:3000';

  VendorVerificationService() : _dio = Dio() {
    _dio.options.baseUrl = baseUrl;
  }

  Options _auth(String token) {
    return Options(
      validateStatus: (_) => true,
      headers: {
        'Authorization': 'Bearer $token',
      },
    );
  }

  /*
   * Detect the correct content type from
   * the selected document file name.
   */
  DioMediaType _contentTypeForName(
    String fileName,
  ) {
    final name = fileName.toLowerCase();

    if (
      name.endsWith('.jpg') ||
      name.endsWith('.jpeg')
    ) {
      return DioMediaType(
        'image',
        'jpeg',
      );
    }

    if (name.endsWith('.png')) {
      return DioMediaType(
        'image',
        'png',
      );
    }

    if (name.endsWith('.webp')) {
      return DioMediaType(
        'image',
        'webp',
      );
    }

    if (name.endsWith('.pdf')) {
      return DioMediaType(
        'application',
        'pdf',
      );
    }

    throw ArgumentError(
      'Only JPG, PNG, WebP, and PDF files are allowed',
    );
  }

  /*
   * GET /vendor/verification
   *
   * Returns:
   * - Shop requirements
   * - Verification application
   * - Current status
   */
  Future<Response> getVerification(
    String token,
  ) {
    return _dio.get(
      '/vendor/verification',
      options: _auth(token),
    );
  }

  /*
   * PUT /vendor/verification
   *
   * Saves:
   * - National ID
   * - Business license number
   */
  Future<Response> saveDraft(
    String token, {
    String? nationalId,
    String? businessLicenseNumber,
  }) {
    final data = <String, dynamic>{};

    if (nationalId != null) {
      data['nationalId'] =
          nationalId.trim();
    }

    if (businessLicenseNumber != null) {
      data['businessLicenseNumber'] =
          businessLicenseNumber.trim();
    }

    return _dio.put(
      '/vendor/verification',
      options: _auth(token),
      data: data,
    );
  }

  /*
   * POST /vendor/verification/documents
   *
   * At least one document must be provided.
   *
   * Multipart fields:
   * - identityDocument
   * - businessLicense
   */
  Future<Response> uploadDocuments(
    String token, {
    PickedImage? identityDocument,
    PickedImage? businessLicense,
  }) async {
    if (
      identityDocument == null &&
      businessLicense == null
    ) {
      throw ArgumentError(
        'Select at least one document',
      );
    }

    final formData = FormData();

    if (identityDocument != null) {
      formData.files.add(
        MapEntry(
          'identityDocument',
          MultipartFile.fromBytes(
            identityDocument.bytes,
            filename:
                identityDocument.name,
            contentType:
                _contentTypeForName(
              identityDocument.name,
            ),
          ),
        ),
      );
    }

    if (businessLicense != null) {
      formData.files.add(
        MapEntry(
          'businessLicense',
          MultipartFile.fromBytes(
            businessLicense.bytes,
            filename:
                businessLicense.name,
            contentType:
                _contentTypeForName(
              businessLicense.name,
            ),
          ),
        ),
      );
    }

    return _dio.post(
      '/vendor/verification/documents',
      options: _auth(token),
      data: formData,
    );
  }

  /*
   * POST /vendor/verification/phone/send-code
   *
   * The phone parameter is optional because
   * the Backend reads the shop phone.
   */
  Future<Response> sendPhoneCode(
    String token, {
    String? phone,
  }) {
    return _dio.post(
      '/vendor/verification/phone/send-code',
      options: _auth(token),
      data: {
        if (
          phone != null &&
          phone.trim().isNotEmpty
        )
          'phone': phone.trim(),
      },
    );
  }

  /*
   * POST /vendor/verification/phone/confirm
   */
  Future<Response> confirmPhoneCode(
    String token,
    String code,
  ) {
    return _dio.post(
      '/vendor/verification/phone/confirm',
      options: _auth(token),
      data: {
        'code': code.trim(),
      },
    );
  }

  /*
   * POST /vendor/verification/submit
   *
   * Sends the complete application
   * to the Admin.
   */
  Future<Response> submitVerification(
    String token,
  ) {
    return _dio.post(
      '/vendor/verification/submit',
      options: _auth(token),
    );
  }
}