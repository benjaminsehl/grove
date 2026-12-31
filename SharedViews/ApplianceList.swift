import SwiftUI

/// What the dishwasher, washer and dryer are doing. There is nothing to press.
struct ApplianceList: View {
    let appliances: [Appliance]

    var body: some View {
        // The time left counts down by itself between updates.
        TimelineView(.everyMinute) { context in
            VStack(spacing: 0) {
                ForEach(appliances) { appliance in
                    DeviceStatus(
                        name: appliance.kind.name,
                        status: appliance.status(at: context.date),
                        symbol: appliance.kind.symbol,
                        needsYou: appliance.needsYou
                    )
                    if appliance.id != appliances.last?.id { Divider() }
                }
            }
        }
    }
}
