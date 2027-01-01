/// Générateur pseudo-aléatoire déterministe (mulberry32).
///
/// Une même graine produit toujours la même suite : c'est ce qui permet au
/// défi du jour d'offrir la même grille à tout le monde.
class Prng {
  Prng(int seed) : _state = seed & 0xFFFFFFFF;

  int _state;

  int nextUint32() {
    _state = (_state + 0x6D2B79F5) & 0xFFFFFFFF;
    var t = _state;
    t = mul32(t ^ (t >>> 15), t | 1);
    t ^= (t + mul32(t ^ (t >>> 7), t | 61)) & 0xFFFFFFFF;
    return (t ^ (t >>> 14)) & 0xFFFFFFFF;
  }

  /// Entier dans [0, max).
  int nextInt(int max) {
    assert(max > 0);
    return nextUint32() % max;
  }

  /// Entier dans [min, max] inclus.
  int range(int min, int max) => min + nextInt(max - min + 1);

  double nextDouble() => nextUint32() / 4294967296.0;

  bool nextBool([double probability = 0.5]) => nextDouble() < probability;

  T pick<T>(List<T> items) => items[nextInt(items.length)];

  void shuffle<T>(List<T> items) {
    for (var i = items.length - 1; i > 0; i--) {
      final j = nextInt(i + 1);
      final tmp = items[i];
      items[i] = items[j];
      items[j] = tmp;
    }
  }

  List<T> shuffled<T>(Iterable<T> items) {
    final list = List<T>.of(items);
    shuffle(list);
    return list;
  }
}

/// Produit sur 32 bits, exact aussi en JavaScript, où un entier n'a que 53
/// bits utiles : sans lui, la version web tirerait d'autres grilles.
int mul32(int a, int b) =>
    ((a & 0xFFFF) * b + ((((a >>> 16) * b) & 0xFFFF) << 16)) & 0xFFFFFFFF;

/// Mélange un entier en une graine bien répartie (splitmix32).
int mixSeed(int value) {
  var z = (value + 0x9E3779B9) & 0xFFFFFFFF;
  z = mul32(z ^ (z >>> 16), 0x85EBCA6B);
  z = mul32(z ^ (z >>> 13), 0xC2B2AE35);
  return (z ^ (z >>> 16)) & 0xFFFFFFFF;
}

/// Hachage FNV-1a 32 bits : identique sur toutes les plateformes et versions,
/// contrairement à `String.hashCode`.
int stableHash(String text) {
  var h = 0x811C9DC5;
  for (final unit in text.codeUnits) {
    h = mul32(h ^ unit, 0x01000193);
  }
  return h;
}
