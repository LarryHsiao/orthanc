import 'dart:math';

/// The fur of the cat that lives in the Link pane. One is drawn at random
/// the first time the cat is shown, and kept from then on.
enum CatCoat {
  orange,
  black,
  calico,
  grey;

  /// The coat of a cat not met before.
  static CatCoat adopted(Random random) =>
      values[random.nextInt(values.length)];
}
