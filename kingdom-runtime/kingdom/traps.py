"""Nine flow traps — simulation by default. Atomic/quote only. No oil claim, no hook pools, no triad inventory."""

TRAPS = [
    "intent_flow",
    "liquidation_capture",
    "stablecoin_spread",
    "yield_routing",
    "paid_agent",
    "compute",
    "treasury_yield",
    "remittance_fx",
    "gold_ratio",
]


def simulate(name: str, quote: dict) -> dict:
    if name not in TRAPS:
        raise ValueError("trap")
    gross = int(quote.get("gross", 0))
    gas = int(quote.get("gas", 0))
    net = gross - gas
    return {
        "trap": name,
        "mode": "simulation",
        "gross": gross,
        "gas": gas,
        "net": net,
        "execute": False,
        "atomic": True,
        "reason": "simulation-only until paid flow and net-positive live path",
    }


def simulate_all(quotes: dict) -> list:
    return [simulate(n, quotes.get(n, {})) for n in TRAPS]
