/** Everything here runs in the visitor's browser. Photos are never uploaded. */

/** Opens a photo upright and no larger than needed. The copy carries none of the photo's hidden data, such as its place. */
export async function openPhoto(source: Blob | string, longest = 2000): Promise<{ picture: HTMLCanvasElement; width: number; height: number }> {
  const url = typeof source === "string" ? source : URL.createObjectURL(source);
  try {
    const image = new Image();
    image.src = url;
    await image.decode();
    const { naturalWidth: width, naturalHeight: height } = image;
    const scale = Math.min(1, longest / Math.max(width, height));
    const picture = document.createElement("canvas");
    picture.width = Math.max(1, Math.round(width * scale));
    picture.height = Math.max(1, Math.round(height * scale));
    picture.getContext("2d")!.drawImage(image, 0, 0, picture.width, picture.height);
    return { picture, width, height };
  } finally {
    if (typeof source !== "string") URL.revokeObjectURL(url);
  }
}

export const cannotOpen = "This browser can’t open that photo. Try a JPEG or PNG, or take a screenshot of the photo and use that.";

export function save(blob: Blob, name: string) {
  const url = URL.createObjectURL(blob);
  const link = document.createElement("a");
  link.href = url;
  link.download = name;
  link.click();
  setTimeout(() => URL.revokeObjectURL(url), 10_000);
}

export type Reading = {
  /** Average brightness of the middle of the photo, 0 to 255. */
  middle: number;
  /** Average brightness along the top and sides. */
  edge: number;
  /** Shares of the middle that are nearly black or nearly white. */
  dark: number;
  blown: number;
  /** How much fine detail there is. A blurry photo scores low. */
  detail: number;
};

/** Reads the light and the sharpness from the pixels of a small copy of the photo. */
export function readPhoto(data: Uint8ClampedArray, width: number, height: number): Reading {
  const grey = new Float32Array(width * height);
  for (let i = 0; i < grey.length; i++) grey[i] = 0.2126 * data[i * 4] + 0.7152 * data[i * 4 + 1] + 0.0722 * data[i * 4 + 2];

  let middle = 0, inside = 0, edge = 0, outside = 0, dark = 0, blown = 0;
  const details: number[] = [];
  for (let y = 1; y < height - 1; y++) {
    for (let x = 1; x < width - 1; x++) {
      const i = y * width + x;
      const value = grey[i];
      if (x > width * 0.25 && x < width * 0.75 && y > height * 0.2 && y < height * 0.8) {
        middle += value;
        inside++;
        if (value < 22) dark++;
        if (value > 245) blown++;
        details.push(Math.abs(4 * value - grey[i - 1] - grey[i + 1] - grey[i - width] - grey[i + width]));
      } else if (x < width * 0.12 || x > width * 0.88 || y < height * 0.12) {
        edge += value;
        outside++;
      }
    }
  }
  // The strongest edges say whether the photo is sharp; flat skin and walls don't.
  details.sort((a, b) => a - b);
  return {
    middle: middle / inside,
    edge: edge / outside,
    dark: dark / inside,
    blown: blown / inside,
    detail: details[Math.floor(details.length * 0.97)],
  };
}
