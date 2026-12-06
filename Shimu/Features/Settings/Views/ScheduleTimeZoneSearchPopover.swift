import SwiftUI

struct ScheduleTimeZoneSearchPopover: View {
    let selectedTimeZone: WallpaperScheduleTimeZone
    let onSelect: (WallpaperScheduleTimeZone) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var query = ""
    @FocusState private var isSearchFocused: Bool

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 8) {
                Image(systemName: "magnifyingglass")
                    .foregroundStyle(.secondary)
                    .accessibilityHidden(true)
                TextField("搜索城市、时区或 UTC 偏移", text: $query)
                    .textFieldStyle(.plain)
                    .focused($isSearchFocused)
                    .onSubmit {
                        guard !query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return }
                        if ScheduleTimeZoneCatalog.matchesSystemOption(query: query) {
                            select(.system)
                        } else if let entry = ScheduleTimeZoneCatalog.search(query).first {
                            select(.custom(entry.id))
                        }
                    }
                    .accessibilityIdentifier("settings.schedule.timeZone.searchField")
                if !query.isEmpty {
                    Button("清除搜索", systemImage: "xmark.circle.fill", action: clear)
                        .labelStyle(.iconOnly)
                        .buttonStyle(.plain)
                        .foregroundStyle(.secondary)
                }
            }
            .padding(8)
            Divider()
            results
        }
        .frame(width: 280, height: 320)
        .onAppear { isSearchFocused = true }
        .onExitCommand { dismiss() }
    }

    @ViewBuilder private var results: some View {
        let isSearching = !query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        let entries = isSearching ? ScheduleTimeZoneCatalog.search(query) : ScheduleTimeZoneCatalog.allEntries
        let showsSystem = !isSearching || ScheduleTimeZoneCatalog.matchesSystemOption(query: query)
        if entries.isEmpty && !showsSystem {
            VStack(spacing: 8) {
                Image(systemName: "globe").accessibilityHidden(true)
                Text("未找到匹配的时区").foregroundStyle(.secondary)
                Button("清除搜索", action: clear)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else {
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 4) {
                    if showsSystem {
                        row("跟随系统", subtitle: ScheduleTimeZoneCatalog.systemDescription(),
                            offset: "", choice: .system)
                    }
                    if !isSearching {
                        header("常用时区")
                        ForEach(ScheduleTimeZoneCatalog.commonEntries) { entryRow($0) }
                        header("全部时区")
                    }
                    ForEach(entries) { entryRow($0) }
                }
                .padding(.vertical, 4)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }

    private func clear() {
        query = ""
        isSearchFocused = true
    }

    private func select(_ choice: WallpaperScheduleTimeZone) {
        onSelect(choice)
        dismiss()
    }

    private func header(_ title: String) -> some View {
        Text(title)
            .font(.caption.weight(.medium))
            .foregroundStyle(.secondary)
            .padding(.horizontal, 12)
            .padding(.top, 8)
            .accessibilityAddTraits(.isHeader)
    }

    private func entryRow(_ entry: ScheduleTimeZoneEntry) -> some View {
        row(entry.displayName, subtitle: entry.regionSubtitle, offset: entry.utcOffsetLabel(), choice: .custom(entry.id))
    }

    private func row(_ title: String, subtitle: String, offset: String, choice: WallpaperScheduleTimeZone) -> some View {
        let selected = choice == selectedTimeZone
        return Button {
            select(choice)
        } label: {
            HStack(spacing: 8) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(title).font(.body)
                    Text(subtitle).font(.caption2).foregroundStyle(.secondary).lineLimit(1)
                }
                Spacer(minLength: 4)
                Text(offset).font(.caption).monospacedDigit().foregroundStyle(.secondary)
                Image(systemName: "checkmark")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(Color.accentColor)
                    .opacity(selected ? 1 : 0)
                    .frame(width: 12)
                    .accessibilityHidden(true)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 4)
            .background(Color.accentColor.opacity(selected ? 0.12 : 0), in: .rect(cornerRadius: 4))
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .focusable(interactions: .edit)
        .onKeyPress(.return) {
            select(choice)
            return .handled
        }
        .accessibilityLabel([title, subtitle, offset].filter { !$0.isEmpty }.joined(separator: "，"))
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}
