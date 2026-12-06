import SwiftUI

struct BeijingScheduleSettingsSection: View {
    @Environment(ShimuAppModel.self) private var appModel
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @AppStorage(BeijingWallpaperSchedulePreference.key)
    private var isScheduleEnabled = BeijingWallpaperSchedulePreference.defaultValue
    @AppStorage(BeijingWallpaperSchedulePreference.lightMinutesKey)
    private var lightMinutes = BeijingWallpaperSchedulePreference.defaultLightMinutes
    @AppStorage(BeijingWallpaperSchedulePreference.darkMinutesKey)
    private var darkMinutes = BeijingWallpaperSchedulePreference.defaultDarkMinutes
    @AppStorage(BeijingWallpaperSchedulePreference.timeZoneIdentifierKey)
    private var timeZoneIdentifier = BeijingWallpaperSchedulePreference.defaultTimeZoneIdentifier
    @State private var isShowingTimeZonePicker = false
    @State private var systemTimeZoneRevision = 0

    private struct Selection: Equatable {
        let light: WallpaperScheduleTime
        let dark: WallpaperScheduleTime
    }

    private var selection: Selection {
        Selection(light: WallpaperScheduleTime(minutesSinceMidnight: lightMinutes),
                  dark: WallpaperScheduleTime(minutesSinceMidnight: darkMinutes))
    }

    @State private var lastScheduled: Selection?
    @State private var timeRowsHeight: CGFloat?
    @State private var expansion: CGFloat?

    private var visibleTimeRowsHeight: CGFloat? {
        let fraction = expansion ?? (isScheduleEnabled ? 1 : 0)
        guard fraction > 0 else { return 0 }
        return timeRowsHeight.map { $0 * fraction }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            SettingsToggleRow(title: "定时切换外观与壁纸", isOn: $isScheduleEnabled)
                .help("按设定时间自动切换系统外观并轮换对应分组壁纸；睡眠或值守错过的时段会在恢复后补切")
                .accessibilityIdentifier("settings.beijingSchedule.toggle")

            VStack(alignment: .leading, spacing: 8) {
                timeRow("浅色模式", symbol: "sun.max", minutes: $lightMinutes,
                        label: "浅色模式切换时间", identifier: "settings.schedule.lightTime")
                timeRow("深色模式", symbol: "moon", minutes: $darkMinutes,
                        label: "深色模式切换时间", identifier: "settings.schedule.darkTime")
                timeZoneRow

                if selection.light == selection.dark {
                    Label("浅色与深色切换时间不能相同", systemImage: "exclamationmark.triangle")
                        .foregroundStyle(.orange)
                        .accessibilityIdentifier("settings.schedule.conflict")
                } else if let message = appModel.scheduledFailureMessage {
                    Label(message, systemImage: "exclamationmark.triangle")
                        .foregroundStyle(.red)
                        .accessibilityIdentifier("settings.beijingSchedule.error")
                }
            }
            .font(.caption)
            .padding(.horizontal, 12)
            .padding(.bottom, 12)
            .fixedSize(horizontal: false, vertical: true)
            .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { timeRowsHeight = $0 }
            .opacity(isScheduleEnabled ? 1 : 0)
            .animation(reduceMotion ? nil : .easeInOut(duration: 0.2), value: isScheduleEnabled)
            .frame(height: visibleTimeRowsHeight, alignment: .top)
            .clipped()
            .disabled(!isScheduleEnabled)
            .accessibilityHidden(!isScheduleEnabled)
        }
        .task(id: isScheduleEnabled) { await resizeTimeRows() }
        .onChange(of: isScheduleEnabled) {
            if !isScheduleEnabled { isShowingTimeZonePicker = false }
            lastScheduled = selection
            appModel.syncWallpaperSchedule()
        }
        .onAppear { lastScheduled = selection }
        .onReceive(NotificationCenter.default.publisher(for: .NSSystemTimeZoneDidChange)) { _ in
            systemTimeZoneRevision += 1
        }
        .task(id: selection) {
            let edited = selection
            guard isScheduleEnabled, lastScheduled != edited else { return }
            do { try await Task.sleep(for: .milliseconds(450)) } catch { return }
            guard !Task.isCancelled, isScheduleEnabled, edited == selection, lastScheduled != edited else { return }
            lastScheduled = edited
            appModel.rescheduleWallpaperSchedule()
        }
        .onDisappear {
            // 关闭窗口会取消防抖任务，在离开前应用最后一次编辑。
            if isScheduleEnabled, lastScheduled != selection {
                lastScheduled = selection
                appModel.rescheduleWallpaperSchedule()
            }
        }
    }

    // Settings 根据理想高度调整窗口；仅对控件做隐式动画会使窗口直接跳到终值。
    private func resizeTimeRows() async {
        let target: CGFloat = isScheduleEnabled ? 1 : 0
        guard let start = expansion, start != target, !reduceMotion else {
            expansion = target
            return
        }
        let clock = ContinuousClock()
        let began = clock.now
        while !Task.isCancelled {
            let fraction = min(1, (clock.now - began) / .milliseconds(200))
            expansion = start + (target - start) * UnitCurve.easeInOut.value(at: fraction)
            if fraction >= 1 { return }
            do { try await Task.sleep(for: .milliseconds(16)) } catch { return }
        }
    }

    private func timeRow(_ title: LocalizedStringKey, symbol: String, minutes: Binding<Int>,
                         label: LocalizedStringKey, identifier: String) -> some View {
        HStack(spacing: 8) {
            Label(title, systemImage: symbol)
                .font(.body)
            Spacer()
            DatePicker("", selection: dateBinding(minutes), displayedComponents: .hourAndMinute)
                .labelsHidden()
                .datePickerStyle(.stepperField)
                .controlSize(.small)
                .accessibilityLabel(Text(label))
                .accessibilityIdentifier(identifier)
        }
    }

    private var selectedTimeZone: WallpaperScheduleTimeZone {
        WallpaperScheduleTimeZone(storedIdentifier: timeZoneIdentifier)
    }

    private var timeZoneRow: some View {
        let _ = systemTimeZoneRevision
        let selection = selectedTimeZone
        let entry = ScheduleTimeZoneCatalog.entry(for: selection.storedIdentifier)
        let title = selection == .system ? ScheduleTimeZoneCatalog.systemButtonLabel()
            : entry?.compactButtonLabel() ?? selection.storedIdentifier
        return HStack(spacing: 8) {
            Label("时区", systemImage: "globe").font(.body)
            Spacer(minLength: 8)
            Menu {
                timeZoneOption(ScheduleTimeZoneCatalog.systemMenuLabel(), choice: .system)
                Divider()
                if case .custom(let id) = selection, entry?.isCommon != true {
                    timeZoneOption(entry?.menuLabel() ?? id, choice: selection)
                    Divider()
                }
                ForEach(ScheduleTimeZoneCatalog.commonEntries) { common in
                    timeZoneOption(common.menuLabel(), choice: .custom(common.id))
                }
                Divider()
                Button("更多时区…") { isShowingTimeZonePicker = true }
            } label: {
                Text(title).lineLimit(1).truncationMode(.tail)
            }
            .controlSize(.small)
            .fixedSize(horizontal: true, vertical: false)
            .help(selection == .system ? "当前按系统时区运行：\(ScheduleTimeZoneCatalog.systemDescription())" : "当前固定按「\(title)」运行")
            .accessibilityLabel("定时切换时区")
            .accessibilityValue(title)
            .accessibilityIdentifier("settings.schedule.timeZone")
            .popover(isPresented: $isShowingTimeZonePicker, arrowEdge: .trailing) {
                ScheduleTimeZoneSearchPopover(selectedTimeZone: selection, onSelect: selectTimeZone)
            }
        }
    }

    private func timeZoneOption(_ title: String, choice: WallpaperScheduleTimeZone) -> some View {
        Toggle(title, isOn: Binding(get: { selectedTimeZone == choice }, set: { _ in selectTimeZone(choice) }))
    }

    private func selectTimeZone(_ choice: WallpaperScheduleTimeZone) {
        guard choice.storedIdentifier != timeZoneIdentifier else { return }
        timeZoneIdentifier = choice.storedIdentifier
        if isScheduleEnabled {
            lastScheduled = selection
            appModel.rescheduleWallpaperSchedule()
        }
    }

    private func dateBinding(_ minutes: Binding<Int>) -> Binding<Date> {
        Binding {
            WallpaperScheduleTime(minutesSinceMidnight: minutes.wrappedValue).dateForPicker()
        } set: { date in
            let newValue = WallpaperScheduleTime(date: date).minutesSinceMidnight
            guard newValue != minutes.wrappedValue else { return }
            minutes.wrappedValue = newValue
        }
    }
}
