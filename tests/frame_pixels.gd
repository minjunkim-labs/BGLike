extends RefCounted
## 도트 9-slice 상자의 그림에서 면·테두리 색을 읽는다(#980). 색이 PNG에 찍혀 있어 StyleBoxFlat처럼 속성으로 볼 수 없다.


## 가운데 면 색.
static func face(style: StyleBox) -> Color:
	var image: Image = _image(style)
	return image.get_pixel(image.get_width() / 2, image.get_height() / 2)


## 외곽선 안쪽 첫 줄 색. 상태를 뜻하는 테두리다.
static func ring(style: StyleBox) -> Color:
	var image: Image = _image(style)
	return image.get_pixel(image.get_width() / 2, 1)


## 맨 바깥 줄 색. 포커스 테두리가 여기에 있다.
static func edge(style: StyleBox) -> Color:
	var image: Image = _image(style)
	return image.get_pixel(image.get_width() / 2, 0)


static func _image(style: StyleBox) -> Image:
	return (style as StyleBoxTexture).texture.get_image()
