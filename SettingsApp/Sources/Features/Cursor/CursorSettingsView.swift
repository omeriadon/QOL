import SwiftUI

struct CursorSettingsView: View {
    @Bindable var settings: QOLSettings

    var body: some View {
        Form {
            Section {
                FeatureHeader(
                    title: "Cursor",
                    subtitle: "Applies custom cursors across supported GUI processes. Changes apply live.",
                    systemImage: "cursorarrow"
                )
                CursorPreview(settings: settings)
                    .frame(height: 280)
            }

            Section("Fill") {
                Toggle("Enable Custom Cursor", isOn: $settings.cursorEnabled)
                Picker("Arrow style", selection: $settings.cursorShapeStyle) {
                    ForEach(CursorShapeStyle.allCases) { style in
                        Text(style.title).tag(style)
                    }
                }
                .pickerStyle(.segmented)
                LabeledContent("Size") {
                    Slider(value: $settings.cursorSize, in: 6...64)
                        .frame(width: 220)
                }
                LabeledContent("Corner radius") {
                    Slider(value: $settings.cursorCornerRadius, in: 0...32)
                        .frame(width: 220)
                }
                .disabled(settings.cursorShapeStyle == .sfArrow)
                ColorPicker("Color", selection: $settings.cursorFillColor, supportsOpacity: false)
                LabeledContent("Opacity") {
                    Slider(value: $settings.cursorFillOpacity, in: 0.05...1.0)
                        .frame(width: 220)
                }
            }

            Section("Outline") {
                Toggle("Enable Outline", isOn: $settings.cursorOutlineEnabled)
                ColorPicker("Color", selection: $settings.cursorOutlineColor, supportsOpacity: false)
                    .disabled(!settings.cursorOutlineEnabled)
                LabeledContent("Opacity") {
                    Slider(value: $settings.cursorOutlineOpacity, in: 0.05...1.0)
                        .frame(width: 220)
                }
                .disabled(!settings.cursorOutlineEnabled)
                LabeledContent("Width") {
                    Slider(value: $settings.cursorOutlineWidth, in: 0.5...5.0)
                        .frame(width: 220)
                }
                .disabled(!settings.cursorOutlineEnabled)
            }

            Section {
                Label("The full common cursor set is injected into supported GUI processes.", systemImage: "checkmark.circle")
                Label("The SkyLight fallback and active applications refresh when settings change.", systemImage: "arrow.trianglehead.2.clockwise.rotate.90")
            } header: {
                Text("System-wide status")
            }
        }
        .formStyle(.grouped)
        .navigationTitle("Cursor")
    }
}
