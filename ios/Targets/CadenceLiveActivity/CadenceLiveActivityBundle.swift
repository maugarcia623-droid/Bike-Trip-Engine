import SwiftUI
import WidgetKit
import CadenceDesignSystem

@main
struct CadenceLiveActivityBundle: WidgetBundle {
    init() {
        CadenceFonts.registerFontsIfNeeded()
    }

    var body: some Widget {
        CadenceRideLiveActivityWidget()
    }
}
