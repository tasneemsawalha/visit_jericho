/// Verified Wikimedia Commons URLs for Jericho landmarks.
/// Paths were resolved via the Commons API (guessed thumb hashes often 404).
class LandmarkImageCatalog {
  static const wikiHeaders = {
    'User-Agent': 'VisitJericho/1.0 (Educational tourism app)',
  };

  static const Map<String, List<String>> galleries = {
    'tell-al-sultan': [
      'https://upload.wikimedia.org/wikipedia/commons/3/31/Tell_es-Sultan.jpg',
      'https://upload.wikimedia.org/wikipedia/commons/2/25/Jericho_Tell_es_Sultan_P1190730.JPG',
      'https://upload.wikimedia.org/wikipedia/commons/f/fe/Tell_es-Sultan%2C_Jericho%2C_Palestine2.jpg',
    ],
    'hisham-palace': [
      'https://upload.wikimedia.org/wikipedia/commons/9/9e/Jericho-Hishams-Palace-K-111.jpg',
      'https://upload.wikimedia.org/wikipedia/commons/1/1c/Jericho-Hishams-Palace-K-114.jpg',
      'https://upload.wikimedia.org/wikipedia/commons/5/53/Jericho-Hishams-Palace-K-191.jpg',
    ],
    'hisham-bathhouse': [
      'https://upload.wikimedia.org/wikipedia/commons/c/c7/Jericho-Hishams-Palace-K-210.jpg',
      'https://upload.wikimedia.org/wikipedia/commons/5/52/Jericho-Hishams-Palace-K-212.jpg',
    ],
    'mount-of-temptation': [
      'https://upload.wikimedia.org/wikipedia/commons/f/f6/Mount_of_Temptation_Monastery%2C_Jericho_-_panoramio.jpg',
      'https://upload.wikimedia.org/wikipedia/commons/5/5b/Monastery_of_the_Temptation_from_Jericho_wall_ruins.jpg',
      'https://upload.wikimedia.org/wikipedia/commons/1/16/Mount_of_Temptation_from_Jericho_%284878885487%29.jpg',
    ],
    'monastery-st-george': [
      'https://upload.wikimedia.org/wikipedia/commons/d/d4/Palestine%2C_Wadi_Qelt%2C_Saint_George_Monastery_%287%29.jpg',
      'https://upload.wikimedia.org/wikipedia/commons/8/88/Saint_George_Monastery_in_Wadi_Qelt.jpg',
      'https://upload.wikimedia.org/wikipedia/commons/2/2a/Wadi_Qelt%2C_2019_%2801%29.jpg',
    ],
    'old-city-jericho': [
      'https://upload.wikimedia.org/wikipedia/commons/8/81/Zacchaeus_Sycamore_Tree_in_Jericho_1517_%28511062591%29.jpg',
      'https://upload.wikimedia.org/wikipedia/commons/4/48/Tree_of_Zacchaeus_sign%2C_Jericho%2C_West_Bank.jpg',
      'https://upload.wikimedia.org/wikipedia/commons/f/f1/%27Story%27_of_the_Jericho_Sycamore_Tree_1518_%28511039682%29.jpg',
    ],
  };

  static List<String> galleryFor(String slug) {
    return List<String>.from(galleries[slug] ?? const []);
  }

  static String? heroFor(String slug) {
    final items = galleryFor(slug);
    return items.isEmpty ? null : items.first;
  }
}
