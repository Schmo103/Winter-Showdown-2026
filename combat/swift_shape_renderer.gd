@tool
class_name SwiftShapeRenderer
extends ShapePartRenderer
## Draws a [ShapePart] as [ShapePartRenderer] does, but can paint it before it is seen. Painting takes
## a few milliseconds, which is a hitch if a whole fighter needs it in the same frame.

## Soft edges are painted for sizes this far apart. Between two of them, nobody sees a difference.
const FEATHER_STEP: float = 1.08

var _paint: PaintMesh


## Returns how far edges fade out on [param canvas]. Unlike [method SoftBrush.feather_on] it stays the
## same while the camera zooms a little, so that fighters who look alike share what is painted.
static func feather_on(canvas: CanvasItem) -> float:
	var feather: float = SoftBrush.feather_on(canvas)
	return pow(FEATHER_STEP, roundf(log(feather) / log(FEATHER_STEP)))


## Paints the shape, unless it is painted already.
func paint_ahead() -> void:
	if _paint == null:
		_paint = _painter.paint(_outline, feather_on(self))
		queue_redraw()


## Forgets what was painted, after the look of the part has changed.
func forget_paint() -> void:
	_paint = null
	queue_redraw()


func _draw() -> void:
	if _paint == null:
		_paint = _painter.paint(_outline, feather_on(self))
	_paint.draw(self)
