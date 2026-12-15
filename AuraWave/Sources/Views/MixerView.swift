import SwiftUI

struct MixerView: View {
    @EnvironmentObject var player: AudioPlayerViewModel
    @Environment(\.isPresented) private var isPresented
    @Environment(\.dismiss) private var dismiss

    @State private var showingSaveSheet = false
    @State private var isBrainwaveExpanded = false

    private let tileColumns: [GridItem] = [
        GridItem(.flexible(), spacing: 10),
        GridItem(.flexible(), spacing: 10)
    ]

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 18) {
                compactHeader
                masterVolumeCard
                ForEach(SoundLayerCategory.allCases) { category in
                    soundSection(for: category)
                }
                brainwaveCard
            }
            .padding(.horizontal, 16)
            .padding(.top, 10)
            .padding(.bottom, 20)
        }
        .auraBackground(accentHexes: player.activeMode.gradientHexes)
        .navigationTitle("Bộ trộn")
        .navigationBarTitleDisplayMode(.inline)
        .toolbarColorScheme(.dark, for: .navigationBar)
        .toolbarBackground(AuraTheme.tabBarBackground.opacity(0.95), for: .tabBar)
        .toolbarBackground(.visible, for: .tabBar)
        .toolbar {
            ToolbarItem(placement: .navigationBarLeading) {
                Button("Đặt lại") {
                    player.resetCurrentMode()
                }
                .frame(minWidth: 44, minHeight: 44)
                .foregroundStyle(AuraTheme.textSecondary)
                .accessibilityLabel("Đặt lại chế độ hiện tại")
            }

            ToolbarItemGroup(placement: .navigationBarTrailing) {
                Button {
                    showingSaveSheet = true
                } label: {
                    Label("Lưu", systemImage: "bookmark.fill")
                        .font(.subheadline.weight(.semibold))
                        .frame(minWidth: 44, minHeight: 44)
                        .foregroundStyle(AuraTheme.accentSecondary)
                }

                if isPresented {
                    Button("Xong") {
                        dismiss()
                    }
                    .font(.subheadline.weight(.semibold))
                    .frame(minWidth: 44, minHeight: 44)
                    .foregroundStyle(AuraTheme.textPrimary)
                }
            }
        }
        .sheet(isPresented: $showingSaveSheet) {
            SaveMixSheet()
                .environmentObject(player)
        }
    }

    // MARK: - Header & master volume

    private var compactHeader: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(player.activeTitle)
                .font(.title3.weight(.bold))
                .foregroundStyle(AuraTheme.textPrimary)
                .lineLimit(1)

            Text(
                player.brainwave.isEnabled
                    ? "\(player.activeLayerCount) lớp âm • \(player.brainwave.band.displayName) \(AuraFormat.formatFrequency(player.currentEffectiveBeatHz))"
                    : "\(player.activeLayerCount) lớp âm • Tắt sóng não"
            )
            .font(.footnote)
            .monospacedDigit()
            .foregroundStyle(AuraTheme.textSecondary)
            .lineLimit(1)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }

    private var masterVolumeCard: some View {
        let masterBinding = Binding<Double>(
            get: { player.masterVolume },
            set: { player.setMasterVolume($0) }
        )

        return VStack(alignment: .leading, spacing: 10) {
            HStack {
                Label("Âm lượng tổng", systemImage: "speaker.wave.3.fill")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(AuraTheme.textPrimary)

                Spacer()

                Text(AuraFormat.formatPercent(player.masterVolume))
                    .font(.subheadline.weight(.bold))
                    .monospacedDigit()
                    .foregroundStyle(AuraTheme.accentSecondary)
            }

            Slider(value: masterBinding, in: 0.0...1.0)
                .tint(AuraTheme.accentSecondary)
                .frame(minHeight: 44)
                .accessibilityLabel("Âm lượng tổng")
        }
        .glassCard(cornerRadius: 20, padding: 16)
    }

    // MARK: - Ambient sounds

    @ViewBuilder
    private func soundSection(for category: SoundLayerCategory) -> some View {
        let items = player.layers.filter { $0.kind.category == category }
        if !items.isEmpty {
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Text(category.displayName)
                        .font(.headline.weight(.bold))
                        .foregroundStyle(AuraTheme.textPrimary)

                    Spacer()

                    let onCount = items.filter(\.isEnabled).count
                    if onCount > 0 {
                        Text("\(onCount) đang bật")
                            .font(.caption.weight(.semibold))
                            .monospacedDigit()
                            .foregroundStyle(AuraTheme.textSecondary)
                    }
                }

                LazyVGrid(columns: tileColumns, spacing: 10) {
                    ForEach(items) { layer in
                        SoundTile(
                            layer: layer,
                            onToggle: { player.setLayerEnabled(layer.kind, !layer.isEnabled) },
                            onVolumeChange: { player.setLayerVolume(layer.kind, $0) }
                        )
                    }
                }
            }
        }
    }

    // MARK: - Brainwave

    private var brainwaveCard: some View {
        let enabledBinding = Binding<Bool>(
            get: { player.brainwave.isEnabled },
            set: { newValue in
                player.updateBrainwave { config in
                    config.isEnabled = newValue
                }
            }
        )

        let bandAccent = Color(hex: player.brainwave.band.accentHex)

        return VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 10) {
                Button {
                    withAnimation(.easeInOut(duration: 0.25)) {
                        isBrainwaveExpanded.toggle()
                    }
                } label: {
                    HStack(spacing: 10) {
                        ZStack {
                            Circle()
                                .fill(bandAccent.opacity(0.24))
                                .frame(width: 40, height: 40)

                            Image(systemName: "waveform.path.ecg")
                                .font(.callout.weight(.semibold))
                                .foregroundStyle(bandAccent)
                        }

                        VStack(alignment: .leading, spacing: 2) {
                            Text("Tần số sóng não")
                                .font(.headline.weight(.bold))
                                .foregroundStyle(AuraTheme.textPrimary)

                            Text(
                                player.brainwave.isEnabled
                                    ? "\(player.brainwave.band.displayName) • \(AuraFormat.formatFrequency(player.currentEffectiveBeatHz)) • \(player.brainwave.mode.shortName)"
                                    : "Đang tắt"
                            )
                            .font(.caption)
                            .monospacedDigit()
                            .foregroundStyle(AuraTheme.textSecondary)
                        }

                        Image(systemName: isBrainwaveExpanded ? "chevron.up" : "chevron.down")
                            .font(.caption.weight(.bold))
                            .foregroundStyle(AuraTheme.textMuted)
                            .padding(.leading, 2)

                        Spacer(minLength: 0)
                    }
                    .frame(minHeight: 44)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Tần số sóng não")
                .accessibilityValue(isBrainwaveExpanded ? "Đang mở" : "Đang thu gọn")
                .accessibilityHint("Nhấn đúp để mở hoặc thu gọn")

                Toggle("Bật sóng não", isOn: enabledBinding)
                    .labelsHidden()
                    .tint(bandAccent)
                    .frame(minWidth: 52, minHeight: 44)
            }

            if isBrainwaveExpanded {
                VStack(alignment: .leading, spacing: 16) {
                    Divider()
                        .overlay(AuraTheme.cardBorder)

                    brainwaveBandChips
                    frequencyModePicker

                    if player.brainwave.mode == .binaural && !player.isHeadphonesConnected {
                        binauralHeadphoneWarning
                    }

                    beatFrequencySlider(accent: bandAccent)
                    brainwaveVolumeSlider(accent: bandAccent)

                    DisclosureGroup("Nâng cao") {
                        VStack(alignment: .leading, spacing: 16) {
                            carrierFrequencySlider(accent: bandAccent)

                            Divider()
                                .overlay(AuraTheme.cardBorder)

                            frequencyRampSection(accent: bandAccent)
                        }
                        .padding(.top, 12)
                    }
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(AuraTheme.textPrimary)
                    .tint(AuraTheme.accentSecondary)
                }
                .opacity(player.brainwave.isEnabled ? 1.0 : 0.45)
                .disabled(!player.brainwave.isEnabled)
            }
        }
        .glassCard(
            cornerRadius: 22,
            padding: 16,
            strokeColor: player.brainwave.isEnabled ? bandAccent.opacity(0.42) : AuraTheme.cardBorder
        )
    }

    private var brainwaveBandChips: some View {
        VStack(alignment: .leading, spacing: 10) {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(BrainwaveBand.allCases) { band in
                        let isSelected = player.brainwave.band == band
                        let chipColor = Color(hex: band.accentHex)

                        Button {
                            player.selectBrainwaveBand(band)
                        } label: {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(band.displayName)
                                    .font(.subheadline.weight(.bold))
                                    .foregroundStyle(Color.white)

                                Text(
                                    String(
                                        format: "%.1f–%.0f Hz",
                                        band.frequencyRange.lowerBound,
                                        band.frequencyRange.upperBound
                                    )
                                )
                                .font(.caption2)
                                .monospacedDigit()
                                .foregroundStyle(Color.white.opacity(0.82))
                            }
                            .padding(.horizontal, 12)
                            .padding(.vertical, 8)
                            .background(
                                RoundedRectangle(cornerRadius: 14, style: .continuous)
                                    .fill(isSelected ? chipColor.opacity(0.38) : Color.white.opacity(0.06))
                            )
                            .overlay(
                                RoundedRectangle(cornerRadius: 14, style: .continuous)
                                    .strokeBorder(
                                        isSelected ? chipColor : AuraTheme.cardBorder,
                                        lineWidth: isSelected ? 1.6 : 1
                                    )
                            )
                        }
                        .buttonStyle(.plain)
                        .frame(minHeight: 44)
                        .contentShape(Rectangle())
                        .accessibilityAddTraits(isSelected ? .isSelected : [])
                    }
                }
            }

            HStack(spacing: 6) {
                Circle()
                    .fill(Color(hex: player.brainwave.band.accentHex))
                    .frame(width: 7, height: 7)
                    .accessibilityHidden(true)

                Text("\(player.brainwave.band.displayName): \(player.brainwave.band.purposeLabel)")
                    .font(.caption)
                    .foregroundStyle(AuraTheme.textSecondary)
            }
        }
    }

    private var frequencyModePicker: some View {
        let modeBinding = Binding<FrequencyMode>(
            get: { player.brainwave.mode },
            set: { newMode in
                player.updateBrainwave { config in
                    config.mode = newMode
                }
            }
        )

        return VStack(alignment: .leading, spacing: 6) {
            Text("Chế độ phát sóng")
                .font(.caption.weight(.semibold))
                .foregroundStyle(AuraTheme.textSecondary)

            Picker("Chế độ phát sóng", selection: modeBinding) {
                ForEach(FrequencyMode.allCases) { mode in
                    Text(mode.shortName).tag(mode)
                }
            }
            .pickerStyle(.segmented)
        }
    }

    private var binauralHeadphoneWarning: some View {
        HStack(alignment: .top, spacing: 8) {
            Image(systemName: "headphones")
                .font(.caption.weight(.bold))
                .foregroundStyle(AuraTheme.warning)
                .padding(.top, 2)

            Text("Sóng Binaural cần đeo tai nghe để tạo chênh lệch hai tai. Khi dùng loa ngoài, hãy chọn Isochronic để đạt hiệu quả tốt hơn.")
                .font(.caption)
                .foregroundStyle(AuraTheme.textPrimary.opacity(0.92))
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(AuraTheme.warning.opacity(0.15))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .strokeBorder(AuraTheme.warning.opacity(0.4), lineWidth: 1)
        )
    }

    private func beatFrequencySlider(accent: Color) -> some View {
        let range = player.brainwave.band.frequencyRange
        let beatBinding = Binding<Double>(
            get: {
                min(max(player.brainwave.frequencyHz, range.lowerBound), range.upperBound)
            },
            set: { newValue in
                player.updateBrainwave { config in
                    config.frequencyHz = newValue
                }
            }
        )

        return VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text("Tần số nhịp (Beat)")
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(AuraTheme.textPrimary)

                Spacer()

                Text(AuraFormat.formatFrequency(player.brainwave.frequencyHz))
                    .font(.subheadline.weight(.semibold))
                    .monospacedDigit()
                    .foregroundStyle(accent)
            }

            Slider(value: beatBinding, in: range, step: 0.5)
                .tint(accent)
        }
    }

    private func carrierFrequencySlider(accent: Color) -> some View {
        let carrierBinding = Binding<Double>(
            get: { min(max(player.brainwave.carrierHz, 120.0), 320.0) },
            set: { newValue in
                player.updateBrainwave { config in
                    config.carrierHz = newValue
                }
            }
        )

        return VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text("Tần số nền (Carrier)")
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(AuraTheme.textPrimary)

                Spacer()

                Text("\(Int(player.brainwave.carrierHz.rounded())) Hz")
                    .font(.subheadline.weight(.semibold))
                    .monospacedDigit()
                    .foregroundStyle(AuraTheme.textSecondary)
            }

            Slider(value: carrierBinding, in: 120.0...320.0, step: 1.0)
                .tint(accent)
        }
    }

    private func brainwaveVolumeSlider(accent: Color) -> some View {
        let volumeBinding = Binding<Double>(
            get: { player.brainwave.volume },
            set: { newValue in
                player.updateBrainwave { config in
                    config.volume = newValue
                }
            }
        )

        return VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text("Âm lượng sóng não")
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(AuraTheme.textPrimary)

                Spacer()

                Text(AuraFormat.formatPercent(player.brainwave.volume))
                    .font(.subheadline.weight(.semibold))
                    .monospacedDigit()
                    .foregroundStyle(AuraTheme.textSecondary)
            }

            Slider(value: volumeBinding, in: 0.0...1.0)
                .tint(accent)
        }
    }

    private func frequencyRampSection(accent: Color) -> some View {
        let rampEnabledBinding = Binding<Bool>(
            get: { player.brainwave.rampEnabled },
            set: { newValue in
                player.updateBrainwave { config in
                    config.rampEnabled = newValue
                }
            }
        )

        let startHzBinding = Binding<Double>(
            get: { min(max(player.brainwave.rampStartHz, 0.5), 45.0) },
            set: { newValue in
                player.updateBrainwave { config in
                    config.rampStartHz = newValue
                }
            }
        )

        let targetHzBinding = Binding<Double>(
            get: { min(max(player.brainwave.rampTargetHz, 0.5), 45.0) },
            set: { newValue in
                player.updateBrainwave { config in
                    config.rampTargetHz = newValue
                }
            }
        )

        let durationBinding = Binding<Int>(
            get: { min(max(player.brainwave.rampDurationMinutes, 5), 60) },
            set: { newValue in
                player.updateBrainwave { config in
                    config.rampDurationMinutes = newValue
                }
            }
        )

        return VStack(alignment: .leading, spacing: 12) {
            Toggle(isOn: rampEnabledBinding) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Chuyển pha tự động")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(AuraTheme.textPrimary)

                    Text("Dịch chuyển mượt từ tần số khởi đầu đến mục tiêu")
                        .font(.caption)
                        .foregroundStyle(AuraTheme.textSecondary)
                }
            }
            .tint(accent)

            if player.brainwave.rampEnabled {
                HStack {
                    Image(systemName: "waveform.path")
                        .font(.caption)
                        .foregroundStyle(AuraTheme.accentSecondary)
                    Text("Tần số thực tế hiện tại:")
                        .font(.caption)
                        .foregroundStyle(AuraTheme.textSecondary)
                    Spacer()
                    Text(AuraFormat.formatFrequency(player.currentEffectiveBeatHz))
                        .font(.caption.weight(.bold))
                        .monospacedDigit()
                        .foregroundStyle(AuraTheme.accentSecondary)
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
                .background(
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .fill(AuraTheme.accentSecondary.opacity(0.12))
                )

                VStack(alignment: .leading, spacing: 4) {
                    HStack {
                        Text("Tần số bắt đầu")
                            .font(.caption.weight(.medium))
                            .foregroundStyle(AuraTheme.textSecondary)
                        Spacer()
                        Text(AuraFormat.formatFrequency(player.brainwave.rampStartHz))
                            .font(.caption.weight(.semibold))
                            .monospacedDigit()
                            .foregroundStyle(AuraTheme.textPrimary)
                    }
                    Slider(value: startHzBinding, in: 0.5...45.0, step: 0.5)
                        .tint(accent)
                }

                VStack(alignment: .leading, spacing: 4) {
                    HStack {
                        Text("Tần số mục tiêu")
                            .font(.caption.weight(.medium))
                            .foregroundStyle(AuraTheme.textSecondary)
                        Spacer()
                        Text(AuraFormat.formatFrequency(player.brainwave.rampTargetHz))
                            .font(.caption.weight(.semibold))
                            .monospacedDigit()
                            .foregroundStyle(AuraTheme.textPrimary)
                    }
                    Slider(value: targetHzBinding, in: 0.5...45.0, step: 0.5)
                        .tint(accent)
                }

                Stepper(value: durationBinding, in: 5...60, step: 5) {
                    HStack {
                        Text("Thời gian chuyển pha")
                            .font(.subheadline)
                            .foregroundStyle(AuraTheme.textPrimary)
                        Spacer()
                        Text("\(player.brainwave.rampDurationMinutes) phút")
                            .font(.subheadline.weight(.semibold))
                            .monospacedDigit()
                            .foregroundStyle(accent)
                    }
                }
            }
        }
    }
}

private struct SoundTile: View {
    let layer: SoundLayerState
    let onToggle: () -> Void
    let onVolumeChange: (Double) -> Void

    @ScaledMetric(relativeTo: .body) private var iconCircle: CGFloat = 44

    private var accent: Color { Color(hex: layer.kind.accentHex) }

    var body: some View {
        let volumeBinding = Binding<Double>(
            get: { layer.volume },
            set: { onVolumeChange($0) }
        )

        VStack(alignment: .leading, spacing: 6) {
            Button(action: onToggle) {
                VStack(alignment: .leading, spacing: 8) {
                    ZStack {
                        Circle()
                            .fill(layer.isEnabled ? accent.opacity(0.28) : Color.white.opacity(0.07))
                            .frame(width: iconCircle, height: iconCircle)
                            .overlay(
                                Circle().strokeBorder(
                                    layer.isEnabled ? accent.opacity(0.75) : AuraTheme.cardBorder,
                                    lineWidth: 1.2
                                )
                            )

                        Image(systemName: layer.kind.symbolName)
                            .font(.body.weight(.semibold))
                            .foregroundStyle(layer.isEnabled ? accent : AuraTheme.textMuted)
                    }

                    VStack(alignment: .leading, spacing: 2) {
                        Text(layer.kind.displayName)
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(layer.isEnabled ? AuraTheme.textPrimary : AuraTheme.textSecondary)
                            .lineLimit(2)
                            .multilineTextAlignment(.leading)

                        Text(layer.kind.subtitle)
                            .font(.caption2)
                            .foregroundStyle(AuraTheme.textMuted)
                            .lineLimit(1)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(layer.kind.displayName)
            .accessibilityValue(layer.isEnabled ? "Bật, \(AuraFormat.formatPercent(layer.volume))" : "Tắt")
            .accessibilityAddTraits(layer.isEnabled ? .isSelected : [])

            if layer.isEnabled {
                HStack(spacing: 6) {
                    Slider(value: volumeBinding, in: 0.0...1.0)
                        .tint(accent)
                        .frame(minHeight: 44)
                        .accessibilityLabel("Âm lượng \(layer.kind.displayName)")

                    Text(AuraFormat.formatPercent(layer.volume))
                        .font(.caption2.weight(.semibold))
                        .monospacedDigit()
                        .foregroundStyle(accent)
                        .frame(minWidth: 34, alignment: .trailing)
                        .accessibilityHidden(true)
                }
            }
        }
        .frame(maxWidth: .infinity, minHeight: 130, alignment: .topLeading)
        .glassCard(
            cornerRadius: 18,
            padding: 12,
            fillColor: layer.isEnabled ? AuraTheme.cardFillElevated : AuraTheme.cardFill,
            strokeColor: layer.isEnabled ? accent.opacity(0.45) : AuraTheme.cardBorder
        )
    }
}
