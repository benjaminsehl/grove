import SwiftUI
import WidgetKit

@main
struct HomeWidgets: WidgetBundle {
    var body: some Widget {
        TilesWidget()
        HouseWidget()
        LockScreenWidget()
        RoomControl()
        SceneControl()
    }
}
