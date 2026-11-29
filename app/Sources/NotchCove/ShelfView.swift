import AppKit
import SwiftUI

// MARK: - Notch shape

/// Black notch silhouette: flush with the top edge, with small outward "ears"
/// at the top corners and rounded bottom corners, like the hardware notch.
struct NotchShape: Shape {
    var topRadius: CGFloat
    var bottomRadius: CGFloat

    var animatableData: AnimatablePair<CGFloat, CGFloat> {
        get { AnimatablePair(topRadius, bottomRadius) }
        set { topRadius = newValue.first; bottomRadius = newValue.second }
    }

    func path(in rect: CGRect) -> Path {
        let t = topRadius, b = min(bottomRadius, rect.height / 2)
        var p = Path()
        p.move(to: CGPoint(x: rect.minX, y: rect.minY))
        p.addQuadCurve(to: CGPoint(x: rect.minX + t, y: rect.minY + t), control: CGPoint(x: rect.minX + t, y: rect.minY))
        p.addLine(to: CGPoint(x: rect.minX + t, y: rect.maxY - b))
        p.addQuadCurve(to: CGPoint(x: rect.minX + t + b, y: rect.maxY), control: CGPoint(x: rect.minX + t, y: rect.maxY))
        p.addLine(to: CGPoint(x: rect.maxX - t - b, y: rect.maxY))
        p.addQuadCurve(to: CGPoint(x: rect.maxX - t, y: rect.maxY - b), control: CGPoint(x: rect.maxX - t, y: rect.maxY))
        p.addLine(to: CGPoint(x: rect.maxX - t, y: rect.minY + t))
        p.addQuadCurve(to: CGPoint(x: rect.maxX, y: rect.minY), control: CGPoint(x: rect.maxX - t, y: rect.minY))
        p.closeSubpath()
        return p
    }
}

// MARK: - Root

struct NotchRootView: View {
    @ObservedObject private var manager = NotchWindowManager.shared

    private var metrics: NotchMetrics { manager.metrics }
    private var expanded: Bool { manager.isExpanded }
    /// Closed virtual notch tucked away: a small tab while items wait, else nothing.
    private var tucked: Bool { !expanded && manager.tucksVirtualNotch }
    private var earRadius: CGFloat { expanded ? 14 : tucked ? 0 : 6 }
    private var shape: NotchShape { NotchShape(topRadius: earRadius, bottomRadius: expanded ? 24 : tucked ? 2.5 : 10) }

    private var size: CGSize {
        if expanded { return CGSize(width: metrics.shelfWidth, height: metrics.shelfHeight) }
        if tucked { return CGSize(width: 44, height: 0) }
        return CGSize(width: metrics.collapsedWidth(itemCount: manager.collapsedCount), height: metrics.notchHeight)
    }

    var body: some View {
        ZStack(alignment: .top) {
            ZStack(alignment: .top) {
                if expanded {
                    ShelfContent()
                        .transition(.opacity.combined(with: .scale(scale: 0.96, anchor: .top)))
                } else if !tucked {
                    CollapsedContent(count: manager.collapsedCount, splitAroundNotch: metrics.hasPhysicalNotch, theme: manager.theme)
                        .transition(.opacity)
                }
            }
            .padding(.horizontal, earRadius)
            .frame(width: size.width, height: size.height, alignment: .top)
            .clipShape(shape)
            // The shadow sits on a plain background shape, not on the content,
            // so scrolling doesn't force it to be recomputed every frame.
            .background(
                shape
                    .fill(Color.black)
                    .shadow(color: .black.opacity(expanded ? 0.45 : 0), radius: 14, y: 6)
            )

            // Its own layer, so the shelf never takes the accent colour: it
            // fades in once the shelf has shrunk away and leaves as it opens.
            if tucked && manager.collapsedCount > 0 {
                UnevenRoundedRectangle(bottomLeadingRadius: 2.5, bottomTrailingRadius: 2.5)
                    .fill(manager.theme.accent)
                    .frame(width: 44, height: 5)
                    .transition(.asymmetric(
                        insertion: .opacity.animation(.easeOut(duration: 0.2).delay(0.3)),
                        removal: .identity
                    ))
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .environment(\.colorScheme, .dark)
    }
}

// MARK: - Collapsed

private struct CollapsedContent: View {
    let count: Int
    /// Physical notch: icon left of the camera, count right of it. Virtual: centred together.
    let splitAroundNotch: Bool
    let theme: ShelfTheme

    var body: some View {
        if count > 0 {
            HStack(spacing: 6) {
                if !splitAroundNotch { Spacer(minLength: 0) }
                BrandMark(size: 14)
                    .foregroundStyle(.white.opacity(0.9))
                Spacer(minLength: 0).frame(maxWidth: splitAroundNotch ? .infinity : 0)
                Text("\(count)")
                    .font(.system(size: 10, weight: .bold, design: .rounded))
                    .monospacedDigit()
                    .foregroundStyle(theme.onAccent)
                    .contentTransition(.numericText())
                    .padding(.horizontal, 4.5)
                    .frame(minWidth: 16, minHeight: 16)
                    .background(Capsule().fill(theme.accent))
                if !splitAroundNotch { Spacer(minLength: 0) }
            }
            .padding(.horizontal, 8)
            .frame(maxHeight: .infinity)
        }
    }
}

// MARK: - Expanded shelf

private struct ShelfContent: View {
    @ObservedObject private var manager = NotchWindowManager.shared
    @ObservedObject private var engine = CoveEngine.shared

    var body: some View {
        let cards = manager.displayedCards
        let pinned = manager.pinnedTargets

        VStack(spacing: 0) {
            ShelfHeader(cards: cards)
                .frame(height: manager.metrics.headerHeight)

            ZStack {
                HStack(spacing: 8) {
                    if cards.isEmpty {
                        EmptyShelf()
                            .frame(maxWidth: .infinity, maxHeight: .infinity)
                    } else {
                        ScrollViewReader { proxy in
                            ScrollView(.horizontal, showsIndicators: false) {
                                LazyHStack(spacing: 8) {
                                    ForEach(cards) { card in
                                        CardView(
                                            card: card,
                                            scale: manager.metrics.scale,
                                            isSelected: manager.selection.contains(card.id),
                                            theme: manager.theme,
                                            hover: manager.hoverState(for: card.id),
                                            poof: manager.poofs[card.id]
                                        )
                                        .id(card.id)
                                        .transition(.asymmetric(
                                            insertion: .scale(scale: 0.6).combined(with: .opacity),
                                            removal: .opacity
                                        ))
                                    }
                                }
                                .padding(.horizontal, 10)
                                .padding(.top, 6)
                                .animation(NotchWindowManager.openAnimation, value: engine.revision)
                            }
                            .onChange(of: manager.dropPulse) {
                                if let first = cards.first { withAnimation { proxy.scrollTo(first.id, anchor: .leading) } }
                            }
                        }
                    }

                    if !pinned.isEmpty {
                        Rectangle()
                            .fill(.white.opacity(0.08))
                            .frame(width: 1, height: manager.metrics.cardHeight * 0.6)
                            .padding(.top, 6)
                        HStack(spacing: 8) {
                            ForEach(pinned, id: \.self) { target in
                                PinnedTargetCard(target: target, theme: manager.theme)
                            }
                        }
                        .frame(height: manager.metrics.cardHeight)
                        .padding(.trailing, 10)
                        .padding(.top, 6)
                    }
                }
                .opacity(manager.isReceivingDrag ? 0.15 : 1)
                .blur(radius: manager.isReceivingDrag ? 3 : 0)

                if manager.isReceivingDrag {
                    HStack(spacing: 8) {
                        DropZone(targeted: manager.activeDropTarget == .stash, theme: manager.theme)

                        ForEach(pinned, id: \.self) { target in
                            PinnedDropZone(target: target, targeted: manager.activeDropTarget == target, theme: manager.theme)
                                .frame(width: manager.metrics.pinnedDropZoneWidth)
                        }
                    }
                    .padding(.horizontal, 10)
                    .transition(.opacity.combined(with: .scale(scale: 0.97)))
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .padding(.bottom, 12)
        }
    }
}

/// Cloud of puffs that bursts over a card for the ~0.4 s it takes to be removed.
private struct PoofCloud: View {
    let burst: Bool
    private static let puffs = 7

    var body: some View {
        ZStack {
            puff(size: burst ? 30 : 16, opacity: 0.9)
            ForEach(0..<Self.puffs, id: \.self) { index in
                let angle = Double(index) / Double(Self.puffs) * 2 * .pi + 0.35
                let distance: CGFloat = burst ? 24 : 6
                puff(size: burst ? 22 : 14, opacity: 0.85)
                    .offset(x: cos(angle) * distance, y: sin(angle) * distance * 0.8)
            }
        }
        .opacity(burst ? 0 : 1)
        .allowsHitTesting(false)
    }

    private func puff(size: CGFloat, opacity: Double) -> some View {
        Circle()
            .fill(RadialGradient(
                colors: [.white.opacity(opacity), .white.opacity(opacity * 0.5), .white.opacity(0)],
                center: .center, startRadius: 0, endRadius: size / 2
            ))
            .frame(width: size, height: size)
    }
}

private struct ShelfHeader: View {
    @ObservedObject private var manager = NotchWindowManager.shared
    @ObservedObject private var engine = CoveEngine.shared
    let cards: [ShelfStack]

    var body: some View {
        let theme = manager.theme
        HStack(spacing: 10) {
            if manager.openStackId != nil {
                Button { manager.closeStack() } label: {
                    Label("\(cards.count) Items", systemImage: "chevron.left")
                        .font(.system(size: 12, weight: .semibold))
                }
                .buttonStyle(HeaderButtonStyle())
                .accessibilityLabel("Back to shelf (Esc)")
            } else {
                BrandMark(size: 16)
                    .foregroundStyle(theme.accent)
                    // Pop when something lands (SF Symbol bounce doesn't apply to a custom mark).
                    .id(manager.dropPulse)
                    .transition(.scale(scale: 0.6).combined(with: .opacity))
                Text(theme.headerTitle)
                    .font(theme.headerTitleFont)
                    .tracking(theme.headerTitleTracking)
                    .foregroundStyle(theme.textPrimary)
                if !engine.items.isEmpty {
                    Text("\(engine.items.count)")
                        .font(.system(size: 12, weight: theme.headerCountColor == theme.accent ? .bold : .medium, design: .rounded))
                        .foregroundStyle(theme.headerCountColor)
                        .contentTransition(.numericText())
                }
            }

            // Keep the centre clear: that's where the camera housing is.
            Spacer(minLength: manager.metrics.hasPhysicalNotch ? manager.metrics.notchWidth + 16 : 16)

            if !cards.isEmpty {
                Button {
                    ItemActions.airDrop(manager.actionItems)
                } label: {
                    AirDropMark()
                        .stroke(style: StrokeStyle(lineWidth: 1.4, lineCap: .round))
                        .frame(width: 14, height: 14)
                }
                .buttonStyle(HeaderButtonStyle())
                .accessibilityLabel("AirDrop (⇧⌘R)")

                DragAllHandle()
                    .frame(width: 22, height: 22)
                    .overlay(
                        Image(systemName: "square.stack.3d.up.fill")
                            .font(.system(size: 12))
                            .foregroundStyle(.white.opacity(0.75))
                            .allowsHitTesting(false)
                    )
                    .accessibilityLabel("Drag everything out at once")

                Button {
                    manager.poofThenRemove(engine.items, clearAll: true)
                } label: {
                    Image(systemName: "trash")
                }
                .buttonStyle(HeaderButtonStyle())
                .accessibilityLabel("Clear shelf")
            }

            SettingsButton()
                .frame(width: 22, height: 22)
                .overlay(
                    Image(systemName: "gearshape")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(.white.opacity(0.75))
                        .allowsHitTesting(false)
                )
                .accessibilityLabel("Settings")
        }
        .foregroundStyle(.white)
        .padding(.horizontal, 12)
        .padding(.top, 2)
    }
}

private struct BrandMark: View {
    let size: CGFloat

    var body: some View {
        Image(nsImage: Brand.glyph)
            .renderingMode(.template)
            .resizable()
            .frame(width: size, height: size)
    }
}

private struct HeaderButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 12, weight: .medium))
            .foregroundStyle(.white.opacity(configuration.isPressed ? 0.5 : 0.75))
            .frame(minWidth: 22, minHeight: 22)
            .contentShape(Rectangle())
    }
}

private struct EmptyShelf: View {
    var body: some View {
        VStack(spacing: 6) {
            Image(systemName: "tray.and.arrow.down")
                .font(.system(size: 26, weight: .light))
                .foregroundStyle(.white.opacity(0.45))
            Text("Drag files, images, links or text here")
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(.white.opacity(0.7))
            Text("Drag them out again whenever you need them")
                .font(.system(size: 10))
                .foregroundStyle(.white.opacity(0.4))
        }
    }
}

private struct DropZone: View {
    let targeted: Bool
    let theme: ShelfTheme

    var body: some View {
        RoundedRectangle(cornerRadius: 16, style: .continuous)
            .fill(theme.dropFill)
            .opacity(targeted ? 1 : 0.6)
            .overlay(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .strokeBorder(
                        targeted ? theme.dropStroke : Color.white.opacity(0.3),
                        style: StrokeStyle(lineWidth: theme.dropLineWidth, dash: theme.dropDashed ? [7, 5] : [])
                    )
            )
            .overlay(
                VStack(spacing: 6) {
                    Image(systemName: targeted ? "tray.and.arrow.down.fill" : "tray.and.arrow.down")
                        .font(.system(size: 26, weight: .medium))
                        .foregroundStyle(targeted ? theme.accent : theme.textSecondary)
                        .scaleEffect(targeted ? 1.15 : 1)
                    Text(targeted ? "Release to stash" : "Drop here to stash")
                        .font(.system(size: 12, weight: .semibold))
                }
                .foregroundStyle(targeted ? theme.textPrimary : theme.textSecondary)
            )
            .scaleEffect(targeted ? 1.0 : 0.98)
            .animation(.spring(response: 0.25, dampingFraction: 0.7), value: targeted)
    }
}

// MARK: - AirDrop drop zone & card

/// Monochrome AirDrop mark: concentric arcs open at the bottom, with a wedge rising to the centre.
/// Drawn rather than taken from NSSharingService, whose icon is a full-colour app tile.
struct AirDropMark: Shape {
    func path(in rect: CGRect) -> Path {
        let side = min(rect.width, rect.height)
        let center = CGPoint(x: rect.midX, y: rect.minY + side * 0.5)
        var path = Path()
        for radius in [side * 0.2, side * 0.45] {
            let start = Angle.degrees(120)
            path.move(to: CGPoint(x: center.x + radius * cos(start.radians), y: center.y + radius * sin(start.radians)))
            path.addArc(center: center, radius: radius, startAngle: start, endAngle: .degrees(420), clockwise: false)
        }
        path.move(to: CGPoint(x: center.x, y: center.y + side * 0.08))
        path.addLine(to: CGPoint(x: center.x + side * 0.16, y: rect.minY + side * 0.97))
        path.addLine(to: CGPoint(x: center.x - side * 0.16, y: rect.minY + side * 0.97))
        path.closeSubpath()
        return path
    }
}

/// Icon of a pinned target: the AirDrop mark, or a terminal for the agent.
private struct PinnedTargetIcon: View {
    let target: DropTarget
    let size: CGFloat

    var body: some View {
        if target == .airDrop {
            AirDropMark()
                .stroke(style: StrokeStyle(lineWidth: size / 12, lineCap: .round))
                .frame(width: size, height: size)
        } else {
            Image(systemName: "terminal")
                .font(.system(size: size * 0.8, weight: .medium))
                .frame(width: size, height: size)
        }
    }
}

private extension DropTarget {
    @MainActor var pinnedTitle: String {
        self == .agent ? NotchWindowManager.shared.agent.shortTitle : "AirDrop"
    }

    var releaseTitle: String {
        guard self == .agent else { return "Release to send" }
        return AgentHandoffMode.current == .pasteIntoTerminal ? "Release to paste" : "Release to open"
    }
}

/// Drop zone of a pinned target, shown beside Stash while dragging.
private struct PinnedDropZone: View {
    let target: DropTarget
    let targeted: Bool
    let theme: ShelfTheme

    var body: some View {
        RoundedRectangle(cornerRadius: 16, style: .continuous)
            .fill(theme.dropFill)
            .opacity(targeted ? 1 : 0.6)
            .overlay(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .strokeBorder(
                        targeted ? theme.dropStroke : Color.white.opacity(0.3),
                        style: StrokeStyle(lineWidth: theme.dropLineWidth, dash: theme.dropDashed ? [7, 5] : [])
                    )
            )
            .overlay(
                VStack(spacing: 8) {
                    PinnedTargetIcon(target: target, size: 24)
                        .foregroundStyle(targeted ? theme.accent : theme.textSecondary)
                        .scaleEffect(targeted ? 1.15 : 1)
                    Text(targeted ? target.releaseTitle : target.pinnedTitle)
                        .font(.system(size: 12, weight: .semibold))
                }
                .foregroundStyle(targeted ? theme.textPrimary : theme.textSecondary)
            )
            .scaleEffect(targeted ? 1.0 : 0.98)
            .animation(.spring(response: 0.25, dampingFraction: 0.7), value: targeted)
    }
}

/// Pinned at the trailing edge: drop files on it to send them (AirDrop) or
/// open them in the coding agent, or click to do that with the selection.
private struct PinnedTargetCard: View {
    @ObservedObject private var manager = NotchWindowManager.shared
    let target: DropTarget
    let theme: ShelfTheme

    var body: some View {
        let isTargeted = manager.activeDropTarget == target
        let isHovered = manager.hoveredPinnedTarget == target
        VStack(spacing: 7) {
            PinnedTargetIcon(target: target, size: 22)
                .foregroundStyle(isTargeted || isHovered ? theme.accent : theme.textSecondary)
                .scaleEffect(isTargeted ? 1.15 : 1)
            Text(target.pinnedTitle)
                .font(.system(size: 10.5, weight: .medium))
                .foregroundStyle(isTargeted || isHovered ? theme.textPrimary : theme.textSecondary)
                .lineLimit(1)
        }
        .frame(width: manager.metrics.pinnedTargetWidth)
        .frame(maxHeight: .infinity)
        .background(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(isTargeted ? theme.selectionFill : isHovered ? theme.cardHoverFill : .clear)
        )
        .animation(.easeOut(duration: 0.12), value: isHovered)
        .animation(.spring(response: 0.25, dampingFraction: 0.7), value: isTargeted)
        .overlay(PinnedTargetInteractionView(target: target))
        .accessibilityLabel(target == .agent
            ? "\(manager.agent.title). Drop files to hand them to the agent, or click to hand over the selection."
            : "AirDrop. Drop files to send, or click to send the selection.")
    }
}

// MARK: - Cards

private struct CardView: View {
    let card: ShelfStack
    let scale: CGFloat
    let isSelected: Bool
    let theme: ShelfTheme
    @ObservedObject var hover: NotchWindowManager.HoverState
    /// Set while the card is being removed: false, then true once the poof bursts.
    var poof: Bool? = nil

    private var isHovered: Bool { hover.isHovered && poof == nil }

    var body: some View {
        VStack(spacing: 4) {
            CardThumbnail(card: card, scale: scale, theme: theme)
                .frame(width: 58 * scale, height: 54 * scale)

            Text(card.title)
                .font(.system(size: 10.5, weight: isSelected ? .semibold : .medium))
                .foregroundStyle(isSelected ? theme.selectedTitle : theme.textPrimary)
                .lineLimit(1)
                .truncationMode(.middle)
                .frame(width: 80 * scale)

            Text(card.subtitle)
                .font(.system(size: 9))
                .foregroundStyle(isSelected ? theme.selectedSubtitle : theme.textSecondary)
                .lineLimit(1)
        }
        .padding(.horizontal, 4)
        .padding(.vertical, 6)
        .background(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(isSelected ? theme.selectionFill : isHovered ? theme.cardHoverFill : theme.cardFill)
                .overlay {
                    if isSelected, let ring = theme.selectionRing {
                        RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(ring, lineWidth: 1.5)
                    }
                }
        )
        .overlay(CardInteractionView(card: card))
        .overlay(alignment: .topTrailing) {
            if isHovered {
                // Visual only: the card's AppKit layer handles clicks on this corner.
                Image(systemName: "xmark.circle.fill")
                    .font(.system(size: 13))
                    .symbolRenderingMode(.palette)
                    .foregroundStyle(.white, theme.removeButtonFill)
                    .allowsHitTesting(false)
                    .offset(x: -1, y: 1)
                    .accessibilityLabel("Remove from Cove")
                    .transition(.opacity)
            }
        }
        .animation(.easeOut(duration: 0.12), value: isHovered)
        .scaleEffect(poof == true ? 0.55 : 1)
        .opacity(poof == true ? 0 : 1)
        .overlay {
            if let poof { PoofCloud(burst: poof) }
        }
        .allowsHitTesting(poof == nil)
    }
}

private struct CardThumbnail: View {
    let card: ShelfStack
    let scale: CGFloat
    let theme: ShelfTheme

    var body: some View {
        if card.isStack {
            ZStack {
                ForEach(Array(card.items.prefix(3).enumerated().reversed()), id: \.element.id) { index, item in
                    ThumbnailView(url: item.url, size: (42 * scale).rounded())
                        .rotationEffect(.degrees(Double(index) * 8 - 8))
                        .offset(x: CGFloat(index) * 5 - 5, y: CGFloat(index) * -2)
                }
            }
            .overlay(alignment: .bottomTrailing) {
                Text("\(card.items.count)")
                    .font(.system(size: 9, weight: .bold, design: .rounded))
                    .foregroundStyle(theme.onAccent)
                    .padding(.horizontal, 5)
                    .padding(.vertical, 1.5)
                    .background(Capsule().fill(theme.accent))
                    .overlay(Capsule().strokeBorder(.black, lineWidth: 1.5).padding(-1.5))
                    .offset(x: 4, y: 2)
            }
        } else if let item = card.items.first {
            ThumbnailView(url: item.url, size: (50 * scale).rounded())
        }
    }
}
