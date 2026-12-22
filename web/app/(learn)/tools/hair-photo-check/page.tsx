import Link from "next/link";
import { Row, Tool } from "@/components/learn/parts";
import { PhotoCheckTool } from "@/components/tools/PhotoCheckTool";
import { learnMetadata } from "@/lib/learn";

const slug = "hair-photo-check";
export const metadata = learnMetadata("tools", slug);

export default function Page() {
  return (
    <Tool
      slug={slug}
      lede="Before you keep a photo as your baseline, check that you’ll be able to use it. This looks at the light, the focus and the size of the photo, and tells you what to fix."
      tool={<PhotoCheckTool />}
    >
      <Row title="What it looks at">
        <ul>
          <li>Light: how bright the middle of the photo is, whether detail is lost, and whether the light is behind you.</li>
          <li>Focus: how much fine detail there is. Hair is full of it, so a blurry photo stands out.</li>
          <li>Size: whether there are enough pixels to zoom in on a hairline or a crown.</li>
        </ul>
      </Row>
      <Row title="What it doesn’t do">
        <p>
          It isn’t a hair scanner and it isn’t a hair analysis. It doesn’t find hair in the photo, doesn’t score it and can’t
          tell you whether you’re losing any. It uses simple measurements, so it can be wrong about an unusual photo. Why we
          don’t give scores is in <Link href="/guides/hair-scanner">what a hair scanner app can and can’t tell you</Link>.
        </p>
      </Row>
      <Row title="If it says to try again">
        <ul>
          <li>Too dark: stand facing a window in the daytime.</li>
          <li>Too bright: turn off the flash and move out of direct sun.</li>
          <li>Blurry: lean the phone on something, set a 5 second timer and hold still.</li>
          <li>Too small: use the original from your photo library.</li>
        </ul>
      </Row>
    </Tool>
  );
}
