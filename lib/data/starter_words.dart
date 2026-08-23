import '../models/word.dart';

/// The 30 starter words: familiar, concrete objects and people a 2-year-old
/// encounters daily. Chosen automatically so the app works out of the box.
///
/// TRANSLATION NOTE FOR PARENTS: these are standard dictionary forms.
/// Please have a fluent Romanian and Spanish speaker glance over this list
/// (it is shown in full in the parent area). Any word can be replaced or
/// corrected in Parent Area > Words.
const List<WordEntry> starterWords = [
  // People — spoken form is replaced by what the child calls each caregiver.
  WordEntry(id: 'mommy', emoji: '👩', en: 'Mommy', ro: 'Mama', es: 'Mamá', familiarity: 3, isCaregiver: true),
  WordEntry(id: 'daddy', emoji: '👨', en: 'Daddy', ro: 'Tata', es: 'Papá', familiarity: 3, isCaregiver: true),
  // Everyday objects.
  WordEntry(id: 'ball', emoji: '⚽', en: 'ball', ro: 'minge', es: 'pelota', familiarity: 3),
  WordEntry(id: 'cup', emoji: '🥤', en: 'cup', ro: 'cană', es: 'taza', familiarity: 3),
  WordEntry(id: 'dog', emoji: '🐶', en: 'dog', ro: 'câine', es: 'perro', familiarity: 3),
  WordEntry(id: 'cat', emoji: '🐱', en: 'cat', ro: 'pisică', es: 'gato', familiarity: 3),
  WordEntry(id: 'shoe', emoji: '👟', en: 'shoe', ro: 'pantof', es: 'zapato', familiarity: 3),
  WordEntry(id: 'sock', emoji: '🧦', en: 'sock', ro: 'șosetă', es: 'calcetín', esVariants: {'usLatino': 'media'}, familiarity: 2),
  WordEntry(id: 'spoon', emoji: '🥄', en: 'spoon', ro: 'lingură', es: 'cuchara', familiarity: 3),
  WordEntry(id: 'apple', emoji: '🍎', en: 'apple', ro: 'măr', es: 'manzana', familiarity: 3),
  WordEntry(id: 'banana', emoji: '🍌', en: 'banana', ro: 'banană', es: 'plátano', esVariants: {'usLatino': 'banana'}, familiarity: 3),
  WordEntry(id: 'milk', emoji: '🥛', en: 'milk', ro: 'lapte', es: 'leche', familiarity: 3),
  WordEntry(id: 'water', emoji: '💧', en: 'water', ro: 'apă', es: 'agua', familiarity: 3),
  WordEntry(id: 'bread', emoji: '🍞', en: 'bread', ro: 'pâine', es: 'pan', familiarity: 3),
  WordEntry(id: 'car', emoji: '🚗', en: 'car', ro: 'mașină', es: 'coche', esVariants: {'mexico': 'carro', 'usLatino': 'carro'}, familiarity: 3),
  WordEntry(id: 'book', emoji: '📖', en: 'book', ro: 'carte', es: 'libro', familiarity: 3),
  WordEntry(id: 'bird', emoji: '🐦', en: 'bird', ro: 'pasăre', es: 'pájaro', familiarity: 2),
  WordEntry(id: 'fish', emoji: '🐟', en: 'fish', ro: 'pește', es: 'pez', familiarity: 2),
  WordEntry(id: 'flower', emoji: '🌸', en: 'flower', ro: 'floare', es: 'flor', familiarity: 2),
  WordEntry(id: 'sun', emoji: '☀️', en: 'sun', ro: 'soare', es: 'sol', familiarity: 3),
  WordEntry(id: 'moon', emoji: '🌙', en: 'moon', ro: 'lună', es: 'luna', familiarity: 2),
  WordEntry(id: 'star', emoji: '⭐', en: 'star', ro: 'stea', es: 'estrella', familiarity: 2),
  WordEntry(id: 'tree', emoji: '🌳', en: 'tree', ro: 'copac', es: 'árbol', familiarity: 2),
  WordEntry(id: 'hat', emoji: '👒', en: 'hat', ro: 'pălărie', es: 'sombrero', esVariants: {'usLatino': 'gorro'}, familiarity: 2),
  WordEntry(id: 'bed', emoji: '🛏️', en: 'bed', ro: 'pat', es: 'cama', familiarity: 3),
  WordEntry(id: 'chair', emoji: '🪑', en: 'chair', ro: 'scaun', es: 'silla', familiarity: 2),
  WordEntry(id: 'teddy', emoji: '🧸', en: 'teddy bear', ro: 'ursuleț', es: 'osito', familiarity: 3),
  WordEntry(id: 'egg', emoji: '🥚', en: 'egg', ro: 'ou', es: 'huevo', familiarity: 2),
  WordEntry(id: 'cookie', emoji: '🍪', en: 'cookie', ro: 'biscuite', es: 'galleta', familiarity: 3),
  WordEntry(id: 'duck', emoji: '🦆', en: 'duck', ro: 'rață', es: 'pato', familiarity: 2),
];

/// Extra familiar home words parents can swap in when a starter word is not
/// relevant in their home, or when the planner needs an easier replacement.
const List<WordEntry> catalogWords = [
  WordEntry(id: 'baby', emoji: '👶', en: 'baby', ro: 'bebeluș', es: 'bebé', familiarity: 3),
  WordEntry(id: 'grandma', emoji: '👵', en: 'grandma', ro: 'bunica', es: 'abuela', familiarity: 3),
  WordEntry(id: 'grandpa', emoji: '👴', en: 'grandpa', ro: 'bunicul', es: 'abuelo', familiarity: 3),
  WordEntry(id: 'bath', emoji: '🛁', en: 'bath', ro: 'baie', es: 'baño', familiarity: 3),
  WordEntry(id: 'keys', emoji: '🔑', en: 'keys', ro: 'chei', es: 'llaves', familiarity: 2),
  WordEntry(id: 'phone', emoji: '📱', en: 'phone', ro: 'telefon', es: 'teléfono', familiarity: 3),
  WordEntry(id: 'cheese', emoji: '🧀', en: 'cheese', ro: 'brânză', es: 'queso', familiarity: 3),
  WordEntry(id: 'juice', emoji: '🧃', en: 'juice', ro: 'suc', es: 'zumo', esVariants: {'mexico': 'jugo', 'usLatino': 'jugo'}, familiarity: 3),
  WordEntry(id: 'bear', emoji: '🐻', en: 'bear', ro: 'urs', es: 'oso', familiarity: 2),
  WordEntry(id: 'cow', emoji: '🐮', en: 'cow', ro: 'vacă', es: 'vaca', familiarity: 2),
  WordEntry(id: 'horse', emoji: '🐴', en: 'horse', ro: 'cal', es: 'caballo', familiarity: 2),
  WordEntry(id: 'truck', emoji: '🚚', en: 'truck', ro: 'camion', es: 'camión', familiarity: 2),
  WordEntry(id: 'train', emoji: '🚂', en: 'train', ro: 'tren', es: 'tren', familiarity: 2),
  WordEntry(id: 'bus', emoji: '🚌', en: 'bus', ro: 'autobuz', es: 'autobús', familiarity: 2),
  WordEntry(id: 'door', emoji: '🚪', en: 'door', ro: 'ușă', es: 'puerta', familiarity: 3),
  WordEntry(id: 'light', emoji: '💡', en: 'light', ro: 'lumină', es: 'luz', familiarity: 3),
  WordEntry(id: 'orange', emoji: '🍊', en: 'orange', ro: 'portocală', es: 'naranja', familiarity: 2),
  WordEntry(id: 'strawberry', emoji: '🍓', en: 'strawberry', ro: 'căpșună', es: 'fresa', familiarity: 2),
  WordEntry(id: 'rain', emoji: '🌧️', en: 'rain', ro: 'ploaie', es: 'lluvia', familiarity: 2),
  WordEntry(id: 'butterfly', emoji: '🦋', en: 'butterfly', ro: 'fluture', es: 'mariposa', familiarity: 1),
];

WordEntry? findWord(String id, {List<WordEntry> custom = const []}) {
  for (final w in [...starterWords, ...catalogWords, ...custom]) {
    if (w.id == id) return w;
  }
  return null;
}
