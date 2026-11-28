"""
browser_courier_guard.py: circuit breaker and bulkhead for browser seats.
Rules: serialize per seat, trip open after repeated failures, stop immediately on captcha/2FA/bot wall
(never retry or work around), fall through to the next route, always report to the bus.
"""
import time
from dataclasses import dataclass, field

HARD_STOP_SIGNS = ("captcha", "hcaptcha", "2fa", "verification code", "bot wall", "unusual traffic", "login required")


@dataclass
class SeatBreaker:
    name: str
    max_failures: int = 3
    cooldown_s: int = 900
    failures: int = 0
    opened_at: float = 0.0
    blocked_reason: str = ""
    inflight: bool = False
    log: list = field(default_factory=list)

    def state(self, now=None) -> str:
        now = now if now is not None else time.time()
        if self.blocked_reason:
            return "blocked"
        if self.failures >= self.max_failures:
            return "open" if now - self.opened_at < self.cooldown_s else "half_open"
        return "closed"

    def allow(self, now=None) -> bool:
        s = self.state(now)
        if s in ("blocked", "open") or self.inflight:
            return False
        self.inflight = True  # one job per seat at a time
        return True

    def success(self):
        self.inflight, self.failures, self.blocked_reason = False, 0, ""

    def failure(self, message: str, now=None):
        self.inflight = False
        low = (message or "").lower()
        if any(s in low for s in HARD_STOP_SIGNS):
            self.blocked_reason = message[:120]  # needs a human; no retry, no bypass
            self.log.append(("blocked", self.blocked_reason))
            return "blocked"
        self.failures += 1
        if self.failures >= self.max_failures:
            self.opened_at = now if now is not None else time.time()
            self.log.append(("opened", self.name))
            return "open"
        return "retry_later"

    def human_cleared(self):
        self.blocked_reason, self.failures, self.inflight = "", 0, False


def route(seats, order):
    """Pick the first seat in `order` that allows work; None means escalate to David."""
    for name in order:
        if seats[name].allow():
            return name
    return None
