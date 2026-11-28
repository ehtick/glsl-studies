// Half Filled Tumbler
const float liquidIOR = 1.333, inclusionIOR = 1.0;
const vec3 liquidAbsorption = vec3(0.012, 0.004, 0.002);
const vec3 inclusionAbsorption = vec3(0.);
const bool dispersive = false;
Media regions(vec3 p) {
    Vessel v = cup(p, .67, .073, 1.57, .056, .13);
    return filled(v, p, .79, .045);
}
