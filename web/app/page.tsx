import { Closing } from "@/components/Closing";
import { Compare } from "@/components/Compare";
import { DataPath } from "@/components/DataPath";
import { Header } from "@/components/Header";
import { Hero } from "@/components/Hero";
import { Journey } from "@/components/Journey";
import { Pricing } from "@/components/Pricing";
import { Questions } from "@/components/Questions";
import { Routine } from "@/components/Routine";
import { Schedule } from "@/components/Schedule";

export default function Home() {
  return (
    <>
      <Header />
      <main>
        <Journey>
          <Hero />
        </Journey>
        <Compare />
        <Routine />
        <Schedule />
        <DataPath />
        <Pricing />
        <Questions />
      </main>
      <Closing />
    </>
  );
}
