class JerichoFact {
  final String emoji;
  final String categoryEn;
  final String categoryAr;
  final String factEn;
  final String factAr;

  const JerichoFact({
    required this.emoji,
    required this.categoryEn,
    required this.categoryAr,
    required this.factEn,
    required this.factAr,
  });

  String category(bool isArabic) {
    return isArabic ? categoryAr : categoryEn;
  }

  String fact(bool isArabic) {
    return isArabic ? factAr : factEn;
  }
}

const List<JerichoFact> jerichoFacts = [
  JerichoFact(
    emoji: '🏺',
    categoryEn: 'Ancient History',
    categoryAr: 'التاريخ القديم',
    factEn:
        'Jericho is considered one of the oldest continuously inhabited cities in the world.',
    factAr:
        'تُعد أريحا واحدة من أقدم المدن المأهولة بشكل مستمر في العالم.',
  ),
  JerichoFact(
    emoji: '🌴',
    categoryEn: 'Jericho Dates',
    categoryAr: 'تمور أريحا',
    factEn:
        'Jericho is well known for its palm farms and high-quality dates.',
    factAr:
        'تشتهر أريحا بمزارع النخيل وإنتاج التمور عالية الجودة.',
  ),
  JerichoFact(
    emoji: '🏛️',
    categoryEn: 'Hisham’s Palace',
    categoryAr: 'قصر هشام',
    factEn:
        'Hisham’s Palace is famous for its impressive Umayyad architecture and detailed mosaic floors.',
    factAr:
        'يشتهر قصر هشام بعمارته الأموية المميزة وأرضياته الفسيفسائية الدقيقة.',
  ),
  JerichoFact(
    emoji: '⛰️',
    categoryEn: 'Mount of Temptation',
    categoryAr: 'جبل التجربة',
    factEn:
        'The Mount of Temptation overlooks Jericho and offers panoramic views of the city and the Jordan Valley.',
    factAr:
        'يطل جبل التجربة على أريحا ويوفر مشاهد بانورامية للمدينة وغور الأردن.',
  ),
  JerichoFact(
    emoji: '🌊',
    categoryEn: 'The Dead Sea',
    categoryAr: 'البحر الميت',
    factEn:
        'The Dead Sea near Jericho is located at the lowest land elevation on Earth.',
    factAr:
        'يقع البحر الميت بالقرب من أريحا في أخفض منطقة يابسة على سطح الأرض.',
  ),
  JerichoFact(
    emoji: '💧',
    categoryEn: 'Ein Al-Sultan',
    categoryAr: 'عين السلطان',
    factEn:
        'Ein Al-Sultan Spring has supplied water to the Jericho area for thousands of years.',
    factAr:
        'زوّدت عين السلطان منطقة أريحا بالمياه منذ آلاف السنين.',
  ),
  JerichoFact(
    emoji: '🏺',
    categoryEn: 'Tell es-Sultan',
    categoryAr: 'تل السلطان',
    factEn:
        'Tell es-Sultan contains archaeological remains from some of the earliest settlements in Jericho.',
    factAr:
        'يحتوي تل السلطان على بقايا أثرية تعود إلى بعض أقدم التجمعات السكانية في أريحا.',
  ),
  JerichoFact(
    emoji: '☀️',
    categoryEn: 'Jericho Climate',
    categoryAr: 'مناخ أريحا',
    factEn:
        'Jericho has a warm climate that makes it a popular winter destination.',
    factAr:
        'تتميز أريحا بمناخ دافئ يجعلها وجهة مفضلة خلال فصل الشتاء.',
  ),
  JerichoFact(
    emoji: '🌿',
    categoryEn: 'Jericho Oasis',
    categoryAr: 'واحة أريحا',
    factEn:
        'Jericho is often described as an oasis because of its springs, palm trees, and fertile agricultural land.',
    factAr:
        'غالبًا ما توصف أريحا بأنها واحة بسبب ينابيعها وأشجار النخيل وأراضيها الزراعية الخصبة.',
  ),
  JerichoFact(
    emoji: '🚡',
    categoryEn: 'Jericho Cable Car',
    categoryAr: 'تلفريك أريحا',
    factEn:
        'The Jericho cable car connects the city area with the Mount of Temptation.',
    factAr:
        'يربط تلفريك أريحا منطقة المدينة بجبل التجربة.',
  ),
];