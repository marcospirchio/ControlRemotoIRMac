import ControlCore
import SwiftUI

/// Living dibujado: la TV, el aire y el parlante son botones que abren su control.
struct LivingRoomView: View {
    static let size = CGSize(width: 316, height: 196)
    static let floorTop: CGFloat = 150

    @Environment(AppModel.self) private var model
    @Environment(\.colorScheme) private var colorScheme
    @State private var hovered: Appliance?
    let onSelect: (Appliance) -> Void

    var body: some View {
        ZStack(alignment: .topLeading) {
            room

            hotspot(.ac) { ACUnitDrawing(state: model.acState) }
                .position(x: 228, y: 38)
            hotspot(.tv) { TVDrawing() }
                .position(x: 130, y: 105)
            hotspot(.speaker) { SatelliteDrawing() }
                .position(x: 58, y: 125)
            hotspot(.speaker) { SatelliteDrawing() }
                .position(x: 202, y: 125)
            hotspot(.speaker) { SubwooferDrawing() }
                .position(x: 252, y: 140)
            PlantDrawing()
                .position(x: 24, y: 135)
                .allowsHitTesting(false)
        }
        .frame(width: Self.size.width, height: Self.size.height)
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .strokeBorder(Color.primary.opacity(0.08))
        )
    }

    private var room: some View {
        let isDark = colorScheme == .dark
        return VStack(spacing: 0) {
            LinearGradient(
                colors: isDark
                    ? [Color(red: 0.16, green: 0.17, blue: 0.22), Color(red: 0.12, green: 0.13, blue: 0.17)]
                    : [Color(red: 0.95, green: 0.92, blue: 0.87), Color(red: 0.90, green: 0.86, blue: 0.80)],
                startPoint: .top, endPoint: .bottom
            )
            .frame(height: Self.floorTop)
            Rectangle()
                .fill(isDark ? Color(red: 0.24, green: 0.19, blue: 0.15) : Color(red: 0.70, green: 0.55, blue: 0.40))
                .overlay(alignment: .top) {
                    Rectangle().fill(.black.opacity(0.15)).frame(height: 3)
                }
                .overlay {
                    // Tablas del piso.
                    HStack(spacing: 0) {
                        ForEach(0..<6) { _ in
                            Rectangle().fill(.clear)
                                .overlay(alignment: .trailing) { Rectangle().fill(.black.opacity(0.08)).frame(width: 1) }
                        }
                    }
                }
        }
        .frame(width: Self.size.width, height: Self.size.height)
    }

    private func hotspot<Drawing: View>(_ appliance: Appliance, @ViewBuilder drawing: () -> Drawing) -> some View {
        let isHovered = hovered == appliance
        return Button { onSelect(appliance) } label: {
            drawing()
                .shadow(color: Color.accentColor.opacity(isHovered ? 0.9 : 0), radius: 6)
                .scaleEffect(isHovered ? 1.05 : 1)
                .animation(.easeOut(duration: 0.15), value: isHovered)
        }
        .buttonStyle(PressableButtonStyle())
        .onHover { inside in hovered = inside ? appliance : (hovered == appliance ? nil : hovered) }
        .help("Abrir el control: \(appliance.title)")
    }
}

private struct PressableButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label.pressEffect(configuration.isPressed)
    }
}

// MARK: - Dibujos

private struct TVDrawing: View {
    var body: some View {
        VStack(spacing: 0) {
            RoundedRectangle(cornerRadius: 3, style: .continuous)
                .fill(Color(white: 0.06))
                .frame(width: 124, height: 72)
                .overlay(
                    RoundedRectangle(cornerRadius: 2, style: .continuous)
                        .fill(LinearGradient(colors: [Color(red: 0.13, green: 0.18, blue: 0.28), Color(white: 0.05)],
                                             startPoint: .topLeading, endPoint: .bottomTrailing))
                        .padding(3)
                )
            Rectangle().fill(Color(white: 0.15)).frame(width: 30, height: 6)
            // Mueble.
            RoundedRectangle(cornerRadius: 2)
                .fill(Color(red: 0.42, green: 0.30, blue: 0.20))
                .frame(width: 164, height: 12)
        }
    }
}

private struct ACUnitDrawing: View {
    let state: ACState
    @State private var breathing = false

    var body: some View {
        VStack(spacing: 3) {
            RoundedRectangle(cornerRadius: 7, style: .continuous)
                .fill(LinearGradient(colors: [.white, Color(white: 0.88)], startPoint: .top, endPoint: .bottom))
                .frame(width: 124, height: 34)
                .overlay(alignment: .bottom) {
                    Capsule().fill(Color(white: 0.75)).frame(width: 104, height: 3).padding(.bottom, 5)
                }
                .overlay(alignment: .topTrailing) {
                    Text(state.power ? "\(state.temperature)" : "")
                        .font(.system(size: 9, weight: .semibold, design: .monospaced))
                        .foregroundStyle(Color(red: 0.2, green: 0.75, blue: 1))
                        .padding(.top, 6)
                        .padding(.trailing, 10)
                }
                .shadow(color: .black.opacity(0.15), radius: 2, y: 1)
            // Aire saliendo cuando está prendido.
            HStack(spacing: 14) {
                ForEach(0..<4) { _ in
                    Capsule().fill(airColor).frame(width: 2, height: 12)
                }
            }
            .opacity(state.power ? (breathing ? 0.8 : 0.25) : 0)
            .onAppear {
                withAnimation(.easeInOut(duration: 1.4).repeatForever()) { breathing = true }
            }
        }
    }

    private var airColor: Color {
        switch state.mode {
        case .heat: .orange
        case .cool: Color(red: 0.35, green: 0.7, blue: 1)
        default: .gray
        }
    }
}

private struct SatelliteDrawing: View {
    var body: some View {
        RoundedRectangle(cornerRadius: 3, style: .continuous)
            .fill(Color(white: 0.12))
            .frame(width: 12, height: 26)
            .overlay(Circle().fill(Color(white: 0.3)).frame(width: 7).offset(y: 3))
    }
}

private struct SubwooferDrawing: View {
    var body: some View {
        RoundedRectangle(cornerRadius: 4, style: .continuous)
            .fill(Color(white: 0.13))
            .frame(width: 40, height: 40)
            .overlay(
                Circle().strokeBorder(Color(white: 0.3), lineWidth: 3)
                    .background(Circle().fill(Color(white: 0.08)))
                    .frame(width: 26)
            )
    }
}

private struct PlantDrawing: View {
    var body: some View {
        VStack(spacing: -4) {
            ZStack {
                ForEach([-30.0, 0, 30], id: \.self) { angle in
                    Capsule()
                        .fill(Color(red: 0.30, green: 0.55, blue: 0.32))
                        .frame(width: 9, height: 28)
                        .rotationEffect(.degrees(angle), anchor: .bottom)
                }
            }
            Trapezoid()
                .fill(Color(red: 0.75, green: 0.45, blue: 0.33))
                .frame(width: 20, height: 18)
        }
    }
}

private struct Trapezoid: Shape {
    func path(in rect: CGRect) -> Path {
        Path { path in
            path.move(to: CGPoint(x: rect.minX, y: rect.minY))
            path.addLine(to: CGPoint(x: rect.maxX, y: rect.minY))
            path.addLine(to: CGPoint(x: rect.maxX - rect.width * 0.15, y: rect.maxY))
            path.addLine(to: CGPoint(x: rect.minX + rect.width * 0.15, y: rect.maxY))
            path.closeSubpath()
        }
    }
}
