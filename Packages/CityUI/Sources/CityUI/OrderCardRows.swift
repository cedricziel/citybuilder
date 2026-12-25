import SwiftUI

/// Who asks, and by when: on one line where both fit, else the deadline below.
struct OrderHeaderRow<Issuer: View, Deadline: View>: View {
    @ViewBuilder let issuer: Issuer
    @ViewBuilder let deadline: Deadline

    var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 6) {
                issuer
                Spacer(minLength: 0)
                deadline
            }
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 6) { issuer }
                deadline
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// What is asked for, and what it pays: side by side where the parts fit, else stacked. The
/// reward stays on one line, so no part of a sum can be read as the whole.
struct OrderSummaryRow<Icon: View, Title: View, Amount: View, Reward: View, Favour: View>: View {
    @ViewBuilder let icon: Icon
    @ViewBuilder let title: Title
    @ViewBuilder let amount: Amount
    @ViewBuilder let reward: Reward
    @ViewBuilder let favour: Favour
    /// The least the title needs beside the reward, without words breaking inside.
    @ScaledMetric(relativeTo: .headline) private var titleWidth: CGFloat = 100

    var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 10) {
                icon
                VStack(alignment: .leading, spacing: 2) {
                    title
                    amount
                }
                // A long title wraps beside the reward; it does not send the parts below one another.
                .frame(idealWidth: titleWidth, alignment: .leading)
                Spacer(minLength: 0)
                VStack(alignment: .trailing, spacing: 2) {
                    wholeReward
                    // Nor does a long favour.
                    favour.frame(idealWidth: 0, alignment: .trailing)
                }
            }
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 10) {
                    icon
                    title
                }
                amount
                wholeReward
                favour
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var wholeReward: some View {
        reward.lineLimit(1).fixedSize(horizontal: true, vertical: false)
    }
}
