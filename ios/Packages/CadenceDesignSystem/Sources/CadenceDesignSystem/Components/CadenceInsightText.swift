import SwiftUI

/// Understated, text-only Cadence Intelligence companion voice block.
/// Zero boxes, gradients, or loud icons — clear, plain-spoken cycling insight directly on the surface.
public struct CadenceInsightText<Trailing: View>: View {
    private let headline: String
    private let detail: String?
    private let compact: Bool
    private let trailing: Trailing

    public init(
        headline: String,
        detail: String? = nil,
        compact: Bool = false,
        @ViewBuilder trailing: () -> Trailing = { EmptyView() }
    ) {
        self.headline = headline
        self.detail = detail
        self.compact = compact
        self.trailing = trailing()
    }

    public var body: some View {
        HStack(alignment: .center, spacing: 12) {
            VStack(alignment: .leading, spacing: 3) {
                Text(headline)
                    .cadenceFont(compact ? .caption : .sectionHeading, voice: .rounded)
                    .foregroundStyle(CadenceColors.ink)
                    .fixedSize(horizontal: false, vertical: true)

                if let detail {
                    Text(detail)
                        .cadenceFont(compact ? .caption : .body, voice: .sharp)
                        .foregroundStyle(CadenceColors.inkSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            trailing
        }
    }
}
