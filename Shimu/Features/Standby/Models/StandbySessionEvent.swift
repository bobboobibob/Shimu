nonisolated enum StandbySessionEvent: Equatable, Sendable {
    case willSleep, didWake, screenDidLock, screenDidUnlock
}
