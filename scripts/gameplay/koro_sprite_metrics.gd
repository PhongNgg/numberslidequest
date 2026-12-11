class_name KoroSpriteMetrics
extends Resource

## Sprite padding and foot-anchor ratios measured from koro_idle.webp / koro_celebrate.webp.
@export var top_pad_ratio: float = 0.075       # Transparent margin above crystal antlers (58/768)
@export var bottom_pad_ratio: float = 0.084    # Transparent margin below solid foot soles (~64/768)
@export var feet_x_idle: float = 0.435         # Horizontal midpoint between Koro's two feet (koro_idle.webp)
@export var feet_x_cheer: float = 0.465        # Horizontal midpoint in koro_celebrate.webp
