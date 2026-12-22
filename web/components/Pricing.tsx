import { site } from "@/lib/site";
import { StoreButton } from "./StoreButton";
import s from "./Pricing.module.css";

const { yearly, monthly } = site.prices;

export function Pricing() {
  return (
    <section className={`band ${s.pricing}`} id="pricing" aria-labelledby="pricing-title">
      <div className={s.words}>
        <h2 id="pricing-title">Your first scan is free.</h2>
        <p className="lede">
          Download Recrown, take your five photos and see your first scan without paying, signing up or inviting anyone.
          Recrown Plus is the paid part that comes after: new scans on your schedule, comparisons and the routine log.
        </p>
        <StoreButton tone="evergreen" />
      </div>

      <div className={s.plus}>
        <h3>Recrown Plus</h3>
        <dl>
          <div className={s.main}>
            <dt>
              Yearly <em>{yearly.saving}</em>
            </dt>
            <dd>
              <b>{yearly.price}</b> a year
              <span>
                {yearly.trialDays} days free for new subscribers, then about {yearly.perMonth} a month
              </span>
            </dd>
          </div>
          <div>
            <dt>Monthly</dt>
            <dd>
              <b>{monthly.price}</b> a month
              <span>No free trial</span>
            </dd>
          </div>
        </dl>
        <p className="note">
          US prices. Subscriptions renew automatically unless you cancel at least 24 hours before the period ends. Manage
          or cancel in your App Store account settings.
        </p>
      </div>
    </section>
  );
}
