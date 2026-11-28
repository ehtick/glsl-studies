# Light in participating media

Each study defines a density field, a light source, a phase asymmetry and a scattering albedo. The camera integrates through the medium; a second integral follows each light ray to measure how much illumination reaches that point. Analytic masks describe the aperture and slats. A sphere supplies geometric occlusion in the eclipse study.

## Run

Draw a full-screen triangle. Assemble a fragment shader in this order:

1. `#version 300 es`, `precision highp float;` and `precision highp int;`.
2. [Common volume functions](lib/00_common.glsl).
3. One numbered scene from `lib/`.
4. [Camera and light integrator](examples/render.glsl).

Set `uResolution` in framebuffer pixels and `uTime` in seconds. `uDebug=1` displays camera transmittance from black (opaque) to white (clear). `uReference=1` increases view/light midpoint samples from 64/12 to 144/32. Hero previews use time 1.4.

## Transport and limits

Each constant-density segment transmits exp(−σₜ Δs). Its source contribution is multiplied by the incoming transmittance and by one minus the segment transmittance. The phase cosine uses the camera ray pointing into the scene and the sample-to-light vector; a positive asymmetry favours looking toward the light. Density is procedural, extinction is scalar, and RGB albedo tints scattered light. Ambient fill is an artistic stand-in for illumination from the rest of the sky. Dense clouds would require multiple scattering for quantitative brightness. The underwater study prescribes its surface light pattern. The interface collection separately computes caustics from geometry. [PBRT on transmittance](https://pbr-book.org/4ed/Volume_Scattering/Transmittance) · [Phase functions](https://pbr-book.org/4ed/Volume_Scattering/Phase_Functions) · [Equation of transfer](https://pbr-book.org/4ed/Light_Transport_II_Volume_Rendering/The_Equation_of_Transfer)

## Numerical checks

Substitute [the slab check](checks/slab.glsl) for the scene and renderer and draw 64 × 32 pixels into an unblended RGBA8 target. White is a pass. RGB check Beer transmittance, accumulated constant source radiance, and angular normalization of the phase function. All 2,048 pixels passed on Chrome WebGL2, Apple M4 / ANGLE Metal.

The table compares the default and finer integrator at 192 × 144, in display-encoded 8-bit channel levels. These differences measure sampling convergence in this model. They do not establish agreement with measured smoke or clouds.

| Study | Light or density experiment | Mean absolute error | 99th percentile |
| --- | --- | ---: | ---: |
| Backlit cumulus | Backlight samples optical depth through the procedural cumulus before it reaches each sample. | 0.22 | 3 |
| Self shadowed plume | A widening, curling smoke column attenuates its own side light and shadows the floor. | 0.17 | 5 |
| Moving oculus | A moving circular aperture projects a beam through heterogeneous fog. | 0.02 | 1 |
| Valley inversion | A shallow extinction layer follows an undulating inversion height. | 0.11 | 1 |
| Vortex ring | A noisy toroidal smoke core leaves its centre optically thinner than its rim. | 0.16 | 3 |
| Slatted window | An inclined bank of slats cuts the direct source into separate shafts. | 0.07 | 1 |
| Sweeping searchlight | A finite, sweeping conical source has inverse-square falloff with a softened source core. | 0.04 | 1 |
| Dust devil | A twisting annular dust column widens with height and absorbs blue light through its albedo. | 0.11 | 3 |
| Underwater shimmer | A prescribed moving surface irradiance pattern creates underwater shafts. | 0.33 | 2 |
| Eclipse shadow | An opaque sphere occludes camera and light rays to form an umbra in haze. | 0.03 | 1 |
