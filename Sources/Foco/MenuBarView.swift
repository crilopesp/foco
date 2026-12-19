import SwiftUI

struct MenuBarView: View {
    @ObservedObject var state: AppState
    let onQuit: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 10) {
                ZStack {
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .fill(state.isEnabled ? Color.accentColor : Color.secondary.opacity(0.18))
                        .frame(width: 32, height: 32)
                    Image(systemName: state.isEnabled ? "scope" : "viewfinder")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(state.isEnabled ? .white : .primary)
                }

                VStack(alignment: .leading, spacing: 1) {
                    Text("Foco")
                        .font(.headline)
                    Text(state.isEnabled ? "Modo cine activo" : "En pausa")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                Spacer()

                Button {
                    state.toggle()
                } label: {
                    Text(state.isEnabled ? "Activo" : "Activar")
                        .font(.caption.weight(.semibold))
                        .padding(.horizontal, 10)
                        .padding(.vertical, 4)
                }
                .buttonStyle(.borderedProminent)
                .tint(state.isEnabled ? .accentColor : .secondary)
                .controlSize(.small)
            }

            Divider()

            VStack(alignment: .leading, spacing: 6) {
                Text("Intensidad")
                    .font(.subheadline.weight(.medium))

                Picker("Intensidad", selection: $state.dimMode) {
                    ForEach(DimMode.allCases) { mode in
                        Text(mode.title).tag(mode)
                    }
                }
                .pickerStyle(.segmented)
                .labelsHidden()
            }

            VStack(alignment: .leading, spacing: 6) {
                Text("Apariencia")
                    .font(.subheadline.weight(.medium))

                Picker("Apariencia", selection: $state.theme) {
                    ForEach(BackdropTheme.allCases) { theme in
                        Text(theme.title).tag(theme)
                    }
                }
                .pickerStyle(.segmented)
                .labelsHidden()
            }

            Divider()

            HStack {
                Text("Atajo: ⌃⌥⌘F")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Spacer()
                Button("Salir") {
                    onQuit()
                }
                .buttonStyle(.plain)
                .font(.caption.weight(.medium))
                .foregroundStyle(.secondary)
            }
        }
        .padding(16)
        .frame(width: 260)
        .fixedSize(horizontal: true, vertical: true)
    }
}
