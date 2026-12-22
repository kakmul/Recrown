/**
 * What the picture model is asked for, for each view of the head. The words are the app's own
 * (OpenAIPortraitClient in Recrown/Portrait/PortraitService.swift) for the cutouts, and a test
 * in RecrownTests checks that they stay the same. The first three are asked for by TestFlight
 * 1.0 (1), the build with 3D models, and can go once nobody runs it.
 */
export const prompts = {
  front: `These photos show one person's head: the first from the front, the others from the left side, the right side and above. Make one photograph of this same person as a passport-style portrait: head, neck and the top of the shoulders only, centered, facing the camera straight on with the head level and the eyes on the camera, a neutral expression and the mouth closed. Use a plain light grey background and soft, even light with no hard shadows on the face.

Keep the person exactly as they are in the photos: the same face and facial features, skin, age, hairline, hair color, hair length, hairstyle and hair density, including any thin or bald areas. Do not retouch, beautify, smooth or slim anything, and do not add hair. Glasses, earphones or jewellery the person is wearing stay as they are. Leave out hands, arms, the body below the shoulders, anyone else in the photos and everything that was behind the person.`,
  side: `These photos show one person's head. The first shows it from one side; the others show the same person from the front and from above. Make one photograph of this same person in strict profile from that side, with the camera level with the ears: the head upright and level, the face pointing straight at the same edge of the picture as in the first photo, a neutral expression and the mouth closed. Show the head, the neck and the top of the shoulders only, centered, with the whole head and all of the hair inside the picture, framed like a passport photo. Use a plain light grey background and soft, even light with no hard shadows.

Keep the person exactly as they are in the photos: the same face, skin, age and ear, the hairline at the temple, hair color, hair length, hairstyle and hair density, including any thin or bald areas, as the first photo shows them on this side and the photo from above shows them on top. Do not retouch, beautify, smooth or slim anything, do not add, thicken or tidy hair, and do not mirror the person. Glasses, earphones or jewellery the person is wearing stay as they are. Leave out hands, arms, the body below the shoulders, anyone else in the photos and everything that was behind the person.`,
  back: `These photos show one person's head. The first shows it from behind, the second from above, and the others from the sides. Make one photograph of this same person seen from directly behind, with the camera level with the ears: the back of the head, the neck and the top of the shoulders only, upright and centered, with no part of the face showing and the whole head and all of the hair inside the picture, framed like a passport photo taken from behind. Use a plain light grey background and soft, even light with no hard shadows.

Keep the person exactly as they are in the photos: the same ears, skin and clothing, hair color, hair length, hairstyle and hair density, including the swirl at the crown and any thin or bald areas on the crown and the back of the head, as the first two photos show them. Do not retouch or smooth anything, and do not add, thicken or tidy hair. Leave out hands, arms, the body below the shoulders, anyone else in the photos and everything that was behind the person.`,
  clear: `These photos show one person's head: the first from the front, the others from the left side, the right side and above. Make one sharp, clear studio photograph of this same person from the front: facing the camera straight on with the head level and the eyes on the camera, a neutral expression and the mouth closed, in soft, even light with no hard shadows on the face. Cut the person out: the background is fully transparent, with nothing behind them, no backdrop, no shadow and no outline, and with clean edges around the hair.

Frame it upright with the head centered and about half as tall as the picture, a little empty space above the hair, and the neck, shoulders and upper chest below, running off the bottom edge. The whole head, all of the hair and both ears are inside the picture.

Keep the person exactly as they are in the photos: the same face and facial features, skin, age, hairline, hair color, hair length, hairstyle and hair density, including any thin or bald areas, and the same clothing. Do not retouch, beautify, smooth or slim anything, and do not add hair. Glasses, earphones or jewellery the person is wearing stay as they are. Leave out hands, anyone else in the photos and everything that was behind the person.`,
  fuller: `This picture shows one person, cut out on a transparent background. Make the same picture again with one change: the person's hair is fuller. Where the hair is thin or has receded, at the hairline, the temples and on top, fill it in with the person's own hair, in the same color, texture, length and style, so that it looks natural and believable for them. Do not give them a different haircut.

Keep everything else exactly as it is: the same face and facial features, expression, skin, age, facial hair, clothing and light, and the same size and place of the head in the picture. Do not retouch, beautify, smooth or slim anything. The background stays fully transparent, with nothing behind the person and clean edges around the hair.`,
  clearSide: `These photos show one person's head. The first shows it from one side; the others show the same person from the front and from above. Make one sharp, clear studio photograph of this same person in profile from that side: the head upright and level, the face pointing at the same edge of the picture as in the first photo, a neutral expression and the mouth closed, in soft, even light with no hard shadows. Cut the person out: the background is fully transparent, with nothing behind them, no backdrop, no shadow and no outline, and with clean edges around the hair.

Frame it upright with the head centered and about three fifths as tall as the picture, the whole head and all of the hair inside it, a little empty space above the hair, and the neck and shoulders below, running off the bottom edge.

Keep the person exactly as they are in the photos: the same face, skin, age and ear, the hairline at the temple, hair color, hair length, hairstyle and hair density, including any thin or bald areas, and the same clothing. Do not retouch, beautify, smooth or slim anything, do not add, thicken or tidy hair, and do not mirror the person. Glasses, earphones or jewellery the person is wearing stay as they are. Leave out hands, anyone else in the photos and everything that was behind the person.`,
  clearTop: `These photos show one person's head. The first shows it from above; the others show the same person from the front and from one side. Make one sharp, clear studio photograph of the top of this same person's head, seen from directly above and turned the same way as in the first photo, in soft, even light with no hard shadows, with the single hairs and the scalp in focus. Cut the person out: the background is fully transparent, with nothing behind them, no backdrop, no shadow and no outline, and with clean edges around the hair.

Frame it upright with the head centered and about three fifths as tall as the picture, all of the hair inside it, and only as much of the shoulders around it as can be seen from above.

Keep the hair exactly as it is in the photos: the same color, length, style, parting, swirl at the crown and density, including every thin or bald area and the scalp that shows through, as the first photo shows them. Keep the same skin and clothing. Do not retouch or smooth anything, and do not add, thicken or tidy hair. Leave out hands, arms, anyone else in the photos and everything that was behind the person.`,
  clearBack: `These photos show one person's head. The first shows it from behind, the second from above, and the others from the sides. Make one sharp, clear studio photograph of this same person seen from directly behind, with the camera level with the ears: the head upright and level, with no part of the face showing, in soft, even light with no hard shadows. Cut the person out: the background is fully transparent, with nothing behind them, no backdrop, no shadow and no outline, and with clean edges around the hair.

Frame it upright with the head centered and about three fifths as tall as the picture, the whole head and all of the hair inside it, a little empty space above the hair, and the neck and shoulders below, running off the bottom edge.

Keep the person exactly as they are in the photos: the same ears, skin and clothing, hair color, hair length, hairstyle and hair density, including the swirl at the crown and any thin or bald areas on the crown and the back of the head, as the first two photos show them. Do not retouch or smooth anything, and do not add, thicken or tidy hair. Leave out hands, arms, anyone else in the photos and everything that was behind the person.`,
};

/** The views the app has drawn, and the words each one uses. */
export const views: Record<string, string> = {
  front: prompts.front,
  left: prompts.side,
  right: prompts.side,
  back: prompts.back,
  clear: prompts.clear,
  fuller: prompts.fuller,
  clearLeft: prompts.clearSide,
  clearRight: prompts.clearSide,
  clearTop: prompts.clearTop,
  clearBack: prompts.clearBack,
};

/** The pictures that come back cut out on a transparent background. The rest are for the 3D build. */
export const cutouts = new Set(["clear", "fuller", "clearLeft", "clearRight", "clearTop", "clearBack"]);

/** The cutouts the app only ever shows small. They are drawn at a lower quality, which costs a fraction. */
export const small = new Set(["clearLeft", "clearRight", "clearTop", "clearBack"]);
