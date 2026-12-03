extern number ground_y;
extern number sky_height;
extern number fade_height;
extern number camera_top;

vec4 effect(vec4 color, Image texture, vec2 texture_coords, vec2 screen_coords) {
    vec4 blue = vec4(0.53, 0.80, 0.92, 1.0);
    vec4 transparent = vec4(0.0, 0.0, 0.0, 0.0);

    // sky drawn in world space: heights are measured upwards from ground_y
    number world_y = camera_top + screen_coords.y;
    number height_from_ground = ground_y - world_y;

    if (height_from_ground < sky_height)
        return blue;

    if (height_from_ground > sky_height + fade_height)
        return transparent;

    float factor = (height_from_ground - sky_height) / fade_height;

    return mix(blue, transparent, factor);
}
