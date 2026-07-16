import SwiftUI

struct FolderLookSettingsView: View {
    var body: some View {
        Form {
            Section {
                FeatureHeader(
                    title: "Folder Look",
                    subtitle: "Replaces Finder’s generic-folder artwork without modifying macOS system resources.",
                    systemImage: "folder"
                )
            }

            Section("Active Artwork") {
                LabeledContent("Current image") {
                    Text("QOLFolderLook.png")
                        .textSelection(.enabled)
                }
                LabeledContent("Scope") {
                    Text("Finder generic folders")
                }
            }

            Section {
                Text("/private/var/ammonia/core/tweaks/QOLFolderLook.png")
                    .font(.body.monospaced())
                    .textSelection(.enabled)
            } footer: {
                Text("QOL overrides Finder’s generic folder renderer. Custom folder icons, application icons, and the sealed system volume remain untouched.")
            }
        }
        .formStyle(.grouped)
        .navigationTitle("Folder Look")
    }
}
