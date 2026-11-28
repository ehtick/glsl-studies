// Append after experiment_common.glsl and the selected scene, in place of
// experiment_render.glsl. Define STUDY to match the scene number.
// Set uTime = 0 except for 23 (1.4) and 25 (pi / .67). White means pass.
out vec4 result;
void main() {
#if STUDY == 22
    bool pass = returned(1.2) > 10. * returned(.70) && returned(2.7) > 10. * returned(2.05)
                && returned(2.7) < returned(1.2);
#elif STUDY == 23
    bool pass = experiment(vec2(-.53,.10)).r > experiment(vec2(.50,.10)).r;
#elif STUDY == 25
    bool pass = experiment(vec2(0.)).g < .10;
#elif STUDY == 29
    bool pass = iceRefraction(radians(22.),.012).g > 10. * iceRefraction(radians(17.),.012).g;
#elif STUDY == 32
    bool pass = abs(airy(0.)-1.) < 1.e-6 && airy(3.831706) < 1.e-8 && airy(5.13562) > .016;
#elif STUDY == 36
    bool pass = all(greaterThan(diffusion(.05,vec3(8.),vec3(.2)),diffusion(.40,vec3(8.),vec3(.2))));
#else
#error Select study 22, 23, 25, 29, 32 or 36.
#endif
    result = vec4(vec3(pass ? 1. : 0.),1.);
}
