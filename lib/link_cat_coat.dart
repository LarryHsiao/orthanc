import 'dart:math';

/// The fur of the cat that lives in the Link pane.
enum CatCoat {
  orange,
  black,
  calico,
  grey;

  /// The coat of a cat not met before, drawn from [random].
  static CatCoat adopted(Random random) =>
      values[random.nextInt(values.length)];
}
