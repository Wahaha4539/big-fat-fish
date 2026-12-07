extends TileSet

# Create a simple tile set programmatically

func _init():
    # Create basic tiles
    create_tile("grass", Color(0.3, 0.7, 0.3))
    create_tile("buildable", Color(0.5, 0.5, 0.3))
    create_tile("mirror", Color(0.8, 0.8, 1.0))
    create_tile("paddy", Color(0.3, 0.5, 0.3))
    create_tile("fridge_vent", Color(0.3, 0.8, 0.8))

func create_tile(name: String, color: Color):
    var source_id = create_source(0)
    var atlas = get_source(source_id)
    
    # Create a simple tile with color
    var size = Vector2i(64, 64)
    atlas.texture = _create_texture(color, size)
    atlas.texture_region_size = size
    
    # Add alternative tiles for variations
    var tile_id = get_next_source_id()
    add_alternative_tile(tile_id, source_id)

func _create_texture(color: Color, size: Vector2i) -> ImageTexture:
    var image = Image.create(size.x, size.y, false, Image.FORMAT_RGBA8)
    image.fill(color)
    
    # Add grid lines
    for x in range(size.x):
        image.set_pixel(x, 0, Color(0.2, 0.2, 0.2, 0.5))
        image.set_pixel(x, size.y - 1, Color(0.2, 0.2, 0.2, 0.5))
    
    for y in range(size.y):
        image.set_pixel(0, y, Color(0.2, 0.2, 0.2, 0.5))
        image.set_pixel(size.x - 1, y, Color(0.2, 0.2, 0.2, 0.5))
    
    var texture = ImageTexture.create_from_image(image)
    return texture
