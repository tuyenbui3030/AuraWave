import SwiftUI

struct SaveMixSheet: View {
    @EnvironmentObject var player: AudioPlayerViewModel
    @Environment(\.dismiss) private var dismiss

    @ScaledMetric(relativeTo: .title2) private var previewIconSize: CGFloat = 56
    @ScaledMetric(relativeTo: .body) private var symbolCellHeight: CGFloat = 52

    @State private var mixName: String = ""
    @State private var selectedSymbol: String = SavedMix.availableSymbols.first ?? "waveform"

    private let symbolColumns: [GridItem] = [
        GridItem(.flexible(), spacing: 12),
        GridItem(.flexible(), spacing: 12),
        GridItem(.flexible(), spacing: 12),
        GridItem(.flexible(), spacing: 12)
    ]

    private var trimmedName: String {
        mixName.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private var enabledLayers: [SoundLayerState] {
        player.layers.filter(\.isEnabled)
    }

    var body: some View {
        NavigationStack {
            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 20) {
                    previewCard
                    nameInputCard
                    symbolPickerCard
                    activeSummaryCard
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 16)
            }
            .auraBackground(accentHexes: player.activeMode.gradientHexes)
            .navigationTitle("Lưu bản phối")
            .navigationBarTitleDisplayMode(.inline)
            .toolbarColorScheme(.dark, for: .navigationBar)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("Hủy") {
                        dismiss()
                    }
                    .frame(minWidth: 44, minHeight: 44)
                    .foregroundStyle(AuraTheme.textSecondary)
                }

                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Lưu") {
                        player.saveCurrentMix(name: trimmedName, symbolName: selectedSymbol)
                        dismiss()
                    }
                    .font(.headline.weight(.semibold))
                    .frame(minWidth: 44, minHeight: 44)
                    .foregroundStyle(trimmedName.isEmpty ? AuraTheme.textMuted : AuraTheme.accentSecondary)
                    .disabled(trimmedName.isEmpty)
                }
            }
        }
        .preferredColorScheme(.dark)
    }

    private var previewCard: some View {
        HStack(spacing: 14) {
            ZStack {
                Circle()
                    .fill(AuraTheme.accentGradient)
                    .frame(width: previewIconSize, height: previewIconSize)

                Image(systemName: selectedSymbol)
                    .font(.title2.weight(.semibold))
                    .foregroundStyle(Color.white)
            }

            VStack(alignment: .leading, spacing: 4) {
                Text(trimmedName.isEmpty ? "Bản phối mới của bạn" : trimmedName)
                    .font(.headline.weight(.bold))
                    .foregroundStyle(trimmedName.isEmpty ? AuraTheme.textSecondary : AuraTheme.textPrimary)
                    .lineLimit(1)

                Text(
                    player.brainwave.isEnabled
                        ? "\(player.brainwave.band.displayName) • \(AuraFormat.formatFrequency(player.brainwave.frequencyHz)) • \(enabledLayers.count) lớp âm"
                        : "Âm thanh tự nhiên • \(enabledLayers.count) lớp âm"
                )
                .font(.caption)
                .monospacedDigit()
                .foregroundStyle(AuraTheme.textSecondary)
            }

            Spacer()
        }
        .glassCard(cornerRadius: 20, padding: 16, fillColor: AuraTheme.cardFillElevated)
    }

    private var nameInputCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Tên bản phối")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(AuraTheme.textPrimary)

            TextField("VD: Mưa đêm đọc sách", text: $mixName)
                .textInputAutocapitalization(.sentences)
                .foregroundStyle(AuraTheme.textPrimary)
                .padding(.horizontal, 14)
                .padding(.vertical, 12)
                .frame(minHeight: 44)
                .background(
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .fill(Color.white.opacity(0.08))
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .strokeBorder(AuraTheme.cardBorderHighlight, lineWidth: 1)
                )
        }
        .glassCard(cornerRadius: 20, padding: 16)
    }

    private var symbolPickerCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Chọn biểu tượng")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(AuraTheme.textPrimary)

            LazyVGrid(columns: symbolColumns, spacing: 12) {
                ForEach(SavedMix.availableSymbols, id: \.self) { symbol in
                    let isSelected = selectedSymbol == symbol
                    Button {
                        selectedSymbol = symbol
                    } label: {
                        Image(systemName: symbol)
                            .font(.title3.weight(.semibold))
                            .foregroundStyle(Color.white)
                            .frame(maxWidth: .infinity, minHeight: max(symbolCellHeight, 44))
                            .background(
                                RoundedRectangle(cornerRadius: 14, style: .continuous)
                                    .fill(isSelected ? AuraTheme.accent.opacity(0.36) : Color.white.opacity(0.07))
                            )
                            .overlay(
                                RoundedRectangle(cornerRadius: 14, style: .continuous)
                                    .strokeBorder(
                                        isSelected ? AuraTheme.accentSecondary : AuraTheme.cardBorder,
                                        lineWidth: isSelected ? 1.8 : 1
                                    )
                            )
                    }
                    .buttonStyle(.plain)
                    .contentShape(Rectangle())
                    .accessibilityLabel("Biểu tượng \(symbol)")
                    .accessibilityAddTraits(isSelected ? .isSelected : [])
                }
            }
        }
        .glassCard(cornerRadius: 20, padding: 16)
    }

    private var activeSummaryCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Tóm tắt cấu hình hiện tại")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(AuraTheme.textPrimary)

            HStack {
                Text("Sóng não")
                    .font(.caption)
                    .foregroundStyle(AuraTheme.textSecondary)
                Spacer()
                if player.brainwave.isEnabled {
                    Text(
                        "\(player.brainwave.band.displayName) • \(AuraFormat.formatFrequency(player.brainwave.frequencyHz)) (\(player.brainwave.mode.shortName))"
                    )
                    .font(.caption.weight(.semibold))
                    .monospacedDigit()
                    .foregroundStyle(Color(hex: player.brainwave.band.accentHex))
                } else {
                    Text("Đang tắt")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(AuraTheme.textMuted)
                }
            }

            HStack {
                Text("Âm lượng tổng")
                    .font(.caption)
                    .foregroundStyle(AuraTheme.textSecondary)
                Spacer()
                Text(AuraFormat.formatPercent(player.masterVolume))
                    .font(.caption.weight(.semibold))
                    .monospacedDigit()
                    .foregroundStyle(AuraTheme.textPrimary)
            }

            Divider()
                .overlay(AuraTheme.cardBorder)

            if enabledLayers.isEmpty {
                Text("Chưa có lớp âm thanh thiên nhiên nào đang bật.")
                    .font(.caption)
                    .foregroundStyle(AuraTheme.textMuted)
            } else {
                VStack(alignment: .leading, spacing: 8) {
                    Text("Các lớp âm thanh đang bật (\(enabledLayers.count))")
                        .font(.caption)
                        .foregroundStyle(AuraTheme.textSecondary)

                    ForEach(enabledLayers) { layer in
                        HStack(spacing: 8) {
                            Image(systemName: layer.kind.symbolName)
                                .font(.caption)
                                .foregroundStyle(Color(hex: layer.kind.accentHex))
                                .frame(minWidth: 18)

                            Text(layer.kind.displayName)
                                .font(.caption.weight(.medium))
                                .foregroundStyle(AuraTheme.textPrimary)

                            Spacer()

                            Text(AuraFormat.formatPercent(layer.volume))
                                .font(.caption.weight(.semibold))
                                .monospacedDigit()
                                .foregroundStyle(AuraTheme.textSecondary)
                        }
                    }
                }
            }
        }
        .glassCard(cornerRadius: 20, padding: 16)
    }
}
