import SwiftUI

struct ResultsView: View {
    @EnvironmentObject var viewModel: PostGeneratorViewModel
    @State private var selectedPlatform: Platform?
    @State private var copiedPost: UUID?

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()

            VStack(spacing: 0) {
                header
                platformTabBar
                    .padding(.top, 8)
                postContent
            }
        }
        .onAppear {
            selectedPlatform = viewModel.generatedPosts.first?.platform
        }
    }

    private var header: some View {
        HStack {
            Button(action: viewModel.reset) {
                Image(systemName: "plus.circle.fill")
                    .font(.system(size: 22))
                    .foregroundColor(.white.opacity(0.7))
                    .frame(width: 44, height: 44)
            }
            Spacer()
            VStack(spacing: 2) {
                Text("Your Posts Are Ready")
                    .font(.system(size: 17, weight: .bold))
                    .foregroundColor(.white)
                Text("\(viewModel.generatedPosts.count) platforms generated")
                    .font(.system(size: 11))
                    .foregroundColor(Color(hex: "FFD700"))
            }
            Spacer()
            Color.clear.frame(width: 44, height: 44)
        }
        .padding(.horizontal, 16)
        .padding(.top, 8)
    }

    private var platformTabBar: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 10) {
                ForEach(viewModel.generatedPosts) { post in
                    PlatformTab(
                        platform: post.platform,
                        isSelected: selectedPlatform == post.platform,
                        action: { selectedPlatform = post.platform }
                    )
                }
            }
            .padding(.horizontal, 20)
        }
    }

    @ViewBuilder
    private var postContent: some View {
        if let platform = selectedPlatform,
           let post = viewModel.generatedPosts.first(where: { $0.platform == platform }) {
            ScrollView {
                PostCardView(post: post, copiedPost: $copiedPost)
                    .padding(20)
                    .id(platform)
                    .transition(.opacity.combined(with: .move(edge: .trailing)))
                    .animation(.easeInOut(duration: 0.25), value: platform)
            }
        }
    }
}

// MARK: - Platform Tab
struct PlatformTab: View {
    let platform: Platform
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 6) {
                Image(systemName: platform.icon)
                    .font(.system(size: 13, weight: .semibold))
                Text(platform.rawValue.components(separatedBy: " ").first ?? "")
                    .font(.system(size: 13, weight: .semibold))
            }
            .foregroundColor(isSelected ? .black : .white.opacity(0.6))
            .padding(.horizontal, 16)
            .padding(.vertical, 8)
            .background(
                isSelected
                    ? LinearGradient(colors: [Color(hex: "FFD700"), Color(hex: "FF8C00")],
                                     startPoint: .leading, endPoint: .trailing)
                    : LinearGradient(colors: [Color.white.opacity(0.1), Color.white.opacity(0.1)],
                                     startPoint: .leading, endPoint: .trailing)
            )
            .clipShape(Capsule())
        }
        .animation(.easeInOut(duration: 0.15), value: isSelected)
    }
}

// MARK: - Post Card
struct PostCardView: View {
    let post: GeneratedPost
    @Binding var copiedPost: UUID?
    @State private var showShareSheet = false

    var body: some View {
        VStack(spacing: 16) {
            switch post.platform {
            case .instagram:
                instagramCard
            case .youtube:
                youtubeCard
            case .x:
                xCard
            }

            actionButtons
        }
    }

    // MARK: Instagram Card
    private var instagramCard: some View {
        VStack(alignment: .leading, spacing: 16) {
            platformBadge

            sectionBox(title: "Caption", icon: "text.alignleft") {
                Text(post.caption.replacingOccurrences(of: "\\n", with: "\n"))
                    .font(.system(size: 15))
                    .foregroundColor(.white.opacity(0.9))
                    .lineSpacing(4)
            }

            sectionBox(title: "Call to Action", icon: "hand.tap.fill") {
                Text(post.callToAction)
                    .font(.system(size: 14, weight: .medium))
                    .foregroundColor(Color(hex: "FFD700"))
            }

            hashtagCloud(hashtags: post.hashtags, color: Color(red: 0.83, green: 0.16, blue: 0.49))
        }
        .padding(20)
        .background(cardBackground)
    }

    // MARK: YouTube Card
    private var youtubeCard: some View {
        VStack(alignment: .leading, spacing: 16) {
            platformBadge

            if let title = post.title {
                sectionBox(title: "Video Title", icon: "tv.fill") {
                    Text(title)
                        .font(.system(size: 16, weight: .bold))
                        .foregroundColor(.white)
                }
            }

            sectionBox(title: "Description", icon: "doc.text.fill") {
                Text((post.description ?? post.caption).replacingOccurrences(of: "\\n", with: "\n"))
                    .font(.system(size: 14))
                    .foregroundColor(.white.opacity(0.85))
                    .lineSpacing(4)
            }

            sectionBox(title: "Call to Action", icon: "hand.tap.fill") {
                Text(post.callToAction)
                    .font(.system(size: 14, weight: .medium))
                    .foregroundColor(.red)
            }

            hashtagCloud(hashtags: post.hashtags, color: .red)
        }
        .padding(20)
        .background(cardBackground)
    }

    // MARK: X Card
    private var xCard: some View {
        VStack(alignment: .leading, spacing: 16) {
            platformBadge

            sectionBox(title: "Tweet", icon: "text.bubble.fill") {
                Text(post.caption.replacingOccurrences(of: "\\n", with: "\n"))
                    .font(.system(size: 15))
                    .foregroundColor(.white.opacity(0.9))
                    .lineSpacing(4)

                if let limit = post.platform.characterLimit {
                    let count = post.caption.count
                    HStack {
                        Spacer()
                        Text("\(count)/\(limit)")
                            .font(.system(size: 11))
                            .foregroundColor(count > limit ? .red : .white.opacity(0.4))
                    }
                }
            }

            hashtagCloud(hashtags: post.hashtags, color: .white)
        }
        .padding(20)
        .background(cardBackground)
    }

    // MARK: Shared Components
    private var platformBadge: some View {
        HStack(spacing: 8) {
            Image(systemName: post.platform.icon)
                .font(.system(size: 16))
            Text(post.platform.rawValue)
                .font(.system(size: 14, weight: .bold))
            Spacer()
            Image(systemName: "checkmark.seal.fill")
                .font(.system(size: 14))
                .foregroundColor(Color(hex: "FFD700"))
            Text("AI Generated")
                .font(.system(size: 11))
                .foregroundColor(Color(hex: "FFD700"))
        }
        .foregroundColor(post.platform.color)
    }

    private func sectionBox<Content: View>(title: String, icon: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Label(title, systemImage: icon)
                .font(.system(size: 11, weight: .semibold))
                .foregroundColor(.white.opacity(0.4))
                .textCase(.uppercase)

            content()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(14)
        .background(Color.white.opacity(0.05))
        .clipShape(RoundedRectangle(cornerRadius: 10))
    }

    private func hashtagCloud(hashtags: [String], color: Color) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Label("Hashtags (\(hashtags.count))", systemImage: "number")
                .font(.system(size: 11, weight: .semibold))
                .foregroundColor(.white.opacity(0.4))
                .textCase(.uppercase)

            FlowLayout(spacing: 6) {
                ForEach(hashtags, id: \.self) { tag in
                    Text("#\(tag)")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundColor(color)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5)
                        .background(color.opacity(0.12))
                        .clipShape(Capsule())
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(14)
        .background(Color.white.opacity(0.05))
        .clipShape(RoundedRectangle(cornerRadius: 10))
    }

    private var cardBackground: some View {
        RoundedRectangle(cornerRadius: 20)
            .fill(Color.white.opacity(0.06))
            .overlay(
                RoundedRectangle(cornerRadius: 20)
                    .stroke(Color.white.opacity(0.08), lineWidth: 1)
            )
    }

    // MARK: Action Buttons
    private var actionButtons: some View {
        HStack(spacing: 12) {
            Button(action: copyToClipboard) {
                HStack(spacing: 6) {
                    Image(systemName: copiedPost == post.id ? "checkmark" : "doc.on.doc")
                        .font(.system(size: 14, weight: .semibold))
                    Text(copiedPost == post.id ? "Copied!" : "Copy All")
                        .font(.system(size: 14, weight: .semibold))
                }
                .foregroundColor(.white)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 14)
                .background(Color.white.opacity(0.12))
                .clipShape(RoundedRectangle(cornerRadius: 12))
            }

            Button(action: { showShareSheet = true }) {
                HStack(spacing: 6) {
                    Image(systemName: "square.and.arrow.up")
                        .font(.system(size: 14, weight: .semibold))
                    Text("Share")
                        .font(.system(size: 14, weight: .semibold))
                }
                .foregroundColor(.black)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 14)
                .background(
                    LinearGradient(colors: [Color(hex: "FFD700"), Color(hex: "FF8C00")],
                                   startPoint: .leading, endPoint: .trailing)
                )
                .clipShape(RoundedRectangle(cornerRadius: 12))
            }
        }
        .sheet(isPresented: $showShareSheet) {
            ShareSheet(activityItems: [post.fullPost])
        }
    }

    private func copyToClipboard() {
        UIPasteboard.general.string = post.fullPost
        withAnimation {
            copiedPost = post.id
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 2) {
            withAnimation { copiedPost = nil }
        }
    }
}

// MARK: - Flow Layout (wrapping hashtag chips)
struct FlowLayout: Layout {
    var spacing: CGFloat = 8

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let rows = computeRows(proposal: proposal, subviews: subviews)
        let height = rows.map { $0.map { $0.size.height }.max() ?? 0 }.reduce(0, +) + spacing * CGFloat(max(rows.count - 1, 0))
        return CGSize(width: proposal.width ?? 0, height: height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let rows = computeRows(proposal: proposal, subviews: subviews)
        var y = bounds.minY
        for row in rows {
            var x = bounds.minX
            let rowHeight = row.map { $0.size.height }.max() ?? 0
            for item in row {
                item.view.place(at: CGPoint(x: x, y: y), proposal: .unspecified)
                x += item.size.width + spacing
            }
            y += rowHeight + spacing
        }
    }

    private struct RowItem { let view: LayoutSubview; let size: CGSize }

    private func computeRows(proposal: ProposedViewSize, subviews: Subviews) -> [[RowItem]] {
        let maxWidth = proposal.width ?? .infinity
        var rows: [[RowItem]] = []
        var current: [RowItem] = []
        var currentWidth: CGFloat = 0

        for view in subviews {
            let size = view.sizeThatFits(.unspecified)
            if currentWidth + size.width > maxWidth, !current.isEmpty {
                rows.append(current)
                current = []
                currentWidth = 0
            }
            current.append(RowItem(view: view, size: size))
            currentWidth += size.width + spacing
        }
        if !current.isEmpty { rows.append(current) }
        return rows
    }
}

// MARK: - Share Sheet
struct ShareSheet: UIViewControllerRepresentable {
    let activityItems: [Any]

    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: activityItems, applicationActivities: nil)
    }

    func updateUIViewController(_ uiViewController: UIActivityViewController, context: Context) {}
}
