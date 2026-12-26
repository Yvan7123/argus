import SwiftUI

struct SettingsView: View {
    @EnvironmentObject private var lib: Library

    var body: some View {
        Form {
            Section("更新") {
                Toggle("启动时刷新 Homebrew 目录", isOn: Binding(
                    get: { lib.refreshOnLaunch },
                    set: { lib.setRefreshOnLaunch($0) }
                ))
                Picker("自动扫描间隔", selection: Binding(
                    get: { lib.refreshSchedule },
                    set: { lib.setRefreshSchedule($0) }
                )) {
                    ForEach(RefreshSchedule.allCases) { schedule in
                        Text(schedule.rawValue).tag(schedule)
                    }
                }
                Text("按所选间隔重新扫描应用列表；不会自动升级其他应用。")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Section("扫描目录") {
                Text("默认扫描 /Applications、用户 Applications 和系统应用目录。")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                if lib.extraFolders.isEmpty {
                    Text("还没有额外目录。").foregroundStyle(.secondary)
                }
                ForEach(lib.extraFolders, id: \.self) { path in
                    HStack {
                        Text(path).lineLimit(1).truncationMode(.middle)
                        Spacer()
                        Button("移除") { Task { await lib.removeFolder(path) } }
                            .disabled(lib.busy != nil)
                    }
                }
                Button("添加扫描目录…") { Task { await lib.folder() } }
                    .disabled(lib.busy != nil)
            }
            Section("关于") {
                LabeledContent("名称", value: ProductName.display)
                LabeledContent("版本", value: lib.currentVersion)
            }
        }
        .formStyle(.grouped)
        .frame(width: 520, height: 460)
    }
}