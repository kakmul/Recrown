import Link from "next/link";
import { Example, Guide, Row, Table } from "@/components/learn/parts";
import { learnMetadata } from "@/lib/learn";

const slug = "thinning-hair-crown";
export const metadata = learnMetadata("guides", slug);

export default function Page() {
  return (
    <Guide
      slug={slug}
      lede="The crown is the one part of your head you never see. That’s why a balding crown or a widening part is often spotted by someone else first. A photo from above fixes that."
      picture={
        <>
          <Example opening view="top" alt="Example crown, first photo" />
          <Example opening scan="latest" view="top" alt="The same example crown three months later, with more scalp showing" />
        </>
      }
      note="Example images: the same crown, three months apart."
      sources={["shedding", "signs", "medlineMale", "female", "medline", "causes"]}
    >
      <Row title="Shedding or thinning?">
        <p>They feel the same in the shower, but they behave differently.</p>
        <Table
          caption="Two kinds of losing hair"
          heads={["", "Shedding", "Pattern thinning"]}
          rows={[
            ["What you notice", "Much more hair in the brush or drain", "More scalp at the crown, part or temples"],
            ["How it starts", "A few months after something such as a fever, surgery, childbirth or a lot of stress", "Slowly, over years, often with a family history"],
            ["What happens next", "It often stops by itself. Hair tends to regain its fullness in 6 to 9 months", "It usually goes on without treatment"],
          ]}
        />
        <p>You can have both. A doctor can tell them apart, and that matters, because the answer is different for each.</p>
      </Row>

      <Row title="What thinning looks like">
        <ul>
          <li>At the crown: a spot where the scalp shows through, which slowly gets larger.</li>
          <li>At the part: a line that gets wider, sometimes most at the front.</li>
          <li>All over: hair that feels finer, and a ponytail that needs another twist of the band.</li>
        </ul>
        <p>
          A swirl at the crown is normal, and many people show some scalp at its center. Look for a spot that grows, not for
          a spot that exists.
        </p>
      </Row>

      <Row title="How to see your own crown">
        <ul>
          <li>Stand under even light, not right below a lamp. A bright lamp makes any scalp shine through.</li>
          <li>Set a timer, hold the phone flat above your head and tilt your chin down a little.</li>
          <li>Keep your hair dry and brushed the way you wear it. Wet hair looks thinner.</li>
          <li>For a part, comb it straight and take the photo right above it.</li>
        </ul>
        <p>
          Then do the same next month. The{" "}
          <Link href="/tools/before-and-after-hair-photos">before and after tool</Link> helps you line up the two photos.
        </p>
      </Row>

      <Row title="Things that can add to it">
        <p>
          Tight hairstyles that pull all the time can cause permanent hair loss, says the American Academy of Dermatology.
          Some medicines list hair loss as a side effect. If you suspect one, ask the doctor who prescribed it, and don’t
          stop taking it on your own first.
        </p>
      </Row>

      <Row title="When to get it checked">
        <p>
          See a doctor if the loss is sudden or patchy, if your scalp itches, hurts, scales or is red, or if you simply want
          to know the cause. Treatment for hereditary hair loss works better the earlier it starts. Bring{" "}
          <Link href="/guides/hair-progress-photos">dated photos</Link>. They show how quickly things changed.
        </p>
      </Row>
    </Guide>
  );
}
