/// The curve the player calls before a shot in a shape drill.
enum ShotShape { maxFade, fade, straight, draw, maxDraw }

/// Why a shape shot missed. A straight shot that curves has no type.
enum ShapeMiss { wrongWay, tooLittle, tooMuch }

extension ShotShapeInfo on ShotShape {
  bool get isFade => this == ShotShape.maxFade || this == ShotShape.fade;
  bool get isDraw => this == ShotShape.maxDraw || this == ShotShape.draw;
  bool get curves => this != ShotShape.straight;
}
