import SwiftUI

struct NotionValueLabel: View {
    let text: String

    var body: some View {
        Text(text)
            .font(HandFont.callout)
            .foregroundStyle(AppColors.textSecondary)
            .lineLimit(1)
    }
}
