import 'dart:typed_data';

import 'package:flutter/services.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

class CertificateGenerator {
  static final PdfColor _navy = PdfColor.fromHex('#171743');
  static final PdfColor _indigo = PdfColor.fromHex('#5B5FEF');
  static final PdfColor _gold = PdfColor.fromHex('#D9A72E');
  static final PdfColor _lightGold = PdfColor.fromHex('#FFF4CC');
  static final PdfColor _paper = PdfColor.fromHex('#FFFCF5');
  static final PdfColor _muted = PdfColor.fromHex('#6B7280');

  /// نجمة مرسومة داخل الـPDF، لذلك لا تحتاج صورة خارجية.
  static pw.Widget _star({double size = 24, PdfColor? color}) {
    final starColor = color ?? PdfColors.white;

    return pw.Stack(
      alignment: pw.Alignment.center,
      children: [
        pw.Container(
          width: size * 0.34,
          height: size * 0.34,
          decoration: pw.BoxDecoration(
            color: starColor,
            shape: pw.BoxShape.circle,
          ),
        ),
        ...List.generate(8, (index) {
          final angle = index * 3.1415926535 / 4;
          return pw.Transform.rotate(
            angle: angle,
            child: pw.Container(
              width: size * 0.12,
              height: size,
              decoration: pw.BoxDecoration(
                color: starColor,
                borderRadius: pw.BorderRadius.circular(size),
              ),
            ),
          );
        }),
      ],
    );
  }

  /// ميدالية حقيقية الشكل: شريطان + دائرة ذهبية + نجمة.
  static pw.Widget _achievementMedal() {
    return pw.SizedBox(
      width: 96,
      height: 112,
      child: pw.Stack(
        alignment: pw.Alignment.topCenter,
        children: [
          pw.Positioned(
            top: 55,
            left: 24,
            child: pw.Transform.rotate(
              angle: -0.20,
              child: pw.Container(
                width: 24,
                height: 48,
                decoration: pw.BoxDecoration(
                  color: _indigo,
                  borderRadius: pw.BorderRadius.circular(4),
                ),
              ),
            ),
          ),
          pw.Positioned(
            top: 55,
            right: 24,
            child: pw.Transform.rotate(
              angle: 0.20,
              child: pw.Container(
                width: 24,
                height: 48,
                decoration: pw.BoxDecoration(
                  color: PdfColor.fromHex('#3F43C8'),
                  borderRadius: pw.BorderRadius.circular(4),
                ),
              ),
            ),
          ),
          pw.Container(
            width: 78,
            height: 78,
            decoration: pw.BoxDecoration(
              color: _gold,
              shape: pw.BoxShape.circle,
              border: pw.Border.all(
                color: PdfColor.fromHex('#B87F0B'),
                width: 2,
              ),
            ),
            alignment: pw.Alignment.center,
            child: pw.Container(
              width: 61,
              height: 61,
              decoration: pw.BoxDecoration(
                color: _indigo,
                shape: pw.BoxShape.circle,
                border: pw.Border.all(
                  color: _paper,
                  width: 2,
                ),
              ),
              alignment: pw.Alignment.center,
              child: _star(size: 27),
            ),
          ),
        ],
      ),
    );
  }

  static pw.Widget _smallIcon({
    required String kind,
    required PdfColor color,
  }) {
    return pw.Container(
      width: 36,
      height: 36,
      decoration: pw.BoxDecoration(
        color: color,
        shape: pw.BoxShape.circle,
      ),
      alignment: pw.Alignment.center,
      child: _smallGlyph(kind),
    );
  }

  static pw.Widget _smallGlyph(String kind) {
    switch (kind) {
      case 'rank':
        return pw.Text(
          '#',
          style: pw.TextStyle(
            color: PdfColors.white,
            fontSize: 20,
            fontWeight: pw.FontWeight.bold,
          ),
        );

      case 'correct':
        return pw.CustomPaint(
          size: const PdfPoint(19, 15),
          painter: (canvas, size) {
            canvas
              ..setStrokeColor(PdfColors.white)
              ..setLineWidth(2.8)
              ..setLineCap(PdfLineCap.round)
              ..setLineJoin(PdfLineJoin.round)
              ..moveTo(2, 8)
              ..lineTo(7, 3)
              ..lineTo(17, 13)
              ..strokePath();
          },
        );

      case 'badge':
        return pw.Container(
          width: 15,
          height: 15,
          decoration: pw.BoxDecoration(
            color: PdfColors.white,
            borderRadius: pw.BorderRadius.circular(3),
          ),
        );

      case 'points':
      default:
        return _star(size: 18);
    }
  }

  static pw.Widget _statCard({
    required String iconKind,
    required PdfColor iconColor,
    required String value,
    required String label,
    pw.Font? font,
  }) {
    return pw.Container(
      width: 132,
      padding: const pw.EdgeInsets.symmetric(
        horizontal: 12,
        vertical: 11,
      ),
      decoration: pw.BoxDecoration(
        color: PdfColors.white,
        borderRadius: pw.BorderRadius.circular(12),
        border: pw.Border.all(
          color: PdfColor.fromHex('#E5E7EB'),
          width: 0.8,
        ),
      ),
      child: pw.Row(
        children: [
          _smallIcon(kind: iconKind, color: iconColor),
          pw.SizedBox(width: 10),
          pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Text(
                value,
                style: pw.TextStyle(
                  font: font,
                  color: _navy,
                  fontSize: 17,
                  fontWeight: pw.FontWeight.bold,
                ),
              ),
              pw.SizedBox(height: 2),
              pw.Text(
                label,
                style: pw.TextStyle(
                  font: font,
                  color: _muted,
                  fontSize: 8.5,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  static Future<Uint8List> generate({
    required String studentName,
    required int points,
    required int rank,
    required int correct,
    required int badges,
    bool isArabic = false,
  }) async {
    pw.Font? arabicFont;

    if (isArabic) {
      final fontData = await rootBundle.load(
        'assets/fonts/Tajawal-Bold.ttf',
      );
      arabicFont = pw.Font.ttf(fontData);
    }

    final pdf = pw.Document();
    final now = DateTime.now();
    final date = '${now.day}/${now.month}/${now.year}';

    pdf.addPage(
      pw.Page(
        pageFormat: PdfPageFormat.a4.landscape,
        margin: const pw.EdgeInsets.all(18),
        build: (_) {
          final content = pw.Container(
            padding: const pw.EdgeInsets.fromLTRB(34, 24, 34, 21),
            decoration: pw.BoxDecoration(
              color: _paper,
              borderRadius: pw.BorderRadius.circular(18),
              border: pw.Border.all(
                color: _indigo,
                width: 4,
              ),
            ),
            child: pw.Container(
              padding: const pw.EdgeInsets.fromLTRB(25, 18, 25, 16),
              decoration: pw.BoxDecoration(
                borderRadius: pw.BorderRadius.circular(13),
                border: pw.Border.all(
                  color: _gold,
                  width: 1.2,
                ),
              ),
              child: pw.Column(
                children: [
                  pw.Row(
                    mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                    children: [
                      pw.Column(
                        crossAxisAlignment: pw.CrossAxisAlignment.start,
                        children: [
                          pw.Text(
                            'VISIT JERICHO',
                            style: pw.TextStyle(
                              color: _indigo,
                              fontSize: 13,
                              fontWeight: pw.FontWeight.bold,
                            ),
                          ),
                          pw.SizedBox(height: 2),
                          pw.Text(
                            isArabic
                                ? 'مركز التعلّم والرحلات التعليمية'
                                : 'Student Learning & Educational Routes',
                            style: pw.TextStyle(
                              font: arabicFont,
                              color: _muted,
                              fontSize: 8,
                            ),
                          ),
                        ],
                      ),
                      pw.Container(
                        padding: const pw.EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 6,
                        ),
                        decoration: pw.BoxDecoration(
                          color: _lightGold,
                          borderRadius: pw.BorderRadius.circular(18),
                        ),
                        child: pw.Text(
                          date,
                          style: pw.TextStyle(
                            color: _navy,
                            fontSize: 9,
                            fontWeight: pw.FontWeight.bold,
                          ),
                        ),
                      ),
                    ],
                  ),
                  pw.SizedBox(height: 5),
                  _achievementMedal(),
                  pw.Text(
                    isArabic
                        ? 'شهادة إنجاز'
                        : 'Certificate of Achievement',
                    textAlign: pw.TextAlign.center,
                    style: pw.TextStyle(
                      font: arabicFont,
                      color: _navy,
                      fontSize: 29,
                      fontWeight: pw.FontWeight.bold,
                    ),
                  ),
                  pw.SizedBox(height: 5),
                  pw.Container(
                    width: 64,
                    height: 2,
                    color: _gold,
                  ),
                  pw.SizedBox(height: 8),
                  pw.Text(
                    isArabic
                        ? 'تُمنح هذه الشهادة بكل فخر إلى'
                        : 'This certificate is proudly presented to',
                    textAlign: pw.TextAlign.center,
                    style: pw.TextStyle(
                      font: arabicFont,
                      color: _muted,
                      fontSize: 10,
                    ),
                  ),
                  pw.SizedBox(height: 8),
                  pw.Container(
                    width: 410,
                    padding: const pw.EdgeInsets.symmetric(
                      horizontal: 20,
                      vertical: 8,
                    ),
                    decoration: pw.BoxDecoration(
                      color: PdfColors.white,
                      borderRadius: pw.BorderRadius.circular(10),
                      border: pw.Border.all(
                        color: PdfColor.fromHex('#D9DAFF'),
                        width: 1,
                      ),
                    ),
                    child: pw.Text(
                      studentName,
                      textAlign: pw.TextAlign.center,
                      style: pw.TextStyle(
                        font: arabicFont,
                        color: _indigo,
                        fontSize: 24,
                        fontWeight: pw.FontWeight.bold,
                      ),
                    ),
                  ),
                  pw.SizedBox(height: 8),
               pw.Text(
  isArabic
      ? 'تقديرًا لإكمال المسارات التعليمية بنجاح، وتحقيق $points نقطة، والوصول إلى المرتبة رقم $rank في لوحة المتصدرين.\n\n'
          'يعكس هذا الإنجاز تفانيك وفضولك وشغفك باكتشاف التاريخ والتراث المحلي الغني.'
      : "In recognition of successfully completing the educational routes, "
          "earning $points points, and ranking #$rank on the student leaderboard.\n\n"
          "This achievement reflects your dedication, curiosity, and passion "
          "for discovering rich local history and heritage.",
  textAlign: pw.TextAlign.center,
  style: pw.TextStyle(
    font: arabicFont,
    color: _navy,
    fontSize: 10.5,
    lineSpacing: 3,
  ),

),
                  pw.Spacer(),
                  pw.Row(
                    mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                    children: [
                      _statCard(
                        iconKind: 'points',
                        iconColor: _gold,
                        value: '$points',
                        label: isArabic ? 'النقاط' : 'Points',
                        font: arabicFont,
                      ),
                      _statCard(
                        iconKind: 'rank',
                        iconColor: _indigo,
                        value: '#$rank',
                        label: isArabic ? 'الترتيب' : 'Rank',
                        font: arabicFont,
                      ),
                      _statCard(
                        iconKind: 'correct',
                        iconColor: PdfColor.fromHex('#10B981'),
                        value: '$correct',
                        label: isArabic ? 'إجابات صحيحة' : 'Correct',
                        font: arabicFont,
                      ),
                      _statCard(
                        iconKind: 'badge',
                        iconColor: PdfColor.fromHex('#B45309'),
                        value: '$badges',
                        label: isArabic ? 'الشارات' : 'Badges',
                        font: arabicFont,
                      ),
                    ],
                  ),
                  pw.SizedBox(height: 13),
                  pw.Row(
                    children: [
                      pw.Expanded(
                        child: pw.Container(
                          height: 0.8,
                          color: PdfColor.fromHex('#D1D5DB'),
                        ),
                      ),
                      pw.Padding(
                        padding: const pw.EdgeInsets.symmetric(
                          horizontal: 12,
                        ),
                        child: pw.Text(
                          isArabic
                              ? 'تطبيق السياحة  مركز الطالب'
                              : 'Tourism App    Student Hub',
                          style: pw.TextStyle(
                            font: arabicFont,
                            color: _muted,
                            fontSize: 7.5,
                          ),
                        ),
                      ),
                      pw.Expanded(
                        child: pw.Container(
                          height: 0.8,
                          color: PdfColor.fromHex('#D1D5DB'),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          );

          if (!isArabic) return content;

          return pw.Directionality(
            textDirection: pw.TextDirection.rtl,
            child: content,
          );
        },
      ),
    );

    return pdf.save();
  }
}
