import SwiftUI
import WidgetKit

@main
struct SolbotWidgetBundle: WidgetBundle {
    var body: some Widget {
        SolbotWidget()
        SolbotLiveActivity()
    }
}
