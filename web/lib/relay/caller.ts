import { Environment, SignedDataVerifier, VerificationException, VerificationStatus } from "@apple/app-store-server-library";
import { appleRoot } from "./apple-root";

const bundleId = "com.recrown.app";
const appAppleId = 6850541370;

/** A request the relay turns down, with the status and the words the app shows for it. */
export class Refusal extends Error {
  constructor(
    readonly status: number,
    message: string,
  ) {
    super(message);
  }
}

function describe(error: unknown): string {
  if (!(error instanceof VerificationException)) return error instanceof Error ? error.name : "unknown error";
  const cause = error.cause instanceof Error ? ` (${error.cause.name})` : "";
  return VerificationStatus[error.status] + cause;
}

/**
 * The App Store signs a record of every copy of the app it hands out, TestFlight's included, and
 * the app sends its own along with each request. Checking Apple's signature is what keeps
 * everyone else from spending the credit behind this relay. The record carries no name; the
 * identifier in it stands for one Apple Account's copy of this one app.
 */
export function makeIdentify(roots: Buffer[]) {
  // No online checks: the record is as old as the install, so it is judged by the date it was
  // signed on, not by today's.
  const verifiers = [
    new SignedDataVerifier(roots, false, Environment.PRODUCTION, bundleId, appAppleId),
    // TestFlight's copies are signed as Sandbox.
    new SignedDataVerifier(roots, false, Environment.SANDBOX, bundleId),
  ];

  return async function identify(request: Request): Promise<string> {
    const [scheme, record] = (request.headers.get("authorization") ?? "").split(" ");
    const reasons: string[] = [];
    if (scheme === "Bearer" && record) {
      for (const verifier of verifiers) {
        try {
          const copy = await verifier.verifyAndDecodeAppTransaction(record);
          const id = copy.appTransactionId ?? copy.deviceVerificationNonce;
          if (id) return id;
          reasons.push("no identifier");
        } catch (error) {
          // Not signed for this environment, or not by Apple: the next one decides.
          reasons.push(describe(error));
        }
      }
      // Why, for the server's log. Nothing from the record itself is written down.
      console.warn("app record refused:", reasons.join(", "));
    }
    throw new Refusal(403, "The App Store couldn’t confirm this copy of Recrown. Update the app and try again.");
  };
}

export const identify = makeIdentify([appleRoot]);
