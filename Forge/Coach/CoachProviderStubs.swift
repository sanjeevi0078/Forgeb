// Coach provider implementations:
//   TemplateCoachProvider  — free, always-on, no network (TemplateCoachProvider.swift)
//   RemoteCoachProvider    — proxy-based, falls back to Template (RemoteCoachProvider.swift)
//
// To enable remote coaching: change ActiveCoachProvider typealias in CoachProvider.swift
// from TemplateCoachProvider → RemoteCoachProvider, then set the proxyURL in RemoteCoachProvider.
//
// Future stubs (on-device Foundation Models, direct Claude API) should conform to CoachProvider:
//   func coachMessage(from facts: CoachFacts) async -> CoachMessage?
