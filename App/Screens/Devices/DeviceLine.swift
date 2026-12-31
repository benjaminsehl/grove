import SwiftUI

/// A device in a list, with what is wrong with it.
struct DeviceLine: View {
    let device: HomeDevice

    var body: some View {
        NavigationLink {
            DeviceView(id: device.id)
        } label: {
            HStack {
                Label {
                    Text(device.name)
                } icon: {
                    Image(systemName: device.kind.symbol).foregroundStyle(device.trouble == nil ? Color.secondary : Color.ember)
                }
                Spacer()
                if let trouble = device.trouble { Text(trouble.text).foregroundStyle(.ember) }
            }
        }
    }
}
