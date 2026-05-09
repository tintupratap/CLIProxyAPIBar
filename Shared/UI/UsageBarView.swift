import SwiftUI

struct UsageBarView: View {
    let title: String
    let progress: Double?
    let tint: Color
    let footer: String

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 8) {
                Text(title)
                    .font(.system(size: 10, weight: .medium))
                    .lineLimit(1)
                Spacer(minLength: 8)
                if let progress {
                    Text("\(Int(progress * 100))%")
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundStyle(.secondary)
                }
            }

            GeometryReader { geometry in
                ZStack(alignment: .leading) {
                    RoundedRectangle(cornerRadius: 4, style: .continuous)
                        .fill(Color.primary.opacity(0.08))
                    if let progress {
                        RoundedRectangle(cornerRadius: 4, style: .continuous)
                            .fill(tint.opacity(0.85))
                            .frame(width: geometry.size.width * CGFloat(max(0, min(1, progress))))
                    }
                }
            }
            .frame(height: 8)

            Text(footer)
                .font(.system(size: 9))
                .foregroundStyle(.secondary)
                .lineLimit(1)
        }
    }
}
