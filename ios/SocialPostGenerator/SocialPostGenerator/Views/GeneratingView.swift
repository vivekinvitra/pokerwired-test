import SwiftUI

struct GeneratingView: View {
    @State private var phase: Double = 0
    @State private var pulseScale: CGFloat = 1.0
    @State private var currentTipIndex = 0

    private let tips = [
        "Analyzing your content...",
        "Crafting the perfect hook...",
        "Researching trending hashtags...",
        "Tailoring tone per platform...",
        "Optimizing for the algorithm...",
        "Adding your influencer touch...",
        "Almost ready to go viral..."
    ]

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            radialGlow

            VStack(spacing: 40) {
                Spacer()
                animatedLogo
                tipText
                Spacer()
                platformIndicators
                    .padding(.bottom, 60)
            }
        }
        .onAppear {
            withAnimation(.easeInOut(duration: 1.2).repeatForever(autoreverses: true)) {
                pulseScale = 1.15
            }
            startTipRotation()
        }
    }

    private var radialGlow: some View {
        RadialGradient(
            colors: [Color(hex: "FFD700").opacity(0.15), .clear],
            center: .center,
            startRadius: 10,
            endRadius: 300
        )
        .ignoresSafeArea()
        .scaleEffect(pulseScale)
        .animation(.easeInOut(duration: 2).repeatForever(autoreverses: true), value: pulseScale)
    }

    private var animatedLogo: some View {
        VStack(spacing: 20) {
            ZStack {
                ForEach(0..<3) { i in
                    Circle()
                        .stroke(
                            Color(hex: "FFD700").opacity(0.3 - Double(i) * 0.08),
                            lineWidth: 1.5
                        )
                        .frame(width: CGFloat(80 + i * 30), height: CGFloat(80 + i * 30))
                        .scaleEffect(pulseScale - Double(i) * 0.05)
                }
                Image(systemName: "sparkles")
                    .font(.system(size: 48, weight: .bold))
                    .foregroundStyle(
                        LinearGradient(
                            colors: [Color(hex: "FFD700"), Color(hex: "FF8C00")],
                            startPoint: .topLeading, endPoint: .bottomTrailing
                        )
                    )
                    .scaleEffect(pulseScale)
            }
            .frame(height: 160)

            Text("InfluenceAI")
                .font(.system(size: 32, weight: .bold))
                .foregroundColor(.white)

            Text("Generating your viral posts")
                .font(.system(size: 15))
                .foregroundColor(.white.opacity(0.5))
        }
    }

    private var tipText: some View {
        Text(tips[currentTipIndex])
            .font(.system(size: 16, weight: .medium))
            .foregroundColor(Color(hex: "FFD700"))
            .multilineTextAlignment(.center)
            .padding(.horizontal, 40)
            .id(currentTipIndex)
            .transition(.opacity.combined(with: .scale(scale: 0.95)))
            .animation(.easeInOut(duration: 0.4), value: currentTipIndex)
    }

    private var platformIndicators: some View {
        HStack(spacing: 24) {
            ForEach(Platform.allCases) { platform in
                VStack(spacing: 6) {
                    Image(systemName: platform.icon)
                        .font(.system(size: 20))
                        .foregroundColor(platform.color.opacity(0.7))
                    Text(platform.rawValue.components(separatedBy: " ").first ?? "")
                        .font(.system(size: 10))
                        .foregroundColor(.white.opacity(0.4))
                }
            }
        }
    }

    private func startTipRotation() {
        Timer.scheduledTimer(withTimeInterval: 1.8, repeats: true) { _ in
            withAnimation {
                currentTipIndex = (currentTipIndex + 1) % tips.count
            }
        }
    }
}
