"""CrownKingAgent: Discover → Simulate → Authorize → Execute → Reconcile. Bounded."""

from .traps import simulate_all


class CrownKingAgent:
    def __init__(self, runtime):
        self.rt = runtime

    def loop(self, quotes: dict) -> dict:
        discovered = simulate_all(quotes)
        simulated = [d for d in discovered if d["net"] > 0]
        authorized = []
        for opp in simulated:
            if self.rt.state["agent"]["paused"] or self.rt.state["paused"]:
                break
            if opp["net"] > self.rt.state["agent"]["spendLimit"]:
                continue
            # Simulation mode: authorize record only. No live trap execution.
            if self.rt.state["trapMode"] != "simulation":
                continue
            authorized.append({**opp, "authorized": True, "executed": False})
        realized = 0  # simulation produces no realized net
        return {
            "discovered": len(discovered),
            "simulatedPositive": len(simulated),
            "authorized": authorized,
            "realizedNet": realized,
            "split": None,
            "note": "50/30/20 waits for realized net after costs",
        }
