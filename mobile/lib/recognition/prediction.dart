class Prediction {
  const Prediction(this.label, this.confidence, this.margin);
  final String label;
  final double confidence;
  final double margin;

  factory Prediction.fromScores(List<double> scores, List<String> labels) {
    if (scores.length != labels.length ||
        scores.length < 2 ||
        scores.any((s) => !s.isFinite || s < 0 || s > 1)) {
      throw const FormatException('Invalid model probabilities.');
    }
    final sum = scores.fold(0.0, (a, b) => a + b);
    if ((sum - 1).abs() > 0.01) {
      throw const FormatException('Expected softmax probabilities.');
    }
    var best = 0;
    for (var i = 1; i < scores.length; i++) {
      if (scores[i] > scores[best]) best = i;
    }
    var second = 0.0;
    for (var i = 0; i < scores.length; i++) {
      if (i != best && scores[i] > second) second = scores[i];
    }
    return Prediction(labels[best], scores[best], scores[best] - second);
  }
}
