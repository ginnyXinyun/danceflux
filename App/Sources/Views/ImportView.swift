import SwiftUI
import PhotosUI

// MARK: - Screen · 导入
//
// Bright and casual: pick your take + the reference, then "开始分析". No stage here — the dark only
// shows up once there's something to play back.

struct ImportView: View {
    /// The dance picked on the home spiral, if any — pre-fills the "标准视频" slot as the reference.
    var standardName: String? = nil
    var onStart: () -> Void

    @State private var yourVideo: PhotosPickerItem?
    @State private var refVideo: PhotosPickerItem?

    /// The reference is satisfied either by picking a video or by arriving with a chosen dance.
    private var refReady: Bool { refVideo != nil || standardName != nil }
    private var bothChosen: Bool { yourVideo != nil && refReady }

    var body: some View {
        ZStack {
            Palette.bg.ignoresSafeArea()

            VStack(alignment: .leading, spacing: 0) {
                // Wordmark / intro.
                VStack(alignment: .leading, spacing: 8) {
                    Text("对帧 Reframe")
                        .font(.rounded(30, .heavy))
                        .foregroundStyle(Palette.text)
                    Text("挑两段视频,看看你跟标准差在哪、怎么改。")
                        .font(.system(size: 15))
                        .foregroundStyle(Palette.muted)
                }
                .padding(.top, 12)
                .padding(.bottom, 26)

                // The two pickers.
                VStack(spacing: 14) {
                    PhotosPicker(selection: $yourVideo, matching: .videos) {
                        PickerCard(role: .you, chosen: yourVideo != nil)
                    }
                    PhotosPicker(selection: $refVideo, matching: .videos) {
                        PickerCard(role: .standard, chosen: refReady, presetName: standardName)
                    }
                }

                Spacer(minLength: 24)

                // Start.
                Button(action: onStart) {
                    Text(bothChosen ? "开始分析" : "开始分析（用示例数据）")
                        .font(.rounded(17, .semibold))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 16)
                        .foregroundStyle(.white)
                        .background(
                            RoundedRectangle(cornerRadius: 20, style: .continuous)
                                .fill(Palette.text)
                        )
                }
                .buttonStyle(.plain)

                Text("真机分析将读取你选的视频;本预览用内置示例。")
                    .font(.system(size: 11.5))
                    .foregroundStyle(Palette.muted)
                    .frame(maxWidth: .infinity, alignment: .center)
                    .padding(.top, 10)
            }
            .padding(.horizontal, 22)
            .padding(.bottom, 20)
        }
    }
}

// MARK: - Picker card

private struct PickerCard: View {
    enum Role { case you, standard }
    let role: Role
    let chosen: Bool
    /// When the standard came from the home spiral, name it here instead of the generic hint.
    var presetName: String? = nil

    private var accent: Color { role == .you ? Palette.you : Palette.std }
    private var soft: Color { role == .you ? Palette.youSoft : Palette.stdSoft }
    private var title: String { role == .you ? "你的视频" : "标准视频" }
    private var hint: String {
        if role == .standard, let presetName { return "已选『\(presetName)』· 抖音热舞" }
        return role == .you ? "你的翻跳 / 练习片段" : "原版 / 想对齐的那条"
    }
    private var glyph: String { role == .you ? "person.fill" : "star.fill" }

    var body: some View {
        HStack(spacing: 14) {
            ZStack {
                RoundedRectangle(cornerRadius: 16, style: .continuous).fill(soft)
                Image(systemName: glyph)
                    .font(.system(size: 22, weight: .semibold))
                    .foregroundStyle(accent)
            }
            .frame(width: 54, height: 54)

            VStack(alignment: .leading, spacing: 3) {
                Text(title).font(.rounded(17, .semibold)).foregroundStyle(Palette.text)
                Text(hint).font(.system(size: 12.5)).foregroundStyle(Palette.muted)
            }

            Spacer()

            if chosen {
                Image(systemName: "checkmark.circle.fill")
                    .font(.system(size: 24)).foregroundStyle(accent)
            } else {
                Image(systemName: "plus.circle.fill")
                    .font(.system(size: 24)).foregroundStyle(Palette.border)
            }
        }
        .padding(14)
        .background(
            RoundedRectangle(cornerRadius: 20, style: .continuous).fill(Palette.surface)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .stroke(chosen ? accent.opacity(0.5) : Palette.border, lineWidth: 1.5)
        )
    }
}

#Preview("导入") {
    ImportView(onStart: {})
        .preferredColorScheme(.light)
}
