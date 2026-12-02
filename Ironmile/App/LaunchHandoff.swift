import SwiftUI

/// Verbindet Startbildschirm und Training-Tab: Die Wortmarke meldet, wo ihr „I“ sitzt,
/// das Startlogo fliegt genau dorthin und gibt dann den Schriftzug frei.
@Observable
@MainActor
final class LaunchHandoff {
    enum Stage { case splash, landed }

    var stage: Stage = .splash
    /// Rahmen des „I“ der Wortmarke im Fenster.
    private(set) var markFrame: CGRect?

    /// Nur echte Änderungen weitergeben. Jede Zuweisung würde den Startbildschirm
    /// neu zeichnen, das löst ein neues Layout aus und damit die nächste Meldung.
    func reportMarkFrame(_ frame: CGRect) {
        guard stage == .splash, frame != markFrame else { return }
        markFrame = frame
    }
}
