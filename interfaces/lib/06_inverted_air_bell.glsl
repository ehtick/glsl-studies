// Inverted Air Bell
const float liquidIOR = 1.333, inclusionIOR = 1.0;
const vec3 liquidAbsorption = vec3(0.12, 0.03, 0.012);
const vec3 inclusionAbsorption = vec3(0.);
const bool dispersive = false;
Media regions(vec3 p) {
    Vessel tank = cup(p, .81, 0., 1.48, .046, .085);
    Media m = filled(tank, p, 1.14, .026);
    vec3 q = p - vec3(.04, .84, 0.);
    float dome = max(length(q) - .49, -q.y - .20);
    float inner = max(length(q) - .44, -q.y - .24);
    m.field.x = min(m.field.x, max(dome, -inner));
    m.field.y = max(m.field.y, -max(dome, -inner));
    m.field.z = max(inner, .74 - p.y);
    return m;
}
