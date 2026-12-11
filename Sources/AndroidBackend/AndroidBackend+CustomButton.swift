import AndroidKit
import SwiftCrossUI

// swiftlint:disable force_try
extension AndroidBackend {
    public func createButton(wrapping widget: Widget) -> Widget {
        let button = CustomButton(Self.activity, environment: Self.env)
        button.addView(widget.as(AndroidKit.View.self)!, 0)
        return button.as(AndroidKit.View.self)!
    }

    /// A button's action, which its `SwiftAction` calls: replaced at each update without a JNI
    /// call.
    final class ButtonAction {
        var action: () -> Void

        init(_ action: @escaping () -> Void) {
            self.action = action
        }
    }

    /// What a button was last set to show (`updateButton`), and the action it calls.
    struct ButtonState {
        var action: ButtonAction
        var swiftAction: SwiftAction
        var buttonStyle: Int16
        var isEnabled: Bool
        var isDarkMode: Bool
    }

    public func updateButton(
        _ button: Widget,
        environment: EnvironmentValues,
        action: @escaping () -> Void
    ) {
        // Layout calls this for every button on every update; the Kotlin side redraws the
        // button's background each time it's set.
        let buttonStyle = environment.resolvedButtonStyle.kotlinRepresentation
        let isEnabled = environment.isEnabled
        let isDarkMode = environment.colorScheme == .dark
        if var state = buttonStates[button] {
            state.action.action = action
            guard state.buttonStyle != buttonStyle || state.isEnabled != isEnabled
                || state.isDarkMode != isDarkMode
            else { return }
            state.buttonStyle = buttonStyle
            state.isEnabled = isEnabled
            state.isDarkMode = isDarkMode
            buttonStates[button] = state
            button.as(CustomButton.self)!.set(
                action: state.swiftAction,
                buttonStyle: buttonStyle,
                isEnabled: isEnabled,
                isDarkMode: isDarkMode
            )
            return
        }

        let buttonAction = ButtonAction(action)
        let swiftAction = SwiftAction(environment: Self.env) { buttonAction.action() }
        buttonStates[button] = ButtonState(
            action: buttonAction,
            swiftAction: swiftAction,
            buttonStyle: buttonStyle,
            isEnabled: isEnabled,
            isDarkMode: isDarkMode
        )
        button.as(CustomButton.self)!.set(
            action: swiftAction,
            buttonStyle: buttonStyle,
            isEnabled: isEnabled,
            isDarkMode: isDarkMode
        )
    }

    public func buttonPadding(in environment: EnvironmentValues) -> SIMD2<Int> {
        switch environment.resolvedButtonStyle.kind {
            case .bordered: Self.borderedButtonPadding
            case .plain, .borderless: SIMD2(0, 0)
        }
    }

    /// Read once: CustomButton's constants.
    private static let borderedButtonPadding: SIMD2<Int> = {
        let buttonClass = try! JavaClass<CustomButton>()
        return SIMD2(Int(buttonClass.horizontalPadding) * 2, Int(buttonClass.verticalPadding) * 2)
    }()

    public func defaultButtonStyle() -> ButtonStyle {
        .bordered
    }
}

extension ButtonStyle {
    var kotlinRepresentation: Int16 {
        switch self.kind {
            case .bordered: Self.kotlinStyles.bordered
            case .plain: Self.kotlinStyles.plain
            case .borderless: Self.kotlinStyles.borderless
        }
    }

    /// Read once: CustomButton's constants.
    private static let kotlinStyles: (bordered: Int16, plain: Int16, borderless: Int16) = {
        let buttonClass = try! JavaClass<CustomButton>()
        return (buttonClass.borderedButtonStyle, buttonClass.plainButtonStyle, buttonClass.borderlessButtonStyle)
    }()
}
