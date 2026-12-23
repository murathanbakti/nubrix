import SwiftUI

/// Thin rows under the Home player for the apps with media the player does not show.
struct OtherMediaSourcesView: View {
    @ObservedObject private var monitor = MediaSourcesMonitor.shared

    var body: some View {
        if !monitor.otherSources.isEmpty {
            VStack(spacing: MediaSourcesMonitor.rowSpacing) {
                ForEach(monitor.otherSources) { source in
                    OtherMediaSourceRow(source: source)
                        .transition(.opacity.combined(with: .move(edge: .top)))
                }
            }
            .padding(.top, MediaSourcesMonitor.listTopPadding)
            .padding(.horizontal, 5)
            .transition(.opacity)
        }
    }
}

private struct OtherMediaSourceRow: View {
    let source: MediaSource
    @Environment(\.nubrixPalette) private var palette
    @State private var isHovering = false

    private static let artworkSize: CGFloat = 20

    var body: some View {
        HStack(spacing: 4) {
            Button {
                MediaSourcesMonitor.shared.activate(source)
            } label: {
                HStack(spacing: 8) {
                    artwork
                    Text(source.line)
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(palette.foreground)
                        .lineLimit(1)
                        .truncationMode(.tail)
                    if !source.appName.isEmpty {
                        Text(source.appName)
                            .font(.system(size: 10))
                            .foregroundStyle(palette.secondary)
                            .lineLimit(1)
                            .fixedSize()
                    }
                    Spacer(minLength: 0)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(PlainButtonStyle())

            if MediaSourcesMonitor.shared.canControl(source) {
                HStack(spacing: 2) {
                    SourceControlButton(icon: "backward.fill") {
                        MediaSourcesMonitor.shared.control(source, .previousTrack)
                    }
                    SourceControlButton(icon: source.isPlaying ? "pause.fill" : "play.fill") {
                        MediaSourcesMonitor.shared.control(source, .playPause)
                    }
                    SourceControlButton(icon: "forward.fill") {
                        MediaSourcesMonitor.shared.control(source, .nextTrack)
                    }
                }
            }
        }
        .padding(.leading, 3)
        .padding(.trailing, 2)
        .frame(height: MediaSourcesMonitor.rowHeight)
        .background(
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .fill(palette.foreground.opacity(isHovering ? 0.08 : 0.04))
        )
        .onHover { hovering in
            withAnimation(.smooth(duration: 0.3)) { isHovering = hovering }
        }
    }

    private var artwork: some View {
        Group {
            if let image = source.artwork {
                Image(nsImage: image)
                    .resizable()
                    .aspectRatio(contentMode: .fill)
            } else {
                AppIcon(for: source.appBundleIdentifier)
                    .resizable()
                    .aspectRatio(contentMode: .fit)
            }
        }
        .frame(width: Self.artworkSize, height: Self.artworkSize)
        .clipShape(RoundedRectangle(cornerRadius: 5, style: .continuous))
        .opacity(source.isPlaying ? 1 : 0.6)
    }
}

/// `HoverButton`'s look at the size of a source row.
private struct SourceControlButton: View {
    let icon: String
    let action: () -> Void
    @Environment(\.nubrixPalette) private var palette
    @State private var isHovering = false

    var body: some View {
        Button(action: action) {
            Image(systemName: icon)
                .font(.system(size: 11))
                .foregroundStyle(palette.foreground)
                .contentTransition(.symbolEffect)
                .frame(width: 22, height: 22)
                .background(Capsule().fill(isHovering ? Color.gray.opacity(0.2) : .clear))
                .contentShape(Rectangle())
        }
        .buttonStyle(PlainButtonStyle())
        .onHover { hovering in
            withAnimation(.smooth(duration: 0.3)) { isHovering = hovering }
        }
    }
}
