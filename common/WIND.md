# Wind deformation

Prepend `wind.glsl` after the host shader's version and precision declarations. It is a GLSL ES 3.00 source block with no uniforms, textures, mesh layout or entry point. Use the same coordinate system for points, direction, axis and attachment. Apply object-to-world transforms afterwards. The caller owns time, units, phase and stiffness.

For example, a tuft, a hanging strip and an upright stem can share this setup. Choose the attachment and free-end direction for each instance. Zero transverse displacement and twist keep a rigid part still.

```glsl
mat3 frame = windFrame(axisToFreeEnd, windDirection);
vec3 gust = windSample(seconds + instanceOffsetSeconds, 5.0, strength);
vec2 pose = vec2(0.12 * span * gust.x, 0.65 * gust.y);
```

For a mesh vertex, pass its rest position to the forward map. Keep UVs on the original vertex. Recompute lighting normals from deformed tangents or deformed triangle geometry when lighting needs to follow the motion.

```glsl
vec3 displaced = windDeform(position, anchor, frame, span, pose);
```

For an implicit surface such as a hanging cable, evaluate the original distance field at the recovered rest point. For example, a straight cable with rounded caps can use the following entire field lookup in an existing ray marcher. The attachment and span are also its rest segment endpoints in the chosen frame.

```glsl
vec3 rest = windRestPoint(worldPoint, anchor, frame, span, pose);
vec3 cable = transpose(frame) * (rest - anchor);
cable.z -= clamp(cable.z, 0.0, span);
float field = length(cable) - cableRadius;
```

Inflate the rest box on each side by `windPaddingRadius(restRadius, pose)`. For the cable, `restRadius` is its cross-sectional radius. Compute `queryRadius` as the largest perpendicular distance from the axis to any corner of the **expanded** box. Inside that box multiply the original safe distance step by `windMarchScale(queryRadius, span, pose)` for primary and shadow rays. Test the original field value against the hit tolerance. Estimate the world normal by sampling the composed field. Sample procedural texture or density at the rest point to keep detail attached.

The default mapping bends and twists around one straight attachment axis. Coordinates behind the attachment remain fixed. Beyond the flexible span, the entire cross-section follows the tip pose. Multiple attachments, articulated branches or independently moving parts require separate frames or an asset-specific deformation. A renderer with only a finished 2D image would first need geometry or other information about depth and attachments.

Ginkgo uses the same gust sampler, inlined to keep the study standalone. Its curved stalk and asymmetric lobes use a custom spatial map. The other gallery studies can consume the shared functions when integrated into a host. The module does not implicitly change their rendered scenes. [Research and ginkgo validation](../leaves/GINKGO_WIND.md)

## A shared gust across many instances

Use a persistent integer ID for each leaf and sample the field at its **rest attachment in world space**. Use that same result for every vertex of the leaf. The bending frame and displacement still use the object's own coordinates.

```glsl
vec3 waveVector = normalize(worldWindDirection) / gustWavelength;
vec3 gust = windInstanceSample(seconds, 5.0, strength, anchorWorld, waveVector, leafID);
vec2 pose = vec2(0.23 * span * gust.x, 0.8 * gust.y);
vec3 moved = windDeform(restPosition, anchorLocal, frameLocal, span, pose);
```

Supply a positive wavelength in world units and a nonzero direction, or pass a zero wave vector for simultaneous arrival. A wavelength of 12 units and a period of 5 seconds moves the gust front at 2.4 units per second. Nearby anchors receive similar loading. The ID varies bend gain, flutter phase, twist gain and a small response lag. Keep IDs stable across culling, sorting and level of detail. If draw order changes, pass an integer instance attribute instead of using the current draw index. Changing the seed every frame would flicker.

The small lag is bounded to ±1.75% of a gust period. A smooth envelope varies the strength of three successive gusts before repeating. This is a deterministic art-directed field; tune wavelength in relation to the size of the canopy. Branch movement, shelter behind obstacles and collisions require additional scene data.
