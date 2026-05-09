import SwiftUI

struct SettingsView: View {
    @Environment(\.dismiss) private var dismiss

    @State private var baseURL: String
    @State private var managementKey: String
    @State private var foregroundRefreshInterval: Double
    @State private var backgroundRefreshInterval: Double
    @State private var launchAtLoginEnabled: Bool
    @State private var isSaving = false
    @State private var errorMessage: String?

    let onSave: (String, String, TimeInterval, TimeInterval, Bool) async throws -> Void

    init(
        baseURL: String,
        managementKey: String,
        foregroundRefreshInterval: TimeInterval,
        backgroundRefreshInterval: TimeInterval,
        launchAtLoginEnabled: Bool,
        onSave: @escaping (String, String, TimeInterval, TimeInterval, Bool) async throws -> Void
    ) {
        _baseURL = State(initialValue: baseURL)
        _managementKey = State(initialValue: managementKey)
        _foregroundRefreshInterval = State(initialValue: foregroundRefreshInterval)
        _backgroundRefreshInterval = State(initialValue: backgroundRefreshInterval)
        _launchAtLoginEnabled = State(initialValue: launchAtLoginEnabled)
        self.onSave = onSave
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("CLIProxyAPIBar")
                .font(.title3.bold())

            VStack(alignment: .leading, spacing: 8) {
                Text("CLIProxyAPI URL")
                    .font(.headline)
                TextField("https://your-cli-proxy-api", text: $baseURL)
                    .textFieldStyle(.roundedBorder)
            }

            VStack(alignment: .leading, spacing: 8) {
                Text("Management key")
                    .font(.headline)
                SecureField("sk-...", text: $managementKey)
                    .textFieldStyle(.roundedBorder)
            }

            HStack(spacing: 16) {
                intervalStepper(title: "Open refresh", value: $foregroundRefreshInterval, range: 5 ... 60, step: 5)
                intervalStepper(title: "Background refresh", value: $backgroundRefreshInterval, range: 30 ... 300, step: 15)
            }

            if let errorMessage {
                Text(errorMessage)
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(.red)
            }

            HStack(spacing: 12) {
                Toggle("Launch at login", isOn: $launchAtLoginEnabled)
                    .toggleStyle(.switch)
                    .font(.system(size: 12))

                Spacer()

                Button("Cancel") {
                    dismiss()
                }
                .keyboardShortcut(.cancelAction)

                Button(isSaving ? "Saving..." : "Save") {
                    isSaving = true
                    errorMessage = nil
                    Task {
                        do {
                            try await onSave(
                                baseURL,
                                managementKey,
                                foregroundRefreshInterval,
                                backgroundRefreshInterval,
                                launchAtLoginEnabled
                            )
                            await MainActor.run {
                                isSaving = false
                                dismiss()
                            }
                        } catch {
                            await MainActor.run {
                                isSaving = false
                                errorMessage = error.localizedDescription
                            }
                        }
                    }
                }
                .keyboardShortcut(.defaultAction)
                .disabled(isSaving || baseURL.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || managementKey.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
        }
        .padding(20)
        .frame(width: 420)
    }

    private func intervalStepper(title: String, value: Binding<Double>, range: ClosedRange<Double>, step: Double) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title)
                .font(.headline)
            HStack(spacing: 10) {
                Stepper(value: value, in: range, step: step) {
                    Text("\(Int(value.wrappedValue))s")
                        .font(.system(.body, design: .rounded))
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}
