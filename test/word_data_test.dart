import 'package:flutter_test/flutter_test.dart';
import 'package:tiny_talker/data/starter_words.dart';

void main() {
  test('exactly 30 starter words, all complete in all three languages', () {
    expect(starterWords, hasLength(30));
    for (final w in starterWords) {
      expect(w.en, isNotEmpty, reason: '${w.id} missing English');
      expect(w.ro, isNotEmpty, reason: '${w.id} missing Romanian');
      expect(w.es, isNotEmpty, reason: '${w.id} missing Spanish');
      expect(w.emoji, isNotEmpty, reason: '${w.id} missing picture');
    }
  });

  test('no duplicate ids across starter and catalog words', () {
    final ids = [...starterWords, ...catalogWords].map((w) => w.id).toList();
    expect(ids.toSet().length, ids.length);
  });

  test('regional Spanish forms are applied consistently', () {
    final car = starterWords.firstWhere((w) => w.id == 'car');
    expect(car.esFor('spain'), 'coche');
    expect(car.esFor('mexico'), 'carro');
    expect(car.esFor('usLatino'), 'carro');
    // Words without regional differences fall back to the base form.
    final dog = starterWords.firstWhere((w) => w.id == 'dog');
    expect(dog.esFor('mexico'), 'perro');
  });
}
