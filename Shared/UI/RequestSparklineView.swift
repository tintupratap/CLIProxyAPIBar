import SwiftUI

struct RequestSparklineView: View {
    let buckets: [RecentRequestBucketDTO]

    var body: some View {
        GeometryReader { geometry in
            let values = buckets.map { Double($0.success + $0.failed) }
            let maxValue = max(values.max() ?? 0, 1)
            let spacing = max(2, geometry.size.width * 0.01)
            let barWidth = max(3, (geometry.size.width - spacing * Double(max(buckets.count - 1, 0))) / Double(max(buckets.count, 1)))

            HStack(alignment: .bottom, spacing: spacing) {
                ForEach(Array(buckets.enumerated()), id: \.offset) { _, bucket in
                    let total = Double(bucket.success + bucket.failed)
                    let failed = Double(bucket.failed)
                    let height = max(4, geometry.size.height * (total / maxValue))
                    let failedHeight = total == 0 ? 0 : height * (failed / total)

                    ZStack(alignment: .bottom) {
                        RoundedRectangle(cornerRadius: barWidth / 2, style: .continuous)
                            .fill(Color.accentColor.opacity(total == 0 ? 0.15 : 0.3))
                            .frame(width: barWidth, height: height)

                        if failedHeight > 0 {
                            RoundedRectangle(cornerRadius: barWidth / 2, style: .continuous)
                                .fill(Color.red.opacity(0.85))
                                .frame(width: barWidth, height: failedHeight)
                        }
                    }
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomLeading)
        }
        .frame(height: 32)
        .accessibilityLabel("Request activity")
    }
}
