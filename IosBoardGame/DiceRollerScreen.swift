//
//  DiceRollerScreen.swift
//  IosBoardGame
//

import SwiftUI

// MARK: - Dice Roller Palette (Matches Figma Tokens)

private enum DicePalette {
    static let background    = Color(hex: 0xFAF6F0)
    static let card          = Color.white
    static let innerSurface  = Color(hex: 0xFDFBF8)
    static let border        = Color(hex: 0xEFECE6)
    static let primaryText   = Color(hex: 0x2C221E)
    static let secondaryText = Color(hex: 0x7A726D)
    static let mutedText     = Color(hex: 0xAAA29C)
    static let accent        = Color(hex: 0xC2593F)
    static let accentDark    = Color(hex: 0xA94832)
    static let dieTop        = Color(hex: 0xD36B50)
    static let dieBottom     = Color(hex: 0xA94832)
    static let badgeBg       = Color(hex: 0xF6E5DF)
    static let trayGlow      = Color(hex: 0xF1DFD5)
    static let footerBg      = Color(hex: 0xFFFDFA).opacity(0.92)
    static let footerBorder  = Color(hex: 0xEBE5DE).opacity(0.90)
    static let cardShadow    = Color(hex: 0x4E372B).opacity(0.06)
}

// MARK: - Dice Type

private enum DiceType: Int, CaseIterable, Identifiable {
    case d4 = 4, d6 = 6, d8 = 8, d10 = 10, d12 = 12, d20 = 20, d100 = 100

    var id: Int { rawValue }
    var label: String { "D\(rawValue)" }

    static let topRow: [DiceType] = [.d4, .d6, .d8, .d10]
    static let bottomRow: [DiceType] = [.d12, .d20, .d100]
}

// MARK: - Dice Roller Screen

struct DiceRollerScreen: View {
    @Environment(\.dismiss) private var dismiss

    @State private var selectedType: DiceType = .d6
    @State private var diceCount: Int = 2
    @State private var results: [Int] = [2, 3]
    @State private var isRolling: Bool = false
    @State private var wobbleAngle: Double = 0

    private var totalSum: Int {
        results.reduce(0, +)
    }

    private var formulaText: String {
        results.map(String.init).joined(separator: " + ")
    }

    private var sliderBinding: Binding<Double> {
        Binding(
            get: { Double(diceCount) },
            set: { newValue in
                let count = Int(newValue.rounded())
                guard count != diceCount else { return }
                diceCount = count
                syncResultsToCount(count)
            }
        )
    }

    var body: some View {
        ZStack {
            // Subtle warm radial glow behind content
            DicePalette.background
                .overlay(
                    RadialGradient(
                        colors: [Color.white.opacity(0.7), Color.white.opacity(0)],
                        center: .center,
                        startRadius: 10,
                        endRadius: 280
                    )
                )
                .ignoresSafeArea()

            VStack(spacing: 0) {
                headerView

                ScrollView(.vertical, showsIndicators: false) {
                    VStack(spacing: 14) {
                        controlsCard
                        diceTray
                        rollButton
                    }
                    .padding(.horizontal, 16)
                    .padding(.top, 12)
                    .padding(.bottom, 24)
                }
            }
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            resultsFooter
        }
    }

    // MARK: - Header

    private var headerView: some View {
        VStack(spacing: 4) {
            HStack {
                Button {
                    dismiss()
                } label: {
                    Image(systemName: "xmark")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(DicePalette.primaryText)
                        .frame(width: 36, height: 36)
                        .background(Color.white.opacity(0.85))
                        .clipShape(Circle())
                        .overlay(Circle().stroke(DicePalette.border, lineWidth: 1))
                        .shadow(color: Color(hex: 0x3D2B22).opacity(0.06), radius: 5, y: 3)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Close dice roller")

                Spacer()
            }
            .padding(.horizontal, 18)

            Text("Dice Roller")
                .font(.system(size: 30, weight: .bold))
                .tracking(-0.45)
                .foregroundStyle(DicePalette.primaryText)
                .accessibilityAddTraits(.isHeader)

            Text("Choose your dice and let them fly")
                .font(.system(size: 12, weight: .regular))
                .foregroundStyle(DicePalette.secondaryText)
        }
        .padding(.top, 8)
        .padding(.bottom, 6)
    }

    // MARK: - Controls Card (Dice Type + Amount)

    private var controlsCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            // Dice Type Header
            HStack {
                Text("Dice type")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(DicePalette.primaryText)

                Spacer()

                Text(selectedType.label)
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(DicePalette.secondaryText)
            }

            // Dice Type Buttons (4 on top row, D12 / D20 / wide D100 on bottom row)
            VStack(spacing: 8) {
                HStack(spacing: 8) {
                    ForEach(DiceType.topRow) { type in
                        DiceTypeChip(type: type, isSelected: selectedType == type) {
                            selectType(type)
                        }
                    }
                }

                GeometryReader { geo in
                    let spacing: CGFloat = 8
                    let unitWidth = (geo.size.width - spacing * 3) / 4

                    HStack(spacing: spacing) {
                        DiceTypeChip(type: .d12, isSelected: selectedType == .d12) {
                            selectType(.d12)
                        }
                        .frame(width: unitWidth)

                        DiceTypeChip(type: .d20, isSelected: selectedType == .d20) {
                            selectType(.d20)
                        }
                        .frame(width: unitWidth)

                        DiceTypeChip(type: .d100, isSelected: selectedType == .d100) {
                            selectType(.d100)
                        }
                        .frame(maxWidth: .infinity)
                    }
                }
                .frame(height: 37)
            }

            // Amount Header + Badge
            HStack(alignment: .center) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Amount")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(DicePalette.primaryText)

                    Text("Up to 10 dice")
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(DicePalette.secondaryText)
                }

                Spacer()

                Text("\(diceCount)")
                    .font(.system(size: 15, weight: .bold))
                    .foregroundStyle(DicePalette.accentDark)
                    .frame(minWidth: 34, minHeight: 30)
                    .padding(.horizontal, 4)
                    .background(DicePalette.badgeBg)
                    .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
            }
            .padding(.top, 4)

            // Slider (1...10)
            VStack(spacing: 2) {
                Slider(value: sliderBinding, in: 1...10, step: 1)
                    .tint(DicePalette.accent)

                HStack {
                    Text("1")
                    Spacer()
                    Text("10")
                }
                .font(.system(size: 10, weight: .medium))
                .foregroundStyle(DicePalette.mutedText)
            }
        }
        .padding(16)
        .background(DicePalette.card)
        .clipShape(RoundedRectangle(cornerRadius: 19, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 19, style: .continuous)
                .stroke(DicePalette.border, lineWidth: 1)
        )
        .shadow(color: DicePalette.cardShadow, radius: 11, y: 7)
    }

    // MARK: - Dice Stage / Tray

    private var diceTray: some View {
        let rows = balancedRows(for: results)
        let dieSize: CGFloat = results.count <= 4 ? 58 : 52
        let spacing: CGFloat = results.count <= 4 ? 14 : 10

        return ZStack {
            // Soft warm glow behind the dice
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .fill(Color.white.opacity(0.6))
                .overlay(
                    RadialGradient(
                        colors: [DicePalette.trayGlow.opacity(0.85), DicePalette.trayGlow.opacity(0)],
                        center: .center,
                        startRadius: 10,
                        endRadius: 150
                    )
                    .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 22, style: .continuous)
                        .stroke(DicePalette.border, lineWidth: 1)
                )

            VStack(spacing: spacing) {
                ForEach(Array(rows.enumerated()), id: \.offset) { rowIndex, rowValues in
                    HStack(spacing: spacing) {
                        ForEach(Array(rowValues.enumerated()), id: \.offset) { colIndex, value in
                            let tilt = ((rowIndex + colIndex).isMultiple(of: 2) ? 1.0 : -1.0) * wobbleAngle
                            DieTile(value: value, size: dieSize, isRolling: isRolling, angle: tilt)
                        }
                    }
                }
            }
            .padding(20)
        }
        .frame(minHeight: 230)
        .contentShape(Rectangle())
        .onTapGesture {
            rollDice()
        }
    }

    // MARK: - Roll CTA Button

    private var rollButton: some View {
        Button {
            rollDice()
        } label: {
            HStack(spacing: 9) {
                Image(systemName: "die.face.5")
                    .font(.system(size: 20, weight: .regular))

                Text(isRolling ? "Rolling..." : "Roll \(diceCount)\(selectedType.label)")
                    .font(.system(size: 16, weight: .bold))
            }
            .foregroundStyle(.white)
            .frame(width: 232, height: 60)
            .background(DicePalette.accent)
            .clipShape(RoundedRectangle(cornerRadius: 26, style: .continuous))
            .shadow(color: DicePalette.accent.opacity(0.28), radius: 10, y: 7)
            .scaleEffect(isRolling ? 0.96 : 1.0)
        }
        .buttonStyle(.plain)
        .disabled(isRolling)
        .padding(.top, 8)
    }

    // MARK: - Footer Results Bar

    private var resultsFooter: some View {
        HStack(alignment: .center, spacing: 12) {
            VStack(alignment: .leading, spacing: 4) {
                Text("RESULTS")
                    .font(.system(size: 10, weight: .bold))
                    .tracking(0.8)
                    .foregroundStyle(DicePalette.secondaryText)

                Text(formulaText)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(DicePalette.primaryText)
                    .lineLimit(2)
            }

            Spacer(minLength: 8)

            VStack(alignment: .trailing, spacing: 2) {
                Text("TOTAL")
                    .font(.system(size: 10, weight: .bold))
                    .tracking(0.8)
                    .foregroundStyle(DicePalette.secondaryText)

                Text("\(totalSum)")
                    .font(.system(size: 24, weight: .bold))
                    .foregroundStyle(DicePalette.accent)
                    .contentTransition(.numericText())
            }
        }
        .padding(.horizontal, 24)
        .padding(.top, 14)
        .padding(.bottom, 12)
        .background(
            DicePalette.footerBg
                .overlay(alignment: .top) {
                    Rectangle()
                        .fill(DicePalette.footerBorder)
                        .frame(height: 1)
                }
                .shadow(color: Color(hex: 0x3D2B22).opacity(0.05), radius: 12, y: -6)
                .ignoresSafeArea(edges: .bottom)
        )
    }

    // MARK: - Logic & Simple Roll Animation

    private func selectType(_ type: DiceType) {
        guard type != selectedType else { return }
        selectedType = type
        // Re-roll immediately so displayed values always match the selected die range
        withAnimation(.spring(response: 0.28, dampingFraction: 0.7)) {
            results = (0..<diceCount).map { _ in Int.random(in: 1...type.rawValue) }
        }
    }

    private func syncResultsToCount(_ count: Int) {
        withAnimation(.spring(response: 0.25, dampingFraction: 0.75)) {
            if results.count < count {
                let extra = (0..<(count - results.count)).map { _ in Int.random(in: 1...selectedType.rawValue) }
                results.append(contentsOf: extra)
            } else if results.count > count {
                results = Array(results.prefix(count))
            }
        }
    }

    private func rollDice() {
        guard !isRolling else { return }
        isRolling = true

        Task {
            // 6 quick shuffle ticks for a snappy student-friendly roll feel
            for step in 0..<6 {
                await MainActor.run {
                    withAnimation(.easeInOut(duration: 0.06)) {
                        wobbleAngle = step.isMultiple(of: 2) ? 10 : -10
                        results = (0..<diceCount).map { _ in Int.random(in: 1...selectedType.rawValue) }
                    }
                }
                try? await Task.sleep(nanoseconds: 55_000_000)
            }

            // Land cleanly on final values
            await MainActor.run {
                withAnimation(.spring(response: 0.3, dampingFraction: 0.6)) {
                    wobbleAngle = 0
                    results = (0..<diceCount).map { _ in Int.random(in: 1...selectedType.rawValue) }
                    isRolling = false
                }
            }
        }
    }

    private func balancedRows(for values: [Int]) -> [[Int]] {
        guard values.count > 4 else { return [values] }
        let split = (values.count + 1) / 2
        return [Array(values.prefix(split)), Array(values.dropFirst(split))]
    }
}

// MARK: - Subcomponents

private struct DiceTypeChip: View {
    let type: DiceType
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(type.label)
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(isSelected ? .white : DicePalette.secondaryText)
                .frame(maxWidth: .infinity)
                .frame(height: 37)
                .background(isSelected ? DicePalette.accent : DicePalette.innerSurface)
                .clipShape(RoundedRectangle(cornerRadius: 11, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 11, style: .continuous)
                        .stroke(isSelected ? DicePalette.accent : DicePalette.border, lineWidth: 1)
                )
                .shadow(
                    color: isSelected ? DicePalette.accent.opacity(0.22) : .clear,
                    radius: 6,
                    y: 4
                )
        }
        .buttonStyle(.plain)
    }
}

private struct DieTile: View {
    let value: Int
    let size: CGFloat
    let isRolling: Bool
    let angle: Double

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: [DicePalette.dieTop, DicePalette.dieBottom],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
                .frame(width: size, height: size)
                .shadow(color: Color(hex: 0x591F13).opacity(0.2), radius: 7, y: 6)

            Text("\(value)")
                .font(.system(size: value >= 100 ? 17 : 20, weight: .bold))
                .foregroundStyle(.white)
                .minimumScaleFactor(0.75)
                .lineLimit(1)
        }
        .rotationEffect(.degrees(angle))
        .scaleEffect(isRolling ? 0.92 : 1.0)
    }
}

#Preview {
    DiceRollerScreen()
}