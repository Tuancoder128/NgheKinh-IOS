import SwiftUI

/// Bài đang phát cho thanh phát nhỏ.
struct MiniPlayerState: Equatable {
    let title: String
    let subtitle: String
    let category: Category?
    let isPlaying: Bool
    let isBuffering: Bool
    let hasNext: Bool
    /// Độ dài bài (ms), theo trình phát hay ghi trong danh mục; 0 khi chưa biết.
    let durationMs: Int64
}

/**
 Thanh phát nhỏ ở đáy màn hình: viền vàng nhẹ cho nổi lên trên danh sách, ảnh bìa, tên bài, nút phát / bài kế / tắt,
 và vạch tiến độ vàng ở đáy.
 */
struct MiniPlayer: View {
    let state: MiniPlayerState
    let clock: PlaybackClock
    let onOpen: () -> Void
    let onTogglePlay: () -> Void
    let onNext: () -> Void
    let onClose: () -> Void
    @Environment(\.appColors) private var colors

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 0) {
                Button(action: onOpen) {
                    HStack(spacing: 12) {
                        TrackArtwork(category: state.category, size: 46, corner: 12)
                        VStack(alignment: .leading, spacing: 0) {
                            Text(state.title).appFont(.titleSmall).foregroundColor(colors.onSurface).lineLimit(1)
                            Text(state.subtitle).appFont(.bodySmall).foregroundColor(colors.onSurfaceVariant).lineLimit(1)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityHint("Mở trình phát")
                Button(action: onTogglePlay) {
                    Group {
                        if state.isBuffering {
                            ProgressView().tint(colors.primary)
                        } else {
                            Image(systemName: state.isPlaying ? "pause.fill" : "play.fill").font(.system(size: 22))
                        }
                    }
                    .frame(width: 48, height: 48)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .foregroundColor(colors.onSurface)
                .accessibilityLabel(state.isPlaying ? "Tạm dừng" : "Phát")
                Button(action: onNext) {
                    Image(systemName: "forward.end.fill").font(.system(size: 20)).frame(width: 44, height: 48)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .foregroundColor(colors.onSurface)
                .disabled(!state.hasNext)
                .opacity(state.hasNext ? 1 : 0.38)
                .accessibilityLabel("Bài kế")
                Button(action: onClose) {
                    Image(systemName: "xmark").font(.system(size: 18, weight: .semibold)).frame(width: 44, height: 48)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .foregroundColor(colors.onSurfaceVariant)
                .accessibilityLabel("Tắt bài đang phát")
            }
            .padding(8)
            MiniProgress(clock: clock, durationMs: state.durationMs)
        }
        .background(RoundedRectangle(cornerRadius: 24, style: .continuous).fill(colors.surfaceContainerHigh))
        .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 24, style: .continuous).strokeBorder(colors.primary.opacity(0.5), lineWidth: 1))
        .shadow(color: .black.opacity(0.2), radius: 6, x: 0, y: 3)
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
    }
}

/// Vạch tiến độ của thanh phát nhỏ: chỉ phần này vẽ lại mỗi nửa giây.
private struct MiniProgress: View {
    @ObservedObject var clock: PlaybackClock
    let durationMs: Int64
    @Environment(\.appColors) private var colors

    var body: some View {
        let progress = durationMs > 0 ? Double(clock.positionMs) / Double(durationMs) : 0
        ThinProgress(progress: progress, color: colors.primary, track: colors.primary.opacity(0.15))
    }
}
