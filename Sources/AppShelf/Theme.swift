import SwiftUI

enum ShelfStyle {
    static let accent = Color(red: 0.16, green: 0.50, blue: 0.38)
}

struct CardSurface: ViewModifier {
    func body(content: Content) -> some View {
        content
            .background(.thinMaterial, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .strokeBorder(.separator.opacity(0.55), lineWidth: 1)
            )
    }
}

extension View {
    func shelfCard() -> some View { modifier(CardSurface()) }
}

struct ShelfSearchBar: View {
    @Binding var text: String
    var prompt: String
    var focused: FocusState<Bool>.Binding
    var onConfirm: () -> Void
    var onClear: () -> Void

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: "magnifyingglass")
                .font(.body.weight(.medium))
                .foregroundStyle(.secondary)
            TextField(prompt, text: $text)
                .textFieldStyle(.plain)
                .focused(focused)
                .onSubmit(onConfirm)
            if !text.isEmpty {
                Button(action: onClear) {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundStyle(.secondary)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("清除搜索")
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 9)
        .background(.background, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .strokeBorder(.separator.opacity(0.9), lineWidth: 1)
        )
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("搜索应用")
        .accessibilityHint("输入名称后按回车，在应用列表中显示结果")
    }
}

enum ProductName {
    static let chinese = "Argus"
    static let display = "Argus"
    static let tagline = "本机应用与开发环境"
}

struct SelfUpdateBanner: View {
    let release: AppRelease
    var onUpdate: () -> Void
    var onDismiss: () -> Void

    var body: some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: "arrow.down.circle.fill")
                .font(.title3)
                .foregroundStyle(ShelfStyle.accent)
            VStack(alignment: .leading, spacing: 4) {
                Text("Argus \(release.version) 可用")
                    .font(.subheadline.weight(.semibold))
                Text(release.notes)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 8)
            Button("更新", action: onUpdate)
                .controlSize(.small)
            Button(action: onDismiss) {
                Image(systemName: "xmark")
            }
            .buttonStyle(.plain)
            .foregroundStyle(.secondary)
            .accessibilityLabel("忽略此版本")
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .background(ShelfStyle.accent.opacity(0.08))
        .overlay(alignment: .bottom) {
            Rectangle().fill(.separator.opacity(0.55)).frame(height: 1)
        }
    }
}

struct HomebrewBanner: View {
    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: "shippingbox")
                .font(.title3)
                .foregroundStyle(.orange)
            VStack(alignment: .leading, spacing: 4) {
                Text("未检测到 Homebrew").font(.headline)
                Text("仍可浏览、启动和卸载独立安装的应用。检查 cask 更新、安装开发工具需要 Homebrew。")
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 8)
            Button("了解 Homebrew") {
                NSWorkspace.shared.open(URL(string: "https://brew.sh")!)
            }
        }
        .padding(14)
        .shelfCard()
    }
}
