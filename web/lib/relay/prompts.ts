/**
 * What the picture model is asked for, for each view of the head. The words are the app's own
 * (OpenAIPortraitClient in Recrown/Scan/PortraitService.swift); a test in RecrownTests checks
 * that the two stay the same.
 */
export const prompts = {
  front: `These photos show one person's head: the first from the front, the others from the left side, the right side and above. Make one photograph of this same person as a passport-style portrait: head, neck and the top of the shoulders only, centered, facing the camera straight on with the head level and the eyes on the camera, a neutral expression and the mouth closed. Use a plain light grey background and soft, even light with no hard shadows on the face.

Keep the person exactly as they are in the photos: the same face and facial features, skin, age, hairline, hair color, hair length, hairstyle and hair density, including any thin or bald areas. Do not retouch, beautify, smooth or slim anything, and do not add hair. Glasses, earphones or jewellery the person is wearing stay as they are. Leave out hands, arms, the body below the shoulders, anyone else in the photos and everything that was behind the person.`,
  side: `These photos show one person's head. The first shows it from one side; the others show the same person from the front and from above. Make one photograph of this same person in strict profile from that side, with the camera level with the ears: the head upright and level, the face pointing straight at the same edge of the picture as in the first photo, a neutral expression and the mouth closed. Show the head, the neck and the top of the shoulders only, centered, with the whole head and all of the hair inside the picture, framed like a passport photo. Use a plain light grey background and soft, even light with no hard shadows.

Keep the person exactly as they are in the photos: the same face, skin, age and ear, the hairline at the temple, hair color, hair length, hairstyle and hair density, including any thin or bald areas, as the first photo shows them on this side and the photo from above shows them on top. Do not retouch, beautify, smooth or slim anything, do not add, thicken or tidy hair, and do not mirror the person. Glasses, earphones or jewellery the person is wearing stay as they are. Leave out hands, arms, the body below the shoulders, anyone else in the photos and everything that was behind the person.`,
  back: `These photos show one person's head. The first shows it from behind, the second from above, and the others from the sides. Make one photograph of this same person seen from directly behind, with the camera level with the ears: the back of the head, the neck and the top of the shoulders only, upright and centered, with no part of the face showing and the whole head and all of the hair inside the picture, framed like a passport photo taken from behind. Use a plain light grey background and soft, even light with no hard shadows.

Keep the person exactly as they are in the photos: the same ears, skin and clothing, hair color, hair length, hairstyle and hair density, including the swirl at the crown and any thin or bald areas on the crown and the back of the head, as the first two photos show them. Do not retouch or smooth anything, and do not add, thicken or tidy hair. Leave out hands, arms, the body below the shoulders, anyone else in the photos and everything that was behind the person.`,
};

/** The views the app has drawn, and the words each one uses. */
export const views: Record<string, string> = {
  front: prompts.front,
  left: prompts.side,
  right: prompts.side,
  back: prompts.back,
};
