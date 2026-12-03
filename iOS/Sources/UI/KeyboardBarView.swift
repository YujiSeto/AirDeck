import AirDeckProtocol
import SwiftUI
import UIKit

struct KeyboardBarView: View {
    @Binding var isActive: Bool
    let onText: (String) -> Void
    let onKey: (String, [KeyModifier]) -> Void

    @State private var activeModifiers: Set<KeyModifier> = []

    private let specialButtons: [(label: String, code: String)] = [
        ("Esc", SpecialKey.escape.rawValue),
        ("Tab", SpecialKey.tab.rawValue),
        ("←", SpecialKey.left.rawValue),
        ("↑", SpecialKey.up.rawValue),
        ("↓", SpecialKey.down.rawValue),
        ("→", SpecialKey.right.rawValue),
        ("⌫", SpecialKey.backspace.rawValue),
        ("↵", SpecialKey.return.rawValue)
    ]

    var body: some View {
        VStack(spacing: 8) {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 6) {
                    modifierButton("⌘", mod: .cmd)
                    modifierButton("⌃", mod: .ctrl)
                    modifierButton("⌥", mod: .opt)
                    modifierButton("⇧", mod: .shift)

                    Divider()
                        .frame(height: 20)
                        .padding(.horizontal, 2)

                    ForEach(specialButtons, id: \.code) { item in
                        Button {
                            sendSpecial(item.code)
                        } label: {
                            Text(item.label)
                                .font(.system(size: 13, weight: .medium))
                                .foregroundColor(.white)
                                .frame(minWidth: 38, minHeight: 36)
                                .padding(.horizontal, 8)
                                .background(Color.white.opacity(0.08), in: RoundedRectangle(cornerRadius: 10))
                        }
                    }

                    Button {
                        activeModifiers.removeAll()
                        isActive = false
                    } label: {
                        Text("Done")
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundColor(.black)
                            .frame(minHeight: 36)
                            .padding(.horizontal, 12)
                            .background(Color.white, in: RoundedRectangle(cornerRadius: 10))
                    }
                }
                .padding(.horizontal, 2)
            }

            // Hidden real-time UIKeyInput bridge that activates native iOS keyboard
            KeyInputBridge(
                isFirstResponder: $isActive,
                onInsertText: { text in
                    if text == "\n" {
                        onKey(SpecialKey.return.rawValue, Array(activeModifiers))
                        activeModifiers.removeAll()
                    } else if !activeModifiers.isEmpty && text.count == 1 {
                        onKey(text.lowercased(), Array(activeModifiers))
                        activeModifiers.removeAll()
                    } else {
                        onText(text)
                    }
                },
                onDeleteBackward: {
                    onKey(SpecialKey.backspace.rawValue, Array(activeModifiers))
                    activeModifiers.removeAll()
                }
            )
            .frame(width: 1, height: 1)
            .opacity(0.01)
        }
    }

    private func modifierButton(_ symbol: String, mod: KeyModifier) -> some View {
        let selected = activeModifiers.contains(mod)
        return Button {
            if selected {
                activeModifiers.remove(mod)
            } else {
                activeModifiers.insert(mod)
            }
        } label: {
            Text(symbol)
                .font(.system(size: 15, weight: .semibold))
                .foregroundColor(selected ? .black : .white)
                .frame(width: 40, height: 36)
                .background(
                    selected ? Color.white : Color.white.opacity(0.08),
                    in: RoundedRectangle(cornerRadius: 10)
                )
        }
    }

    private func sendSpecial(_ code: String) {
        onKey(code, Array(activeModifiers))
        activeModifiers.removeAll()
    }
}

private struct KeyInputBridge: UIViewRepresentable {
    @Binding var isFirstResponder: Bool
    let onInsertText: (String) -> Void
    let onDeleteBackward: () -> Void

    func makeUIView(context: Context) -> InvisibleKeyInputView {
        let view = InvisibleKeyInputView()
        view.onInsertText = onInsertText
        view.onDeleteBackward = onDeleteBackward
        return view
    }

    func updateUIView(_ uiView: InvisibleKeyInputView, context: Context) {
        uiView.onInsertText = onInsertText
        uiView.onDeleteBackward = onDeleteBackward

        if isFirstResponder && !uiView.isFirstResponder {
            DispatchQueue.main.async {
                uiView.becomeFirstResponder()
            }
        } else if !isFirstResponder && uiView.isFirstResponder {
            DispatchQueue.main.async {
                uiView.resignFirstResponder()
            }
        }
    }
}

private final class InvisibleKeyInputView: UIView, UIKeyInput {
    var onInsertText: ((String) -> Void)?
    var onDeleteBackward: (() -> Void)?

    var autocorrectionType: UITextAutocorrectionType = .no
    var autocapitalizationType: UITextAutocapitalizationType = .none
    var spellCheckingType: UITextSpellCheckingType = .no
    var keyboardAppearance: UIKeyboardAppearance = .dark
    var returnKeyType: UIReturnKeyType = .default

    override var canBecomeFirstResponder: Bool { true }
    var hasText: Bool { true }

    func insertText(_ text: String) {
        onInsertText?(text)
    }

    func deleteBackward() {
        onDeleteBackward?()
    }
}
