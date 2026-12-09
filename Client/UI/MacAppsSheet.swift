import SidePaneKit
import SwiftUI

struct MacAppsSheet: View {
    @ObservedObject var hostSettings: HostSettingsModel
    let initialSort: AppUsageSort
    let onRefresh: () -> Void
    let onQuit: (AppUsage) -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var appToQuit: AppUsage?
    @State private var sort = AppUsageSort.cpu
    @State private var query = ""
    private let accent = Color(uiColor: UIColor(hex: UIConstants.accentHex))
    private let secondary = Color(uiColor: UIColor(hex: UIConstants.secondaryTextHex))

    var body: some View {
        VStack(alignment: .leading, spacing: MacSettingsUIConstants.appSheetSpacing) {
            HStack {
                Text(MacSettingsUIConstants.appsRowTitle)
                    .font(.system(size: MacSettingsUIConstants.appSheetTitleSize, weight: .bold))
                Spacer()
                Button("OK") { dismiss() }
                    .font(.system(size: UIConstants.panelRowFontSize, weight: .semibold))
            }
            HStack(spacing: MacSettingsUIConstants.appRowSpacing) {
                searchField
                Picker("Ordenar por", selection: $sort) {
                    ForEach(AppUsageSort.allCases, id: \.self) { sort in
                        Text(sort.title).tag(sort)
                    }
                }
                .pickerStyle(.segmented)
                .fixedSize()
            }
            Text(MacSettingsUIConstants.appsDetail)
                .font(.system(size: UIConstants.panelCaptionSize))
                .foregroundStyle(secondary)
                .fixedSize(horizontal: false, vertical: true)
            content
        }
        .padding(MacSettingsUIConstants.appSheetPadding)
        .presentationDetents([.medium, .large])
        .presentationBackground(Color(uiColor: UIColor(hex: UIConstants.panelBackgroundHex)))
        .preferredColorScheme(.dark)
        .onAppear { sort = initialSort }
        .task {
            while !Task.isCancelled {
                onRefresh()
                try? await Task.sleep(for: MacSettingsUIConstants.appsPollInterval)
            }
        }
        .alert(
            appToQuit.map { "Fechar \($0.name) no Mac?" } ?? "",
            isPresented: Binding(get: { appToQuit != nil }, set: { if !$0 { appToQuit = nil } }),
            presenting: appToQuit
        ) { app in
            Button("Fechar", role: .destructive) { onQuit(app) }
            Button("Cancelar", role: .cancel) {}
        }
    }

    private var searchField: some View {
        HStack(spacing: 6) {
            Image(systemName: "magnifyingglass")
                .foregroundStyle(secondary)
            TextField("Buscar app", text: $query)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
            if !query.isEmpty {
                Button { query = "" } label: {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundStyle(secondary)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Limpar busca")
            }
        }
        .font(.system(size: UIConstants.panelRowFontSize))
        .padding(.horizontal, 10)
        .frame(height: MacSettingsUIConstants.searchFieldHeight)
        .background(.white.opacity(UIConstants.panelGroupOpacity), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
    }

    private func filtered(_ apps: [AppUsage]) -> [AppUsage] {
        let term = query.trimmingCharacters(in: .whitespaces)
        let matching = term.isEmpty ? apps : apps.filter { $0.name.localizedStandardContains(term) }
        return sort.sorted(matching)
    }

    @ViewBuilder
    private var content: some View {
        if let apps = hostSettings.apps {
            let shown = filtered(apps)
            if shown.isEmpty {
                Text(apps.isEmpty ? "Nenhum app aberto." : "Nenhum app com esse nome.")
                    .font(.system(size: UIConstants.panelRowFontSize))
                    .foregroundStyle(secondary)
                Spacer(minLength: 0)
            } else {
                let maxValue = max(apps.map(sort.value).max() ?? 1, 1)
                Text("\(shown.count) de \(apps.count) apps")
                    .font(.system(size: UIConstants.panelCaptionSize))
                    .foregroundStyle(secondary)
                    .monospacedDigit()
                ScrollView {
                    LazyVStack(spacing: MacSettingsUIConstants.appRowSpacing) {
                        ForEach(shown) { app in
                            row(app, fraction: sort.value(of: app) / maxValue)
                        }
                    }
                }
                .scrollDismissesKeyboard(.immediately)
            }
        } else {
            ProgressView()
                .frame(maxWidth: .infinity)
            Spacer(minLength: 0)
        }
    }

    private func row(_ app: AppUsage, fraction: Double) -> some View {
        HStack(spacing: MacSettingsUIConstants.appRowSpacing) {
            icon(app)
            VStack(alignment: .leading, spacing: MacSettingsUIConstants.rowTitleSpacing) {
                Text(app.name)
                    .font(.system(size: UIConstants.panelRowFontSize))
                    .lineLimit(1)
                GeometryReader { proxy in
                    Capsule()
                        .fill(accent)
                        .frame(width: proxy.size.width * min(max(fraction, MacSettingsUIConstants.appBarMinFraction), 1))
                }
                .frame(height: MacSettingsUIConstants.appBarHeight)
            }
            VStack(alignment: .trailing, spacing: MacSettingsUIConstants.rowTitleSpacing) {
                Text("\(Int(app.cpuPercent.rounded()))% CPU")
                    .foregroundStyle(sort == .memory ? secondary : Color.white)
                Text(app.memoryBytes.formatted(.byteCount(style: .memory)))
                    .foregroundStyle(sort == .memory ? Color.white : secondary)
            }
            .font(.system(size: UIConstants.panelCaptionSize))
            .monospacedDigit()
            Button("Fechar") { appToQuit = app }
                .font(.system(size: UIConstants.panelButtonFontSize, weight: .semibold))
                .buttonStyle(.bordered)
        }
    }

    private func icon(_ app: AppUsage) -> some View {
        Group {
            if let data = hostSettings.icons[app.pid], let image = UIImage(data: data) {
                Image(uiImage: image)
                    .resizable()
            } else {
                Image(systemName: "app")
                    .resizable()
                    .foregroundStyle(secondary)
            }
        }
        .scaledToFit()
        .frame(width: MacSettingsUIConstants.appIconSize, height: MacSettingsUIConstants.appIconSize)
        .clipShape(RoundedRectangle(cornerRadius: MacSettingsUIConstants.appIconCornerRadius, style: .continuous))
        .accessibilityHidden(true)
    }
}
