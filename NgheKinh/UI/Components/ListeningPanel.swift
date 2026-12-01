import SwiftUI

/**
 Lúc đang nghe giọng nói: micro to nhấp nháy, lời mời nói, chữ điện thoại nghe được tới lúc này, nút "Xong" to và nút đỏ
 "✕ Đóng" để thôi. Nói xong, im lặng một chút là tự xong.
 */
struct ListeningPanel: View {
    @ObservedObject var listener: SpeechListener
    let prompt: String
    @Environment(\.appColors) private var colors
    @State private var pulse = false

    var body: some View {
        VStack(spacing: 14) {
            ZStack {
                Circle().fill(colors.primary.opacity(0.18)).frame(width: 120, height: 120).scaleEffect(pulse ? 1.15 : 0.9)
                Circle().fill(colors.primary).frame(width: 84, height: 84)
                Image(systemName: "mic.fill").font(.system(size: 36)).foregroundColor(colors.onPrimary)
            }
            .onAppear {
                withAnimation(.easeInOut(duration: 0.8).repeatForever(autoreverses: true)) { pulse = true }
            }
            Text(prompt).appFont(.headlineSmall).foregroundColor(colors.onSurface).multilineTextAlignment(.center)
            Text(listener.partial.isEmpty ? "Đang nghe… Bác nói đi ạ." : "“\(listener.partial)”")
                .appFont(.titleMedium)
                .foregroundColor(listener.partial.isEmpty ? colors.onSurfaceVariant : colors.primary)
                .multilineTextAlignment(.center)
                .frame(minHeight: 48)
            Button {
                listener.finish()
            } label: {
                IconLabel(systemImage: "checkmark", title: "Xong", style: .titleLarge, iconSize: 22)
            }
            .appStyle(.filled, minHeight: 60, fullWidth: true)
            SheetCloseButton(action: { listener.cancel() }, fullWidth: true)
        }
        .padding(.vertical, 8)
    }
}

/// Bảng nghe giọng nói, dùng ở ô tìm kiếm: nghe xong là đóng bảng và tìm luôn.
struct ListeningSheet: View {
    @ObservedObject var listener: SpeechListener
    let prompt: String
    let onDismiss: () -> Void
    @Environment(\.appColors) private var colors

    var body: some View {
        VStack {
            if listener.isListening {
                ListeningPanel(listener: listener, prompt: prompt)
            } else if let message = listener.errorMessage {
                VStack(spacing: 16) {
                    Image(systemName: "mic.slash").font(.system(size: 40)).foregroundColor(colors.onSurfaceVariant)
                    Text(message)
                        .appFont(.titleMedium)
                        .foregroundColor(colors.onSurface)
                        .multilineTextAlignment(.center)
                    SheetCloseButton(action: onDismiss, fullWidth: true)
                }
            } else {
                // Đang xin phép dùng micro, hay đang bật micro.
                VStack(spacing: 16) {
                    ProgressView().tint(colors.primary)
                    Text("Đang chuẩn bị nghe…").appFont(.titleMedium).foregroundColor(colors.onSurfaceVariant)
                    SheetCloseButton(action: onDismiss, fullWidth: true)
                }
            }
        }
        .padding(20)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .appSheetBackground(colors.surfaceContainerLow)
        .onChange(of: listener.isListening) { listening in
            if !listening && listener.errorMessage == nil { onDismiss() }
        }
    }
}

extension View {
    /// Nền của bảng kéo lên (iOS 16.4 trở lên tô được cả nền bảng; máy cũ hơn thì tô phần nội dung).
    @ViewBuilder
    func appSheetBackground(_ color: Color) -> some View {
        if #available(iOS 16.4, *) {
            self.background(color.ignoresSafeArea()).presentationBackground(color)
        } else {
            self.background(color.ignoresSafeArea())
        }
    }
}
