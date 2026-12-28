import SwiftUI

struct CollapsibleSection<Key: Hashable, Content: View>: View {
    private let title: String
    private let key: Key
    private let expanded: Binding<Set<Key>>
    private let content: () -> Content

    init(
        _ title: String,
        key: Key,
        expanded: Binding<Set<Key>>,
        @ViewBuilder content: @escaping () -> Content
    ) {
        self.title = title
        self.key = key
        self.expanded = expanded
        self.content = content
    }

    var body: some View {
        Section {
            DisclosureGroup(isExpanded: isExpanded) {
                content()
            } label: {
                Text(title)
                    .font(.headline)
            }
        }
    }

    private var isExpanded: Binding<Bool> {
        Binding(
            get: { expanded.wrappedValue.contains(key) },
            set: { isOn in
                if isOn {
                    expanded.wrappedValue.insert(key)
                } else {
                    expanded.wrappedValue.remove(key)
                }
            }
        )
    }
}

struct SettingsFootnote: View {
    private let text: String

    init(_ text: String) {
        self.text = text
    }

    var body: some View {
        Text(text)
            .font(.footnote)
            .foregroundStyle(.secondary)
            .fixedSize(horizontal: false, vertical: true)
    }
}

struct CompatLabeledContent<Content: View>: View {
    private let title: String
    private let content: Content

    init(_ title: String, @ViewBuilder content: () -> Content) {
        self.title = title
        self.content = content()
    }

    var body: some View {
        HStack {
            Text(title)
            Spacer()
            content.foregroundStyle(.secondary)
        }
    }
}

extension CompatLabeledContent where Content == Text {
    init(_ title: String, value: String) {
        self.init(title) { Text(value) }
    }
}

struct CompatShareLink<Label: View>: View {
    private let text: String
    private let label: () -> Label
    @State private var isPresented = false

    init(text: String, @ViewBuilder label: @escaping () -> Label) {
        self.text = text
        self.label = label
    }

    var body: some View {
        Button {
            isPresented = true
        } label: {
            label()
        }
        .sheet(isPresented: $isPresented) {
            ShareActivityView(items: [text])
        }
    }
}

private struct ShareActivityView: UIViewControllerRepresentable {
    let items: [Any]

    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: items, applicationActivities: nil)
    }

    func updateUIViewController(_ uiViewController: UIActivityViewController, context: Context) {}
}

enum WlocHapticStyle {
    case selection
    case mediumImpact
    case softImpact
    case rigidImpact
}

extension View {
    @ViewBuilder
    func wlocSensoryFeedback<T: Equatable>(_ style: WlocHapticStyle, trigger: T) -> some View {
        if #available(iOS 17.0, *) {
            switch style {
            case .selection:
                sensoryFeedback(.selection, trigger: trigger)
            case .mediumImpact:
                sensoryFeedback(.impact(weight: .medium), trigger: trigger)
            case .softImpact:
                sensoryFeedback(.impact(flexibility: .soft, intensity: 0.9), trigger: trigger)
            case .rigidImpact:
                sensoryFeedback(.impact(flexibility: .rigid, intensity: 0.5), trigger: trigger)
            }
        } else {
            self
        }
    }

    @ViewBuilder
    func wlocSensoryFeedback<T: Equatable>(
        trigger: T,
        feedback: @escaping (T, T) -> WlocHapticStyle?
    ) -> some View {
        if #available(iOS 17.0, *) {
            sensoryFeedback(trigger: trigger) { old, new in
                switch feedback(old, new) {
                case .selection:
                    return .selection
                case .mediumImpact:
                    return .impact(weight: .medium)
                case .softImpact:
                    return .impact(flexibility: .soft, intensity: 0.9)
                case .rigidImpact:
                    return .impact(flexibility: .rigid, intensity: 0.5)
                case nil:
                    return nil
                }
            }
        } else {
            self
        }
    }
}
