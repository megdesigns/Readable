import SwiftUI
import UIKit

struct ReaderView: View {
    @Environment(AppModel.self) private var model
    @Environment(Style.self) private var style
    @State private var confirmRestart = false
    @State private var bannerReady = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        if let book = model.currentBook {
            let passages = model.passages(for: book.id)
            reader(book, passages)
        }
    }

    private func reader(_ book: Book, _ passages: [Passage]) -> some View {
        let listener = model.listener
        let listening = listener.isActive && listener.bookID == book.id
        let index = book.position

        return VStack(spacing: 0) {
            if model.showKeepHint && bannerReady {
                KeepHintBanner().transition(reduceMotion ? .opacity : .move(edge: .top).combined(with: .opacity))
            }
            // Reading: / Listening to:  ·  voice  ·  stop
            HStack(spacing: 8) {
                VStack(alignment: .leading, spacing: 2) {
                    (Text(listening ? "Listening to: " : "Reading: ").foregroundStyle(style.p.muted) + Text(book.title).foregroundStyle(style.p.ink))
                        .font(.footnote).lineLimit(1)
                    let chapter = passages.indices.contains(index) ? passages[index].chapter : ""
                    if !chapter.isEmpty && chapter != "Beginning" {
                        Text(chapter).font(.caption).foregroundStyle(style.p.muted).lineLimit(1)
                            .contentTransition(.opacity)
                            .animation(.easeInOut(duration: 0.25), value: chapter)
                    }
                }
                .contentShape(Rectangle())
                .onTapGesture { model.showContents = true }
                .accessibilityElement(children: .combine)
                .accessibilityAddTraits(.isButton)
                .accessibilityHint("Shows the contents")
                Spacer(minLength: 8)
                #if DEBUG
                Menu {
                    Picker("Voice", selection: Binding(get: { listener.voice }, set: { listener.voice = $0 })) {
                        ForEach(Listener.voices, id: \.self) { Text($0).tag($0) }
                        Text("This iPhone (offline)").tag(Listener.systemVoice)
                    }
                } label: {
                    HStack(spacing: 8) { Text(listener.voice == Listener.systemVoice ? "iPhone" : listener.voice); Icon(.caret, .sm).foregroundStyle(style.p.muted) }
                        .font(.subheadline.weight(.semibold)).foregroundStyle(style.p.ink)
                        .padding(.leading, 16).padding(.trailing, 12).frame(minHeight: 44)
                        .background(style.p.surface3, in: Capsule()).overlay(Capsule().strokeBorder(style.p.line2))
                }
                .accessibilityLabel("Reading voice, \(listener.voice)")
                #endif
                if listening {
                    Button { listener.stop(); Haptics.tap() } label: { Icon(.close).foregroundStyle(style.p.ink).frame(width: 44, height: 44) }
                        .buttonStyle(.press).accessibilityLabel("Stop listening")
                }
            }
            .padding(.leading, 16).padding(.trailing, listening ? 6 : 16)
            .frame(minHeight: 56)
            .overlay(alignment: .bottom) {
                if listening {
                    TimelineView(.periodic(from: .now, by: 0.25)) { _ in
                        GeometryReader { g in
                            ZStack(alignment: .leading) {
                                Rectangle().fill(style.p.line)
                                Rectangle().fill(style.p.ink).frame(width: g.size.width * listener.clipProgress)
                            }
                        }
                        .frame(height: 3)
                    }
                    .accessibilityHidden(true)
                }
            }

            // One passage per page; swipe up for the next. A page controller turns exactly one
            // page per swipe however long the passage is, and stays aligned when things change.
            let restart = { confirmRestart = true }
            PagedReader(count: passages.count, index: Binding(
                get: { min(book.position, max(passages.count - 1, 0)) },
                set: { new in
                    guard new != book.position else { return }
                    book.position = new
                    model.noteActivity(book)
                    listener.follow(book.id, new)
                })) { i in
                Page(book: book, index: i, passage: passages[i])
                    .environment(model)
                    .environment(style)
                    .environment(\.restartBook, restart)
                    .tint(style.p.ink)
            }
            .id(book.id)
        }
        .overlay(alignment: .bottom) {
            HStack(spacing: 9) {
                Button { model.showContents = true } label: {
                    HStack(spacing: 6) {
                        Icon(.list, .sm)
                        Text("\(Int((Double(index + 1) / Double(max(passages.count, 1)) * 100).rounded()))%")
                            .monospacedDigit()
                    }
                    .font(.subheadline.weight(.medium)).foregroundStyle(style.p.muted)
                    .padding(.horizontal, 14).frame(minWidth: 44, minHeight: 44)
                    .background(style.p.surface3, in: Capsule()).overlay(Capsule().strokeBorder(style.p.line2))
                }
                .buttonStyle(.press)
                .accessibilityLabel("Contents. Passage \(index + 1) of \(passages.count)")
                Segmented(options: [(0, "Read"), (1, "Saved")], selection: 0) { if $0 == 1 { model.go(.saved) } }
                Button { model.showStyle = true } label: {
                    Icon(.tt).foregroundStyle(style.p.ink).frame(width: 44, height: 44)
                        .background(style.p.surface3, in: Circle()).overlay(Circle().strokeBorder(style.p.line2))
                }
                .buttonStyle(.press)
                .accessibilityLabel("Reading style")
            }
            .padding(.bottom, 8)
        }
        .clipped()
        .task(id: book.id) {
            // Let the page settle before the tip slides in.
            guard model.showKeepHint, !bannerReady else { return }
            try? await Task.sleep(for: .seconds(1.5))
            guard !Task.isCancelled else { return }
            withAnimation(reduceMotion ? .easeInOut(duration: 0.3) : .spring(response: 0.5, dampingFraction: 0.82)) { bannerReady = true }
            UIAccessibility.post(notification: .announcement, argument: "Tip: press and hold any words to highlight them or add a note.")
        }
        .confirmationDialog("Go back to the start of this book?", isPresented: $confirmRestart, titleVisibility: .visible) {
            Button("Restart book") { model.restart(book) }
        }
        .environment(\.restartBook) { confirmRestart = true }
    }
}

private struct RestartKey: EnvironmentKey { static let defaultValue: () -> Void = {} }
extension EnvironmentValues {
    var restartBook: () -> Void { get { self[RestartKey.self] } set { self[RestartKey.self] = newValue } }
}

/// One passage with the Like / Bookmark / Listen / Restart rail.
private struct Page: View {
    @Environment(AppModel.self) private var model
    @Environment(Style.self) private var style
    @Environment(\.restartBook) private var restart
    let book: Book
    let index: Int
    let passage: Passage

    var body: some View {
        let liked = model.isKept(.liked, book, index)
        let saved = model.isKept(.saved, book, index)
        let reading = model.listener.isReading(book.id, index)
        HStack(alignment: .center, spacing: 4) {
            PassageText(text: passage.text,
                        highlights: model.highlights(book, index).map { (NSRange(location: $0.start, length: $0.end - $0.start), $0.color) },
                        style: style,
                        onHighlight: { model.highlight(book, index, range: $0, color: $1) },
                        onUnhighlight: { model.unhighlight(book, index, range: $0) },
                        onNote: { model.startNote(book, index, quote: $0) },
                        onExplain: { model.explain = ExplainRequest(quote: $0, passage: passage.text, book: book.title, bookID: book.id, index: index) },
                        onShare: { quote in
                            // Not saved: a one-off card for the selected words.
                            let k = Keepsake(kind: .highlight, book: book, index: index, passage: passage)
                            k.quote = quote.trimmingCharacters(in: .whitespacesAndNewlines)
                            model.shareItem = k
                        })
            VStack(spacing: 4) {
                RailButton(icon: liked ? .heartFill : .heart, label: "Like", on: liked, a11y: liked ? "Unlike" : "Like",
                           iconColor: .dotLiked, celebrate: .burst) { model.toggle(.liked, book, index) }
                RailButton(icon: saved ? .bookmarkFill : .bookmark, label: "Bookmark", on: saved, a11y: saved ? "Remove bookmark" : "Bookmark",
                           celebrate: .drop) { model.toggle(.saved, book, index) }
                RailButton(icon: reading ? .pause : .play, label: reading ? "Pause" : "Listen", on: reading,
                           a11y: reading ? "Pause reading aloud" : "Listen from here") {
                    model.listener.toggle(book.id, index); Haptics.tap()
                }
                RailButton(icon: .restart, label: "Restart", on: false, a11y: "Restart book", spin: true) { restart() }
            }
            .frame(width: 64)
        }
        .padding(.leading, 20).padding(.trailing, 8)
        .padding(.bottom, 72)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Passage \(index + 1)")
    }
}

/// Selectable passage text. iOS's own selection menu offers Highlight, Note and Share.
private struct PassageText: UIViewRepresentable {
    let text: String
    let highlights: [(NSRange, HighlightColor)]
    let style: Style
    let onHighlight: (NSRange, HighlightColor) -> Void
    let onUnhighlight: (NSRange) -> Void
    let onNote: (String) -> Void
    let onExplain: (String) -> Void
    let onShare: (String) -> Void

    /// Selecting words would otherwise ask the page's scroll view to bring the selection
    /// into view, nudging the passage off centre.
    final class StillTextView: UITextView {
        override func scrollRectToVisible(_ rect: CGRect, animated: Bool) {}
    }

    func makeUIView(context: Context) -> UITextView {
        let v = StillTextView()
        v.isEditable = false
        v.isSelectable = true
        v.isScrollEnabled = false
        v.backgroundColor = .clear
        v.textContainerInset = .zero
        v.textContainer.lineFragmentPadding = 0
        v.delegate = context.coordinator
        v.adjustsFontForContentSizeCategory = true
        v.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        return v
    }

    func updateUIView(_ v: UITextView, context: Context) {
        context.coordinator.parent = self
        let a = attributed()
        if v.attributedText != a { v.attributedText = a }
        v.tintColor = UIColor(style.p.ink)
        v.accessibilityLabel = text
    }

    func sizeThatFits(_ proposal: ProposedViewSize, uiView: UITextView, context: Context) -> CGSize? {
        let w = (proposal.width ?? 300).isFinite ? (proposal.width ?? 300) : 300
        let r = attributed().boundingRect(with: CGSize(width: w, height: .greatestFiniteMagnitude),
                                          options: [.usesLineFragmentOrigin, .usesFontLeading], context: nil)
        return CGSize(width: w, height: ceil(r.height) + 2)
    }

    private func attributed() -> NSAttributedString {
        let size = UIFontMetrics(forTextStyle: .body).scaledValue(for: style.size)
        var descriptor = UIFont.systemFont(ofSize: size, weight: style.bold ? .semibold : .regular).fontDescriptor
        if style.font == .serif, let serif = descriptor.withDesign(.serif) { descriptor = serif }
        let font = UIFont(descriptor: descriptor, size: size)
        let para = NSMutableParagraphStyle()
        para.minimumLineHeight = size * style.spacing.multiple
        para.maximumLineHeight = size * style.spacing.multiple
        let s = NSMutableAttributedString(string: text, attributes: [
            .font: font, .foregroundColor: UIColor(style.p.ink), .kern: -size * 0.01, .paragraphStyle: para,
        ])
        let wash: CGFloat = style.theme.isDark ? 0.42 : 0.5
        for (r, color) in highlights where NSMaxRange(r) <= s.length && r.length > 0 {
            s.addAttribute(.backgroundColor, value: UIColor(Color(hex: color.hex)).withAlphaComponent(wash), range: r)
        }
        return s
    }

    func makeCoordinator() -> Coordinator { Coordinator(parent: self) }

    final class Coordinator: NSObject, UITextViewDelegate {
        var parent: PassageText
        init(parent: PassageText) { self.parent = parent }

        func textView(_ textView: UITextView, editMenuForTextIn range: NSRange, suggestedActions: [UIMenuElement]) -> UIMenu? {
            guard range.length >= 2 else { return UIMenu(children: []) }
            let quote = (textView.text as NSString).substring(with: range)
            func dot(_ c: HighlightColor) -> UIImage? {
                UIImage(systemName: "circle.fill")?.withTintColor(UIColor(Color(hex: c.hex)), renderingMode: .alwaysOriginal)
            }
            // Already highlighted: Highlight takes it off. Otherwise it opens the colours.
            let touches = parent.highlights.contains { NSIntersectionRange($0.0, range).length > 0 }
            let last = HighlightColor.last
            let swatches = HighlightColor.allCases.map { c in
                UIAction(title: c.label, image: dot(c), state: c == last ? .on : .off) { [weak self, weak textView] _ in
                    self?.parent.onHighlight(range, c); textView?.selectedTextRange = nil
                }
            }
            let highlight: UIMenuElement = touches
                ? UIAction(title: "Remove highlight", image: UIImage(systemName: "eraser")) { [weak self, weak textView] _ in
                    self?.parent.onUnhighlight(range); textView?.selectedTextRange = nil
                }
                : UIMenu(title: "Highlight", image: dot(last),
                         children: [UIMenu(options: [.displayInline, .displayAsPalette], children: swatches)])
            let note = UIAction(title: "Note", image: UIImage(named: "ic-note")) { [weak self, weak textView] _ in
                self?.parent.onNote(quote); textView?.selectedTextRange = nil
            }
            let copy = UIAction(title: "Copy", image: UIImage(systemName: "doc.on.doc")) { [weak textView] _ in
                UIPasteboard.general.string = quote; textView?.selectedTextRange = nil
            }
            var items: [UIMenuElement] = [highlight, note]
            if Explainer.isAvailable {
                items.append(UIAction(title: "Explain", image: UIImage(systemName: "sparkles")) { [weak self, weak textView] _ in
                    self?.parent.onExplain(quote); textView?.selectedTextRange = nil
                })
            }
            // A word or two: the built-in dictionary.
            let term = quote.trimmingCharacters(in: .whitespacesAndNewlines.union(.punctuationCharacters))
            if term.split(separator: " ").count <= 2, UIReferenceLibraryViewController.dictionaryHasDefinition(forTerm: term) {
                items.append(UIAction(title: "Look Up", image: UIImage(systemName: "character.book.closed")) { [weak textView] _ in
                    textView?.selectedTextRange = nil
                    var top = textView?.window?.rootViewController
                    while let next = top?.presentedViewController { top = next }
                    top?.present(UIReferenceLibraryViewController(term: term), animated: true)
                })
            }
            items.append(UIAction(title: "Share", image: UIImage(systemName: "square.and.arrow.up")) { [weak self, weak textView] _ in
                self?.parent.onShare(quote); textView?.selectedTextRange = nil
            })
            items.append(copy)
            return UIMenu(children: items)
        }
    }
}

/// "Found something worth keeping?" Sits under the top bar and pushes the page down.
private struct KeepHintBanner: View {
    @Environment(AppModel.self) private var model
    @Environment(Style.self) private var style

    // Always the opposite of the page so it stands out: light green on dark pages,
    // deep green on light ones. Text contrast is above 12:1 either way.
    private var bg: Color { style.theme.isDark ? Color(hex: 0xD9FED9) : Color(hex: 0x1E3B27) }
    private var fg: Color { style.theme.isDark ? Color(hex: 0x10241A) : Color(hex: 0xE8F8EA) }

    var body: some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: "info.circle").font(.system(size: 17, weight: .medium)).padding(.top, 1)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text("Found something worth keeping?").font(.subheadline.weight(.semibold))
                Text("Press and hold any words to highlight them, add a note, or ask what they mean.")
                    .font(.footnote).opacity(0.85).fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
            Button { model.dismissKeepHint() } label: {
                Icon(.close, .md).frame(width: 44, height: 44).contentShape(Rectangle())
            }
            .buttonStyle(.press)
            .padding(.top, -12).padding(.trailing, -12).padding(.bottom, -12)
            .accessibilityLabel("Dismiss tip")
        }
        .foregroundStyle(fg)
        .padding(.leading, 14).padding(.trailing, 12).padding(.vertical, 12)
        .background(bg, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        .padding(.horizontal, 16).padding(.top, 8)
        .accessibilityElement(children: .contain)
    }
}

/// A rail action. Like bursts, Bookmark drops into place, Listen swaps icons, Restart turns.
private struct RailButton: View {
    enum Celebration { case none, burst, drop }

    @Environment(Style.self) private var style
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let icon: Ic
    let label: String
    let on: Bool
    let a11y: String
    var iconColor: Color?
    var celebrate: Celebration = .none
    var spin = false
    let action: () -> Void
    @State private var pops = 0
    @State private var turns = 0.0

    var body: some View {
        Button {
            if spin && !reduceMotion { withAnimation(.spring(response: 0.5, dampingFraction: 0.7)) { turns -= 360 } }
            action()
        } label: {
            VStack(spacing: 4) {
                ZStack {
                    if celebrate == .burst {
                        Circle().strokeBorder(iconColor ?? style.p.ink, lineWidth: 2)
                            .keyframeAnimator(initialValue: Burst(), trigger: pops) { ring, v in
                                ring.scaleEffect(v.scale).opacity(v.opacity)
                            } keyframes: { _ in
                                KeyframeTrack(\.scale) { LinearKeyframe(0.5, duration: 0.01); SpringKeyframe(1.7, duration: 0.45) }
                                KeyframeTrack(\.opacity) { LinearKeyframe(0.9, duration: 0.01); LinearKeyframe(0, duration: 0.45) }
                            }
                    }
                    Icon(icon)
                        .foregroundStyle(on && iconColor != nil ? iconColor! : (on ? style.p.ink : style.p.muted))
                        .id(icon)
                        .transition(reduceMotion ? .opacity : .scale(scale: 0.6).combined(with: .opacity))
                        .rotationEffect(.degrees(turns))
                        .keyframeAnimator(initialValue: Pop(), trigger: pops) { view, v in
                            view.scaleEffect(v.scale).offset(y: v.y)
                        } keyframes: { _ in
                            KeyframeTrack(\.scale) {
                                SpringKeyframe(celebrate == .burst ? 1.35 : 1.15, duration: 0.14)
                                SpringKeyframe(0.92, duration: 0.12)
                                SpringKeyframe(1, duration: 0.22)
                            }
                            KeyframeTrack(\.y) {
                                if celebrate == .drop {
                                    LinearKeyframe(-8, duration: 0.01)
                                    SpringKeyframe(0, duration: 0.4, spring: .bouncy)
                                } else {
                                    LinearKeyframe(0, duration: 0.01)
                                }
                            }
                        }
                }
                .frame(width: 30, height: 30)
                .animation(.snappy(duration: 0.22), value: icon)
                Text(label).font(.caption.weight(.medium)).lineLimit(1).fixedSize()
                    .foregroundStyle(on ? style.p.ink : style.p.muted)
                    .contentTransition(.opacity)
            }
            .frame(width: 64, height: 60)
            .contentShape(Rectangle())
        }
        .buttonStyle(.press(0.9))
        .accessibilityLabel(a11y)
        .accessibilityAddTraits(on ? .isSelected : [])
        .onChange(of: on) { _, now in if now && celebrate != .none && !reduceMotion { pops += 1 } }
    }

    private struct Burst { var scale = 0.5; var opacity = 0.0 }
    private struct Pop { var scale = 1.0; var y = 0.0 }
}

/// Vertical one-page-at-a-time paging (UIPageViewController) for the reader.
private struct PagedReader<Content: View>: UIViewControllerRepresentable {
    let count: Int
    @Binding var index: Int
    @ViewBuilder let page: (Int) -> Content

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    func makeUIViewController(context: Context) -> UIPageViewController {
        let pvc = UIPageViewController(transitionStyle: .scroll, navigationOrientation: .vertical)
        pvc.dataSource = context.coordinator
        pvc.delegate = context.coordinator
        pvc.view.backgroundColor = .clear
        if count > 0 { pvc.setViewControllers([context.coordinator.host(index)], direction: .forward, animated: false) }
        return pvc
    }

    func updateUIViewController(_ pvc: UIPageViewController, context: Context) {
        let c = context.coordinator
        c.parent = self
        guard count > 0 else { return }
        // Jumped from elsewhere (contents, restart, reading aloud): turn to that page.
        if let shown = pvc.viewControllers?.first as? Host, shown.index != index, !c.turning {
            pvc.setViewControllers([c.host(index)], direction: index > shown.index ? .forward : .reverse, animated: true)
        }
    }

    final class Host: UIHostingController<AnyView> {
        var index = 0
    }

    final class Coordinator: NSObject, UIPageViewControllerDataSource, UIPageViewControllerDelegate {
        var parent: PagedReader
        var turning = false
        init(_ parent: PagedReader) { self.parent = parent }

        func host(_ i: Int) -> Host {
            let h = Host(rootView: AnyView(parent.page(i)))
            h.index = i
            h.view.backgroundColor = .clear
            h.safeAreaRegions = []
            return h
        }

        func pageViewController(_ pvc: UIPageViewController, viewControllerBefore vc: UIViewController) -> UIViewController? {
            guard let i = (vc as? Host)?.index, i > 0 else { return nil }
            return host(i - 1)
        }

        func pageViewController(_ pvc: UIPageViewController, viewControllerAfter vc: UIViewController) -> UIViewController? {
            guard let i = (vc as? Host)?.index, i + 1 < parent.count else { return nil }
            return host(i + 1)
        }

        func pageViewController(_ pvc: UIPageViewController, willTransitionTo pending: [UIViewController]) { turning = true }

        func pageViewController(_ pvc: UIPageViewController, didFinishAnimating finished: Bool,
                                previousViewControllers: [UIViewController], transitionCompleted completed: Bool) {
            turning = false
            if completed, let i = (pvc.viewControllers?.first as? Host)?.index { parent.index = i }
        }
    }
}
