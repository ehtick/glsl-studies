# Light in participating media

Studies 01–10 each define a density field, a light source, a phase asymmetry and a scattering albedo. The camera integrates through the medium; a second integral follows each light ray to measure how much illumination reaches that point. Analytic masks describe the aperture and slats. A sphere supplies geometric occlusion in the eclipse study.

## Run

Draw a full-screen triangle. Assemble a fragment shader in this order:

1. `#version 300 es`, `precision highp float;` and `precision highp int;`.
2. [Common volume functions](lib/00_common.glsl).
3. One numbered scene from `lib/`.
4. For 01–10 append the [single-scattering renderer](examples/render.glsl). For 11–20 append the [component renderer](examples/components.glsl).

Set `uResolution` in framebuffer pixels and `uTime` in seconds. `uDebug=1` displays camera transmittance from black (opaque) to white (clear). `uReference=1` increases view/light midpoint samples from 64/12 to 144/32. Hero previews use time 1.4.

## Transport in studies 01–10

Each constant-density segment transmits exp(−σₜ Δs). Its source contribution is multiplied by the incoming transmittance and by one minus the segment transmittance. The phase cosine uses the camera ray pointing into the scene and the sample-to-light vector; a positive asymmetry favours looking toward the light. Density is procedural, extinction is scalar, and RGB albedo tints scattered light. Ambient fill follows a second ray towards the sky, with 6 default or 16 reference extinction samples and a residual hemispherical fill. Dense clouds would require multiple scattering for quantitative brightness. The underwater study prescribes its surface light pattern. The interface collection separately computes caustics from geometry. [PBRT on transmittance](https://pbr-book.org/4ed/Volume_Scattering/Transmittance) · [Phase functions](https://pbr-book.org/4ed/Volume_Scattering/Phase_Functions) · [Equation of transfer](https://pbr-book.org/4ed/Light_Transport_II_Volume_Rendering/The_Equation_of_Transfer)

## Numerical checks

Substitute [the slab check](checks/slab.glsl) for the scene and renderer and draw 64 × 32 pixels into an unblended RGBA8 target. White is a pass. RGB check Beer transmittance, accumulated constant source radiance, and angular normalization of the phase function. All 2,048 pixels passed on Chrome WebGL2, Apple M4 / ANGLE Metal.

The table compares the default and finer integrator at 160 × 120, in display-encoded 8-bit channel levels. These differences measure sampling convergence in this model. They do not establish agreement with measured smoke or clouds.

| Study | Light or density experiment | Mean absolute error | 99th percentile |
| --- | --- | ---: | ---: |
| Backlit cumulus | Backlight samples optical depth through the procedural cumulus before it reaches each sample. | 0.465 | 4 |
| Self shadowed plume | A widening, curling smoke column attenuates its own side light and shadows the floor. | 0.187 | 5 |
| Moving oculus | A moving circular aperture projects a beam through heterogeneous fog. | 0.041 | 1 |
| Valley inversion | A shallow extinction layer follows an undulating inversion height. | 0.425 | 4 |
| Vortex ring | A noisy toroidal smoke core leaves its centre optically thinner than its rim. | 0.193 | 3 |
| Slatted window | An inclined bank of slats cuts the direct source into separate shafts. | 0.094 | 1 |
| Sweeping searchlight | A finite, sweeping conical source has inverse-square falloff with a softened source core. | 0.040 | 1 |
| Dust devil | A twisting annular dust column widens with height and absorbs blue light through its albedo. | 0.110 | 3 |
| Underwater shimmer | A prescribed moving surface irradiance pattern creates underwater shafts. | 0.376 | 2 |
| Eclipse shadow | An opaque sphere occludes camera and light rays to form an umbra in haze. | 0.037 | 1 |

## Studies 11–20

Each scene supplies RGB extinction, scattering and emission per unit distance. The renderer integrates each source independently along its own attenuated light path. It sums direct in-scattering, emission, second scattering where enabled, and the attenuated background in linear light. The per-segment integral has a transparent limit equal to the segment length, so an emitting region can remain visible at zero extinction. The twilight limb uses the Rayleigh angular distribution. The other scattering scenes use Henyey–Greenstein. [Equation of transfer](https://pbr-book.org/4ed/Light_Transport_II_Volume_Rendering/The_Equation_of_Transfer)

Use `uDebug=1` for linear RGB transmittance, `2` for direct scattering, `3` for emitted radiance, and `4` for second scattering. The radiance views use the beauty pass's display transform. A black component means the scene supplies no energy to that component.

| Study | What to look for | Mean difference | 99th percentile |
| --- | --- | ---: | ---: |
| [Crossed aerosol beams](lib/11_crossed_aerosol_beams.glsl) | The warm and cool cones overlap. Each source has a separate path through the aerosol. | 0.037 | 1 |
| [Chromatic extinction cells](lib/12_chromatic_extinction_cells.glsl) | The overlap transmits less light than either coloured cell alone. Inspect the transmittance view. | 0.139 | 3 |
| [Auroral curtain](lib/13_auroral_curtain.glsl) | A thin folded sheet emits green below a red fringe. Compare emission with the beauty pass. | 0.000 | 0 |
| [Soot flame](lib/14_soot_flame.glsl) | The cooler soot above the hot filaments absorbs some of their outgoing light. | 0.190 | 5 |
| [Twilight limb](lib/15_twilight_limb.glsl) | A spherical planet occludes both camera and solar rays beneath a thin, chromatically attenuating shell. | 0.020 | 1 |
| [Laser sheet billows](lib/16_laser_sheet_billows.glsl) | The scanning green sheet reveals a cross section of the billows as it moves. | 0.326 | 7 |
| [Embedded lantern](lib/17_embedded_lantern.glsl) | A finite source inside the shell illuminates its denser and thinner regions from within. | 0.417 | 4 |
| [Mist against backdrop](lib/18_mist_against_backdrop.glsl) | Warm side light on the front bank overlaps cool backlight on the rear bank. | 0.023 | 1 |
| [Shock cells](lib/19_shock_cells.glsl) | A chain of contracting and expanding emissive cells decays along the jet. | 0.002 | 0 |
| [Second scatter cloud](lib/20_second_scatter_cloud.glsl) | Switch between direct and second scattering to see the contribution that reaches the shaded lobe. | 0.216 | 2 |

The table compares default and finer sampling at 160 × 120 and time 1.4 in 8-bit display channel levels. For the cloud, fourteen directions (six axis directions weighted 1/15 each and eight diagonals weighted 3/40 each) estimate the angular integral. The finer setting increases secondary ray steps from 4 to 9 and their sun-shadow steps from 4 to 8. Both settings truncate scattering after the second event and share the same directions, so the comparison measures spatial sampling only. The aurora, flame and jet prescribe emissive structures. Their colours and densities are illustrative.

Append [the emission check](checks/emission.glsl) to the common functions and draw 64 × 32 pixels. RGB compare vacuum, thin and absorbing segments with their known integrals. Alpha checks that two contiguous half-segments give the same radiance as a whole segment.
